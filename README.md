# Secure GKE Autopilot for Regulated AI Workloads (Terraform)

[![ci](https://github.com/kanjanivikram/gke-autopilot-terraform/actions/workflows/terraform-ci.yml/badge.svg)](https://github.com/kanjanivikram/gke-autopilot-terraform/actions/workflows/terraform-ci.yml)

A private, regional GKE Autopilot platform for running AI models in banking, insurance, healthcare and other regulated environments. It ships the cluster, its network, customer-managed encryption, a signed-image supply chain, and a hardened open-model serving workload (Gemma on vLLM, GPU-backed) that never needs a service account key.

## Architecture

```mermaid
flowchart LR
  client["Allowed namespaces<br/>(label ai-access=true)"] -->|"8000/TCP<br/>NetworkPolicy"| ms
  subgraph cluster["GKE Autopilot · private nodes · Dataplane V2"]
    subgraph ns["ns ai-inference · Pod Security: restricted"]
      ms["model-server<br/>vLLM + Gemma on NVIDIA L4<br/>non-root · caps dropped"]
    end
  end
  ms -->|"Workload Identity<br/>(no keys)"| bucket[("Model bucket<br/>CMEK · no public access · versioned")]
  ms -. optional .-> vertex["Vertex AI / Gemini"]
  ci["CI pipeline"] -->|"sign attestation<br/>HSM key"| attestor["Binary Authorization<br/>attestor"]
  attestor -->|"only signed images run"| cluster
  kms["Cloud KMS (HSM)"] -. encrypts .-> secrets["Kubernetes Secrets"]
  kms -. encrypts .-> bucket
  cluster --> nat["Cloud NAT"] --> internet(("Internet"))
  you["Your workstation<br/>(authorized network)"] --> cluster
```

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

## Usage

```hcl
module "gke" {
  source = "github.com/kanjanivikram/gke-autopilot-terraform"

  project_id = "my-ai-project"
  region     = "us-central1"

  master_authorized_networks = [
    { cidr_block = "203.0.113.10/32", display_name = "my-workstation" },
  ]

  kms_protection_level      = "HSM"
  binauthz_enforcement_mode = "DRYRUN_AUDIT_LOG_ONLY"
  grant_vertex_ai_user      = true
}
```

### Deploy the model server

```bash
cd examples/basic
cp terraform.tfvars.example terraform.tfvars   # set your project and IP
terraform init && terraform apply
$(terraform output -raw get_credentials_command)

# Upload model weights you're licensed to use (for example Gemma 2 2B IT)
gcloud storage cp -r ./gemma-2-2b-it gs://$(terraform output -raw model_bucket)/

cd ../../workloads/ai-inference
sed -i "s/MODEL_BUCKET/$(terraform -chdir=../../examples/basic output -raw model_bucket)/" deployment.yaml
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

When the audit logs show no unexpected images, set `binauthz_enforcement_mode = "ENFORCED_BLOCK_AND_AUDIT_LOG"`.

> Autopilot bills per Pod resource request, and L4 GPUs cost money while they run. Delete the workload and run `terraform destroy` when you finish testing.

## Inputs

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
| `deletion_protection` | Block destroy; also keeps the model bucket | `true` |

## Outputs

`cluster_name`, `cluster_endpoint` (sensitive), `get_credentials_command`, `network_name`, `workload_identity_pool`, `ai_workload_principal`, `model_bucket`, `binauthz_attestor`, `image_signing_key`.

## Works with the landing zone

Deploy this into a project inside the perimeter from [gcp-landing-zone-terraform](https://github.com/kanjanivikram/gcp-landing-zone-terraform) (add the project number to `vpc_sc_project_numbers`) to get org-wide audit logging, data residency and exfiltration controls around the cluster and Vertex AI.

## License

Apache 2.0
