# Secure GKE Autopilot for regulated AI workloads (Terraform)

[![ci](https://github.com/kanjanivikram/gke-autopilot-terraform/actions/workflows/terraform-ci.yml/badge.svg)](https://github.com/kanjanivikram/gke-autopilot-terraform/actions/workflows/terraform-ci.yml)

A private, regional GKE Autopilot platform for running AI models in banking, insurance, healthcare and other regulated environments. It ships the cluster, its network, customer-managed encryption, a signed-image supply chain, and a hardened open-model server (Gemma on vLLM, GPU-backed) that can reach Google APIs and nothing else. Three more layers are ready to switch on: a gateway that screens prompts with Model Armor, a private registry with scanned and signed images, and security alerts.

## Architecture

![Platform architecture: private GKE Autopilot cluster in a dedicated VPC, hardened model server that only reaches Google APIs, CMEK storage, Binary Authorization, and optional gateway, registry and alerts](docs/images/gke-ai-platform-architecture.svg)

**Administration**

1. The platform team reaches the control plane from an authorized CIDR range only. Requests without a login get nothing but the health checks.

**Inference request**

2. A client in a namespace labelled `ai-access=true` calls the internal Service. Network policies drop every other caller.
3. The Service forwards the request to the model server, which runs as non-root on an NVIDIA L4 GPU.
4. The model server reads weights from a CMEK-encrypted bucket through Cloud Storage FUSE. Workload Identity supplies the credentials, so there is no key to leak.
5. Optional: with `grant_vertex_ai_user = true`, the same identity can call Gemini on Vertex AI.

**Prompt screening (optional)**

6. Apps outside the cluster call an internal HTTPS gateway.
7. The gateway sends each prompt and each answer to Model Armor, which blocks prompt injection, personal data, malicious links and harmful content.

**Software supply chain**

8. Optional: GitHub Actions copies an image into Artifact Registry and waits for the vulnerability scan.
9. If there's no critical finding with a fix, it signs the image's digest with the `image-signer` HSM key.
10. The signature is stored as an attestation for the Binary Authorization attestor.
11. The cluster checks for that attestation before it runs an image. Dry-run mode only logs unsigned images; enforced mode blocks them.

**Egress**

12. Nodes have no public IPs and pull public images through Cloud NAT. Network policies keep the model server away from it. Once every image comes from your own registry, set `enable_cloud_nat = false`.

## What it builds

| Layer | Controls |
|---|---|
| Network | Custom VPC, subnet with Pod and Service ranges, VPC Flow Logs, Cloud NAT. Private DNS sends `googleapis.com`, `gcr.io` and `pkg.dev` to the restricted Google APIs range. Nodes have no public IPs |
| Cluster | Regional Autopilot on a release channel. Nodes run as their own service account with one role. The control plane is reachable only from authorized networks (or private-only), with no anonymous access and no roles for "everyone signed in". Workload Identity, Dataplane V2 network policies, managed Prometheus, weekend maintenance windows, deletion protection |
| Encryption | Cloud KMS key ring with **HSM-backed** keys on 90-day rotation: one for application-layer encryption of Kubernetes Secrets, one for AI model storage. A third, asymmetric key signs images. Node disks can have their own key too |
| Secrets | Secret Manager add-on, so Pods mount secrets from Secret Manager instead of storing them in etcd |
| Supply chain | **Binary Authorization** policy that requires a signed attestation from your CI attestor (dry-run by default), GKE security posture (workload config audit) |
| AI workload | GPU model server pinned by digest in a `restricted` Pod Security namespace. Default-deny network policies that open Google APIs only. Read-only weights, read-only root filesystem, no Kubernetes API token, a GPU quota, and no public load balancers |

### Optional layers

All three are off by default. Each one turns on when you set its variable.

| Layer | Variable | What you get |
|---|---|---|
| Prompt screening | `enable_prompt_screening` | A Model Armor template and what the gateway in [`workloads/ai-gateway`](workloads/ai-gateway) needs. If Model Armor can't answer, the request fails. Read [the limits](workloads/ai-gateway#limits) before you rely on it: streamed answers aren't screened |
| Image pipeline | `image_pipeline` | A CMEK-encrypted Artifact Registry repository where tags can't move. One GitHub repository can fill it, without stored keys. See [`examples/github-actions`](examples/github-actions) |
| Security alerts | `security_alert_email` | 10 alerts: unsigned images, breakglass, shells in Pods, new cluster admins, changed network policies, swapped model weights, destroyed keys and more. Each email says who did it and what to do next |

### What has been tested

Everything below except the GPU ran on Google Cloud in December 2026, inside a project of the [landing zone](https://github.com/kanjanivikram/gcp-landing-zone-terraform), and was destroyed afterwards. A small stand-in took the place of vLLM, with the same Pod settings.

| Part | What happened on real Google Cloud |
|---|---|
| Network, keys, cluster | 84 resources, and a second plan showed no changes. Nodes ran as their own service account. Anonymous requests got 401, and a role for "everyone signed in" was refused |
| Model server Pod | Read its weights from Cloud Storage with Workload Identity. Reached Google APIs, and not the internet |
| Binary Authorization, enforced | An unsigned image was refused. A signed one ran from the private registry with Cloud NAT off |
| Image pipeline | Pushed, scanned and signed as the pipeline's service account. A pushed tag couldn't be moved. Signing in from GitHub itself wasn't tested |
| AI gateway | A normal question got an answer. A prompt injection, and an answer with an SSN and card number, got 403. The same answer as a stream got through |
| Security alerts | All 10 fired when triggered on purpose |
| Enforced VPC Service Controls | The platform kept working. A copy of data to a bucket outside the perimeter was blocked |
| GPU, vLLM and a real model | Not yet |

CI also attacks the network policies, Pod Security and quota on a throwaway Kubernetes cluster in every pull request.

## AI security in this repo

See [`docs/ai-security.md`](docs/ai-security.md) for the full threat model. In short:

| Risk | Control here |
|---|---|
| Model weights stolen or swapped | CMEK bucket with public access prevention, read-only access for one identity, object versioning, an optional alert on every change |
| Keys leaked from a Pod | No service account keys anywhere: Workload Identity Federation grants the Kubernetes service account directly |
| Prompts or weights sent to an attacker | The model server can only open connections to Google APIs. With the landing zone, a VPC Service Controls perimeter also stops copies to someone else's Google Cloud project |
| Prompt injection and jailbreaks | Optional Model Armor gateway screens prompts and answers |
| Sensitive prompts in logs | vLLM request logging turned off; Data Access audit logs record *who* called the model without storing the prompt |
| Compromised container escalates | Non-root, all capabilities dropped, no privilege escalation, RuntimeDefault seccomp, Pod Security `restricted` |
| Unpatched images | Optional pipeline: Artifact Registry scans every image, and critical findings with a fix stop the signature. Release channel for node patching |

## What's in this repo

| Folder | What it holds |
|---|---|
| `terraform/` | All the Terraform. The files at this level wire the modules into one platform |
| `terraform/modules/network` | VPC, subnet with Pod and Service ranges, private DNS for Google APIs, Cloud NAT |
| `terraform/modules/kms` | Key ring and three keys: Kubernetes Secrets, model storage, image signing |
| `terraform/modules/gke-autopilot` | The private Autopilot cluster, its security settings and the nodes' service account |
| `terraform/modules/binary-authorization` | Attestor and policy that check for signed images |
| `terraform/modules/ai-workload` | Model bucket and Workload Identity access for the model server |
| `terraform/modules/image-pipeline` | Optional: private registry and the GitHub identity that fills it |
| `terraform/modules/prompt-screening` | Optional: Model Armor template |
| `terraform/modules/security-alerts` | Optional: alert policies |
| `terraform/environments/sandbox` | **What you deploy.** A small set of settings that calls the platform |
| `workloads/ai-inference` | Kubernetes manifests for the model server (vLLM and Gemma on an L4 GPU) |
| `workloads/overlays/production` | The same model server with two replicas, no downtime during updates, and the image from your registry |
| `workloads/ai-gateway` | Optional: internal HTTPS gateway with Model Armor |
| `workloads/smoke-test` | A tiny Pod that tests the network policies from inside, no GPU needed |
| `terraform/tests`, `terraform/modules/*/tests` | Unit tests. They need no cloud account |
| `scripts/` | Attack tests for a throwaway Kubernetes cluster, and a check that the unit tests catch weakened controls |
| `examples/github-actions` | A workflow that copies, scans and signs images |
| `docs/` | Diagram, [AI threat model](docs/ai-security.md) and [design decisions](docs/decisions.md) |

## Deploy it

You need a Google Cloud project with billing on, the `gcloud` CLI, `kubectl`, and Terraform 1.9 or later. Your account needs Owner on the project, or these roles: Kubernetes Engine Admin, Compute Network Admin, DNS Administrator, Service Account Admin, Service Account User, Cloud KMS Admin, Storage Admin, Binary Authorization Policy Editor and Attestor Admin, Container Analysis Notes Editor, Service Usage Admin and Project IAM Admin. The optional layers also need Artifact Registry Admin and Workload Identity Pool Admin, Model Armor Admin, or Monitoring Admin.

[Cloud Shell](https://shell.cloud.google.com) works too, but Terraform isn't preinstalled there. [Install it](https://developer.hashicorp.com/terraform/install) first.

**1. Get the code and sign in**

```bash
git clone https://github.com/kanjanivikram/gke-autopilot-terraform
cd gke-autopilot-terraform/terraform/environments/sandbox
gcloud auth application-default login   # skip this in Cloud Shell
gcloud config set project YOUR_PROJECT_ID
gcloud services enable aiplatform.googleapis.com binaryauthorization.googleapis.com \
  cloudkms.googleapis.com cloudresourcemanager.googleapis.com compute.googleapis.com \
  container.googleapis.com containeranalysis.googleapis.com containerscanning.googleapis.com \
  dns.googleapis.com iam.googleapis.com secretmanager.googleapis.com serviceusage.googleapis.com storage.googleapis.com
```

Terraform turns these on too, but doing it now matters in a new project: some APIs refuse calls for up to 5 minutes after you enable them.

**2. Write your settings**

```bash
cat > terraform.tfvars <<EOF
project_id = "$(gcloud config get-value project)"
my_ip_cidr = "$(curl -4 -s https://ifconfig.me)/32"
EOF
```

`my_ip_cidr` is the only address that can reach the cluster's control plane. If your IP changes, update it and apply again.

**3. Deploy**

```bash
terraform init
terraform plan
terraform apply
```

This takes 5 to 10 minutes. Most of it is the cluster.

**4. Test it**

```bash
$(terraform output -raw get_credentials_command)
cd ../../../workloads
kubectl apply -f ai-inference/namespace.yaml -f ai-inference/networkpolicy.yaml -f smoke-test/network-test.yaml
kubectl wait -n ai-inference --for=jsonpath='{.status.phase}'=Succeeded pod/network-test --timeout=10m
kubectl logs -n ai-inference network-test
```

The first node takes 2 to 3 minutes to start. If `kubectl logs` says `No agent available`, wait a minute and run it again.

The last line should say `PASS: Google APIs answer, the internet is blocked`, and the addresses above it should start with `199.36.153`.

**5. Delete everything**

```bash
cd ../terraform/environments/sandbox
terraform destroy
```

If you set up the AI gateway, [delete it first](workloads/ai-gateway#take-it-down). Kubernetes made its load balancer, so Terraform doesn't know about it, and the network can't be deleted while it exists.

This takes about 6 minutes. Google Cloud keeps destroyed key versions for 30 days before it erases them, and empty key rings stay listed for good. Each deployment uses a new key ring name, so you can deploy again right away.

> The cluster costs $0.10 an hour before GKE's monthly free credit. HSM keys, running Pods and GPUs cost extra. Set `kms_protection_level = "SOFTWARE"` for a cheaper test, and destroy the sandbox when you finish.

### If the deploy stops

| Error | What to do |
|---|---|
| `inactiveBillingState` while the cluster is created | Billing was turned on a short while ago and Cloud DNS hasn't noticed. This took more than an hour once. Then run `terraform apply` again, which replaces the failed cluster |
| `dial tcp ... connection refused` or `cannot assign requested address`, in Cloud Shell | Cloud Shell limits how many connections open at once. Run it again with `terraform apply -parallelism=4` |

### Make a production environment

```bash
cp -r terraform/environments/sandbox terraform/environments/production
```

Then, in the new folder:

- set `deletion_protection = true` in `main.tf`
- turn on `image_pipeline` and `security_alert_email`
- set `binauthz_enforcement_mode = "ENFORCED_BLOCK_AND_AUDIT_LOG"` once the dry-run logs are clean
- set `encrypt_node_disks = true`, and `enable_cloud_nat = false` once every image comes from your registry
- deploy `workloads/overlays/production` instead of `workloads/ai-inference`
- rename `backend.tf.example` to `backend.tf` and point it at your state bucket

Then check the cluster version. GKE security bulletin [GCP-2026-097](https://docs.cloud.google.com/kubernetes-engine/security-bulletins) lets someone who can edit cluster settings or ComputeClasses attach a more powerful service account to new nodes. It affects Autopilot clusters below 1.34.13-gke.1051000, 1.35.10-gke.1122000, 1.36.5-gke.2262000 and 1.37.2-gke.1042000, and the bulletin also has a permission check to turn on:

```bash
gcloud container clusters describe CLUSTER --region REGION --format='value(currentMasterVersion)'
```

### Use it from your own Terraform

```hcl
module "platform" {
  source = "github.com/kanjanivikram/gke-autopilot-terraform//terraform"

  project_id = "my-ai-project"

  master_authorized_networks = [
    { cidr_block = "203.0.113.10/32", display_name = "my-workstation" },
  ]
}
```

You can also call one module on its own, for example `//terraform/modules/network`.

### Deploy the model server

This part needs an NVIDIA L4 GPU quota in your region, and model weights you're licensed to use (for example Gemma 2 2B IT). The GPU workload has not been tested end to end yet.

From `terraform/environments/sandbox`:

```bash
gcloud storage cp -r ./gemma-2-2b-it gs://$(terraform output -raw model_bucket)/

BUCKET=$(terraform output -raw model_bucket)
cd ../../../workloads/ai-inference
sed -i "s/MODEL_BUCKET/$BUCKET/" deployment.yaml
kubectl apply -k .
kubectl rollout status -n ai-inference deployment/model-server --timeout=20m
```

The first start takes a while: GKE adds a GPU node, pulls an image of more than 10 GB and loads the weights.

Call it from a namespace labelled `ai-access=true`:

```bash
curl http://model-server.ai-inference:8000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{"model":"gemma-2-2b-it","messages":[{"role":"user","content":"Hello"}]}'
```

### Screen prompts, or fill your own registry

[`workloads/ai-gateway`](workloads/ai-gateway) has the steps for the Model Armor gateway. [`examples/github-actions`](examples/github-actions) has the steps for scanned and signed images.

To sign an image by hand:

```bash
gcloud beta container binauthz attestations sign-and-create \
  --artifact-url="us-docker.pkg.dev/PROJECT/repo/app@sha256:DIGEST" \
  --attestor="$(terraform output -raw binauthz_attestor)" \
  --attestor-project="$(gcloud config get-value project)" \
  --keyversion="$(terraform output -raw image_signing_key)/cryptoKeyVersions/1"
```

## Inputs

Inputs of the platform in `terraform/`. The sandbox sets the ones it needs.

| Name | Description | Default |
|---|---|---|
| `project_id` | Project for the platform | required |
| `region` | Region for subnet, cluster, keys and bucket | `us-central1` |
| `cluster_name` / `network_name` | Names | `autopilot-main` / `gke-vpc` |
| `subnet_cidr` / `pods_cidr` / `services_cidr` | IP ranges | `10.10.0.0/20`, `10.20.0.0/16`, `10.30.0.0/20` |
| `master_ipv4_cidr_block` | /28 for the control plane | `172.16.0.0/28` |
| `master_authorized_networks` | CIDRs allowed to reach the control plane | `[]` |
| `enable_private_endpoint` | Private-only control plane | `false` |
| `enable_dns_endpoint` | Also reach the control plane by DNS name, with IAM as the gate | `false` |
| `rbac_security_group` | Google Group for Kubernetes RBAC, `gke-security-groups@YOUR_DOMAIN` | `null` |
| `private_google_apis` | Google APIs resolve to the restricted range. The model server's network policy depends on it | `true` |
| `enable_cloud_nat` | A way out to the internet for nodes | `true` |
| `release_channel` | `RAPID`, `REGULAR`, `STABLE` | `REGULAR` |
| `kms_protection_level` / `kms_rotation_period` | Key protection and rotation | `HSM` / 90 days |
| `encrypt_node_disks` | Node boot disks use their own key | `false` |
| `security_posture_mode` | GKE security posture | `BASIC` |
| `binauthz_enforcement_mode` | Dry-run or block unsigned images | `DRYRUN_AUDIT_LOG_ONLY` |
| `binauthz_allowlist_patterns` | Images exempt from attestation | `[]` |
| `maintenance_start_time` / `maintenance_end_time` / `maintenance_recurrence` | Change window | weekends 05:00–11:00 UTC |
| `image_pipeline` | Numeric GitHub repository and owner IDs, branch, environment | `null` |
| `enable_prompt_screening` / `proxy_only_cidr` | Model Armor template, and the gateway's proxy range | `false` / `10.40.0.0/23` |
| `security_alert_email` | Add the alerts and send them here | `null` |
| `ai_namespace` / `ai_service_account` | Model server identity | `ai-inference` / `model-server` |
| `grant_vertex_ai_user` | Let the model server call Vertex AI | `false` |
| `api_wait_duration` | Pause after turning on APIs | `60s` |
| `labels` | Extra labels for the cluster and bucket | `{}` |
| `deletion_protection` | Block destroy; also keeps the model bucket | `true` |

## Outputs

`cluster_name`, `cluster_endpoint` (sensitive), `get_credentials_command`, `network_name`, `workload_identity_pool`, `ai_workload_principal`, `model_bucket`, `binauthz_attestor`, `image_signing_key`, `node_service_account`, `image_pipeline`, `model_armor_template`, `security_alerts`.

## How it's checked

Every pull request runs four jobs:

- `terraform fmt`, `terraform validate` on every module and environment, and `tflint` with the Google Cloud rules
- 30 unit tests with `terraform test` and mocked providers. Then `scripts/sabotage-tests.sh` weakens 22 controls one at a time (nodes with the Editor role, any repository can sign, prompts in the logs) and fails if the tests don't notice
- `scripts/cluster-tests.sh` on a throwaway Kubernetes cluster. It acts as a hijacked model server and tries to reach the internet, the Kubernetes API and other teams' Pods. It also tries to start privileged Pods, open a public load balancer and take extra GPUs
- a `checkov` scan of the Terraform, the manifests and the workflows. Each exception sits next to its resource with the reason

Run them yourself, no Google Cloud account needed:

```bash
terraform -chdir=terraform init -backend=false && terraform -chdir=terraform test
kind create cluster --config scripts/kind.yaml && scripts/cluster-tests.sh
```

GitHub Actions are pinned to commit SHAs, and Dependabot proposes updates every month. See [`SECURITY.md`](SECURITY.md) and [`CONTRIBUTING.md`](CONTRIBUTING.md).

## Works with the landing zone

Deploy this into a project from [gcp-landing-zone-terraform](https://github.com/kanjanivikram/gcp-landing-zone-terraform) to get org-wide audit logging, data residency and exfiltration controls around the cluster and Vertex AI. Create the project with its `workload_projects` input, or add an existing project number to `vpc_sc_project_numbers`.

Once the perimeter is enforced, API calls have to be billed to a project inside it. Cloud Shell bills them to its own project, and Terraform then fails with `vpcServiceControls`. Set this first:

```bash
export GOOGLE_CLOUD_QUOTA_PROJECT=YOUR_PROJECT_ID
```

If you use the image pipeline, add its service account to `vpc_sc_trusted_identities` in the landing zone. GitHub pushes from outside the perimeter.

The two have been deployed together. The landing zone stops Google Cloud from giving default service accounts any role, so the nodes here bring their own. Its perimeter protects the restricted Google APIs range, and that's the only range the model server can reach.

## License

Apache 2.0
