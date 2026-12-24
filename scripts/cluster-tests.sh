#!/usr/bin/env bash
# Applies the workload rules to a real Kubernetes cluster and tries to break
# them. Runs on a throwaway kind cluster: no Google Cloud, no GPU, no cost.
#
#   kind create cluster --config scripts/kind.yaml
#   scripts/cluster-tests.sh
set -euo pipefail
cd "$(dirname "$0")/.."

ns=ai-inference
agnhost=registry.k8s.io/e2e-test-images/agnhost:2.57
gke_crds=https://raw.githubusercontent.com/GoogleCloudPlatform/gke-gateway-api/56a3fa18bc6d0f1f7978178527ae05cc769031d5/config/crd
gateway_api=https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.7.1/standard-install.yaml
failed=0

pass() { echo "PASS  $1"; }
fail() { echo "FAIL  $1"; failed=1; }

# A Pod that follows the restricted Pod Security rules and runs a web server.
# usage: pod NAMESPACE NAME PORT
pod() {
  kubectl apply -f - > /dev/null <<YAML
apiVersion: v1
kind: Pod
metadata: {name: $2, namespace: $1, labels: {app: $2}}
spec:
  automountServiceAccountToken: false
  securityContext: {runAsNonRoot: true, runAsUser: 10001, seccompProfile: {type: RuntimeDefault}}
  containers:
    - name: main
      image: $agnhost
      args: [netexec, --http-port=$3, --udp-port=-1]
      ports: [{name: http, containerPort: $3}]
      securityContext: {allowPrivilegeEscalation: false, capabilities: {drop: [ALL]}}
YAML
}

# connects NAMESPACE POD HOST:PORT: can this Pod open a TCP connection there?
connects() { kubectl exec -n "$1" "$2" -- /agnhost connect --timeout=4s "$3" > /dev/null 2>&1; }

# Network rules take a moment to reach the node, so each check gets a few tries.
allowed() {
  for _ in 1 2 3 4 5 6; do if connects "$2" "$3" "$4"; then pass "$1"; return; fi; sleep 2; done
  fail "$1"
}
blocked() {
  for _ in 1 2 3 4 5 6; do if ! connects "$2" "$3" "$4"; then pass "$1"; return; fi; sleep 2; done
  fail "$1"
}

# rejected WHAT PATTERN: the API server must refuse the YAML on stdin, for the
# reason in PATTERN.
rejected() {
  local output
  if output="$(kubectl apply -f - 2>&1)"; then fail "$1"; kubectl delete pod,service -n $ns -l probe=true --wait=false > /dev/null
  elif grep -qE "$2" <<< "$output"; then pass "$1"
  else fail "$1 (refused, but for another reason: $output)"; fi
}

echo "== Setup"
for crd in gcptrafficextensions healthcheckpolicies gcpbackendpolicies; do
  kubectl apply --server-side -f "$gke_crds/networking.gke.io_$crd.yaml" > /dev/null
done
kubectl apply --server-side -f "$gateway_api" > /dev/null
kubectl apply -f workloads/ai-inference/namespace.yaml -f workloads/ai-inference/serviceaccount.yaml \
  -f workloads/ai-inference/quota.yaml -f workloads/ai-inference/networkpolicy.yaml -f workloads/ai-inference/service.yaml
for n in gateway-team other-team; do kubectl create namespace $n; done
kubectl label namespace gateway-team ai-access=true

pod $ns model-server 8000
pod gateway-team client 8080
pod other-team client 8080
for n in $ns gateway-team other-team; do kubectl wait -n $n --for=condition=Ready pod --all --timeout=180s; done

echo "== The API server accepts every manifest"
fill() { sed -e 's/GATEWAY_HOSTNAME/ai.example.com/; s/GATEWAY_CERTIFICATE/ai-gateway/; s/REGION\./us-central1./; s#MODEL_ARMOR_TEMPLATE#projects/p/locations/us-central1/templates/ai-llm#g; s#IMAGE_REGISTRY#us-central1-docker.pkg.dev/p/ai-images#'; }
for dir in ai-inference overlays/production ai-gateway; do
  if output="$(kubectl kustomize workloads/$dir | fill | kubectl apply --dry-run=server -f - 2>&1)" && ! grep -q "would violate PodSecurity" <<< "$output"; then
    pass "$dir"
  else
    fail "$dir: $output"
  fi
