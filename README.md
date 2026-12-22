# Secure GKE Autopilot for Regulated AI Workloads (Terraform)

[![ci](https://github.com/kanjanivikram/gke-autopilot-terraform/actions/workflows/terraform-ci.yml/badge.svg)](https://github.com/kanjanivikram/gke-autopilot-terraform/actions/workflows/terraform-ci.yml)

A private, regional GKE Autopilot platform for running AI models in banking, insurance, healthcare and other regulated environments. It ships the cluster, its network, customer-managed encryption, a signed-image supply chain, and a hardened open-model serving workload (Gemma on vLLM, GPU-backed) that never needs a service account key.

## Architecture

![Platform architecture: private GKE Autopilot cluster in a dedicated VPC, hardened model server, CMEK storage, Binary Authorization and Cloud NAT](docs/images/gke-ai-platform-architecture.svg)

**Administration**

1. The platform team reaches the control plane from an authorized CIDR range only.

**Inference request**

2. A client in a namespace labelled `ai-access=true` calls the internal Service. Network policies drop every other caller.
3. The Service forwards the request to the model server, which runs as non-root on an NVIDIA L4 GPU.
4. The model server reads weights from a CMEK-encrypted bucket through Cloud Storage FUSE. Workload Identity supplies the credentials, so there is no key to leak.
5. Optional: with `grant_vertex_ai_user = true`, the same identity can call Gemini on Vertex AI.

**Software supply chain**

6. Your CI pipeline builds and scans an image, then signs its digest with the `image-signer` HSM key.
7. The signature is stored as an attestation for the Binary Authorization attestor.
8. The cluster checks for that attestation before it runs an image. Dry-run mode only logs unsigned images; enforced mode blocks them.

**Egress**

9. Nodes have no public IPs. Outbound internet traffic leaves through Cloud NAT.

Dashed boxes are optional or yours to provide.

## What it builds

| Layer | Controls |
|---|---|
| Network | Custom VPC, subnet with Pod and Service ranges, VPC Flow Logs, Private Google Access, Cloud NAT. Nodes have no public IPs |
| Cluster | Regional Autopilot on a release channel; control plane reachable only from authorized networks (or private-only); Workload Identity; Dataplane V2 network policy enforcement; managed Prometheus; weekend maintenance windows; deletion protection |
| Encryption | Cloud KMS key ring with **HSM-backed** keys on 90-day rotation: one for application-layer encryption of Kubernetes Secrets, one for AI model storage, one asymmetric key for signing images |
| Secrets | Secret Manager add-on, so Pods mount secrets from Secret Manager instead of storing them in etcd |
| Supply chain | **Binary Authorization** policy that requires a signed attestation from your CI attestor (dry-run by default); container vulnerability scanning; GKE security posture (workload config audit and vulnerability scanning) |
| AI workload | GPU model server in a `restricted` Pod Security namespace, default-deny network policies, read-only model weights from a CMEK bucket through Cloud Storage FUSE, prompt and response logging turned off, optional Vertex AI access through Workload Identity |
| CI | `terraform fmt`, `validate`, `tflint`, **kubeconform** schema checks for the manifests, and a **checkov** security scan of Terraform and Kubernetes |

## AI security in this repo

See [`docs/ai-security.md`](docs/ai-security.md) for the full threat model. In short:

| Risk | Control here |
|---|---|
| Model weights stolen or swapped | CMEK bucket with public access prevention, read-only mount, object versioning, Binary Authorization on the serving image |
| Keys leaked from a Pod | No service account keys anywhere: Workload Identity Federation grants the Kubernetes service account directly |
| Prompt data exfiltrated | Default-deny egress, private nodes, and (with the landing zone) a VPC Service Controls perimeter around Vertex AI and Cloud Storage |
| Sensitive prompts in logs | vLLM request logging turned off; Data Access audit logs record *who* called the model without storing the prompt |
| Compromised container escalates | Non-root, all capabilities dropped, no privilege escalation, RuntimeDefault seccomp, Pod Security `restricted` |
| Unpatched images | Container scanning and GKE vulnerability scanning; release channel for node patching |

## What's in this repo

| Folder | What it holds |
|---|---|
| `terraform/` | All the Terraform. The files at this level wire the modules into one platform |
| `terraform/modules/network` | VPC, subnet with Pod and Service ranges, Cloud Router, Cloud NAT |
| `terraform/modules/kms` | Key ring and three keys: Kubernetes Secrets, model storage, image signing |
| `terraform/modules/gke-autopilot` | The private Autopilot cluster and its security settings |
| `terraform/modules/binary-authorization` | Attestor and policy that check for signed images |
| `terraform/modules/ai-workload` | Model bucket and Workload Identity access for the model server |
| `terraform/environments/sandbox` | **What you deploy.** A small set of settings that calls the platform |
| `workloads/ai-inference` | Kubernetes manifests for the model server (vLLM and Gemma on an L4 GPU) |
| `workloads/smoke-test` | A tiny Pod that tests DNS through the network policies, no GPU needed |
| `docs/` | Diagram and AI threat model |

## Deploy it

You need a Google Cloud project with billing on, the `gcloud` CLI, `kubectl`, and Terraform 1.9 or later. Your account needs Owner on the project, or these roles: Kubernetes Engine Admin, Compute Network Admin, Cloud KMS Admin, Storage Admin, Binary Authorization Policy Editor and Attestor Admin, Container Analysis Notes Editor, Service Usage Admin and Project IAM Admin.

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
  secretmanager.googleapis.com serviceusage.googleapis.com storage.googleapis.com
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

The cluster takes about 8 minutes. The rest takes about 2.

**4. Test it**

```bash
$(terraform output -raw get_credentials_command)
cd ../../../workloads
kubectl apply -f ai-inference/namespace.yaml -f ai-inference/networkpolicy.yaml -f smoke-test/dns-test.yaml
kubectl wait -n ai-inference --for=jsonpath='{.status.phase}'=Succeeded pod/dns-test --timeout=10m
kubectl logs -n ai-inference dns-test
```

The first node takes 2 to 3 minutes to start. If `kubectl logs` says `No agent available`, wait a minute and run it again.

IP addresses for `storage.googleapis.com` in the output mean the cluster can pull images through Cloud NAT and the network policies let DNS through.

**5. Delete everything**

```bash
cd ../terraform/environments/sandbox
terraform destroy
```

This takes about 6 minutes. Google Cloud keeps destroyed key versions for 30 days before it erases them, and empty key rings stay listed for good. Each deployment uses a new key ring name, so you can deploy again right away.

> The cluster costs $0.10 an hour before GKE's monthly free credit. HSM keys, running Pods and GPUs cost extra. Set `kms_protection_level = "SOFTWARE"` for a cheaper test, and destroy the sandbox when you finish.

### Make a production environment

```bash
cp -r terraform/environments/sandbox terraform/environments/production
```

Then, in the new folder:

- set `deletion_protection = true` in `main.tf`
- set `binauthz_enforcement_mode = "ENFORCED_BLOCK_AND_AUDIT_LOG"` once the dry-run logs are clean
- rename `backend.tf.example` to `backend.tf` and point it at your state bucket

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

This part needs an NVIDIA L4 GPU quota in your region, and model weights you're licensed to use (for example Gemma 2 2B IT). The Terraform and the smoke test above have been deployed to a real project; the GPU workload has not been tested end to end yet.

From `terraform/environments/sandbox`:

```bash
gcloud storage cp -r ./gemma-2-2b-it gs://$(terraform output -raw model_bucket)/

BUCKET=$(terraform output -raw model_bucket)
cd ../../../workloads/ai-inference
sed -i "s/MODEL_BUCKET/$BUCKET/" deployment.yaml
kubectl apply -k .
```

Call it from a namespace labelled `ai-access=true`:

```bash
curl http://model-server.ai-inference:8000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{"model":"gemma-2-2b-it","messages":[{"role":"user","content":"Hello"}]}'
```

### Sign images (Binary Authorization)

In CI, after building and scanning an image, sign it with the attestor:

```bash
gcloud beta container binauthz attestations sign-and-create \
  --artifact-url="us-docker.pkg.dev/PROJECT/repo/app@sha256:DIGEST" \
  --attestor="$(terraform output -raw binauthz_attestor)" \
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
| `release_channel` | `RAPID`, `REGULAR`, `STABLE` | `REGULAR` |
| `kms_protection_level` / `kms_rotation_period` | Key protection and rotation | `HSM` / 90 days |
| `security_posture_mode` / `vulnerability_mode` | GKE security posture | `BASIC` / `VULNERABILITY_BASIC` |
| `binauthz_enforcement_mode` | Dry-run or block unsigned images | `DRYRUN_AUDIT_LOG_ONLY` |
| `binauthz_allowlist_patterns` | Images exempt from attestation | `[]` |
| `maintenance_start_time` / `maintenance_end_time` / `maintenance_recurrence` | Change window | weekends 05:00–11:00 UTC |
| `ai_namespace` / `ai_service_account` | Model server identity | `ai-inference` / `model-server` |
| `grant_vertex_ai_user` | Let the model server call Vertex AI | `false` |
| `api_wait_duration` | Pause after turning on APIs | `60s` |
| `labels` | Extra labels for the cluster and bucket | `{}` |
| `deletion_protection` | Block destroy; also keeps the model bucket | `true` |

## Outputs

`cluster_name`, `cluster_endpoint` (sensitive), `get_credentials_command`, `network_name`, `workload_identity_pool`, `ai_workload_principal`, `model_bucket`, `binauthz_attestor`, `image_signing_key`.

## Works with the landing zone

Deploy this into a project inside the perimeter from [gcp-landing-zone-terraform](https://github.com/kanjanivikram/gcp-landing-zone-terraform) (add the project number to `vpc_sc_project_numbers`) to get org-wide audit logging, data residency and exfiltration controls around the cluster and Vertex AI.

## License

Apache 2.0