done

# Kubernetes accepts a route that matches on the HTTP method, and GKE refuses
# it (GWCER104). The load balancer then never comes up.
if kubectl kustomize workloads/ai-gateway | grep -qE '^ +method:'; then fail "the route uses only matches that GKE supports"
else pass "the route uses only matches that GKE supports"; fi

echo "== Who can reach the model"
allowed "a namespace labelled ai-access=true" gateway-team client model-server.$ns:8000
blocked "any other namespace" other-team client model-server.$ns:8000

echo "== What a hijacked model server can reach"
# "control" shows that the target answers, so a block means the rule works.
neighbour="$(kubectl get pod -n gateway-team client -o jsonpath='{.status.podIP}'):8080"
allowed "control: a normal Pod reaches the internet" other-team client 1.1.1.1:443
blocked "the internet" $ns model-server 1.1.1.1:443
allowed "control: a normal Pod reaches the Kubernetes API" other-team client kubernetes.default.svc:443
blocked "the Kubernetes API" $ns model-server kubernetes.default.svc:443
allowed "control: a normal Pod reaches other teams' Pods" other-team client "$neighbour"
blocked "other teams' Pods" $ns model-server "$neighbour"
if kubectl exec -n $ns model-server -- nslookup kubernetes.default.svc.cluster.local > /dev/null 2>&1; then pass "DNS still works"; else fail "DNS still works"; fi

echo "== What the namespace refuses"
rejected "a privileged Pod" "violates PodSecurity" <<YAML
apiVersion: v1
kind: Pod
metadata: {name: privileged, namespace: $ns, labels: {probe: "true"}}
spec: {containers: [{name: x, image: $agnhost, securityContext: {privileged: true}}]}
YAML
rejected "a Pod that runs as root" "violates PodSecurity" <<YAML
apiVersion: v1
kind: Pod
metadata: {name: root, namespace: $ns, labels: {probe: "true"}}
spec:
  securityContext: {seccompProfile: {type: RuntimeDefault}}
  containers: [{name: x, image: $agnhost, securityContext: {runAsUser: 0, allowPrivilegeEscalation: false, capabilities: {drop: [ALL]}}}]
YAML
rejected "a load balancer for the model" "exceeded quota" <<YAML
apiVersion: v1
kind: Service
metadata: {name: public, namespace: $ns, labels: {probe: "true"}}
spec: {type: LoadBalancer, selector: {app: model-server}, ports: [{port: 80, targetPort: 8000}]}
YAML
rejected "more GPUs than the quota" "exceeded quota" <<YAML
apiVersion: v1
kind: Pod
metadata: {name: gpus, namespace: $ns, labels: {probe: "true"}}
spec:
  securityContext: {runAsNonRoot: true, runAsUser: 10001, seccompProfile: {type: RuntimeDefault}}
  containers:
    - name: x
      image: $agnhost
      resources: {limits: {nvidia.com/gpu: "3"}}
      securityContext: {allowPrivilegeEscalation: false, capabilities: {drop: [ALL]}}
YAML

echo "== The checks above notice when a rule is weakened"
sed 's#199.36.153.4/30#0.0.0.0/0#' workloads/ai-inference/networkpolicy.yaml | kubectl apply -f - > /dev/null
allowed "egress opened: the model server reaches the internet" $ns model-server 1.1.1.1:443
kubectl apply -f workloads/ai-inference/networkpolicy.yaml > /dev/null
kubectl label namespace other-team ai-access=true > /dev/null
allowed "label added: the other team reaches the model" other-team client model-server.$ns:8000
kubectl label namespace other-team ai-access- > /dev/null
blocked "rules restored" $ns model-server 1.1.1.1:443

if [[ $failed -ne 0 ]]; then echo "At least one check failed."; exit 1; fi
echo "Every check passed."
