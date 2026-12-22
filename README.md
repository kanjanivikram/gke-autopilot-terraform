# GKE Autopilot (Terraform)

A private, regional GKE Autopilot cluster with sensible security defaults, plus the VPC it runs in. Apply it, run one `gcloud` command, and `kubectl` works.

## Architecture

```mermaid
flowchart LR
  you["Your workstation<br/>(authorized network)"] -->|HTTPS| cp["GKE control plane<br/>private + public endpoint"]
  subgraph vpc["VPC: gke-vpc"]
    subgraph subnet["Subnet 10.10.0.0/20"]
      nodes["Autopilot nodes<br/>(private IPs only)"]
    end
    pods["Pods 10.20.0.0/16"]
    svcs["Services 10.30.0.0/20"]
  end
  cp --> nodes
  nodes --> nat["Cloud NAT"] --> internet(("Internet"))
  nodes -. Private Google Access .-> gapis["Google APIs"]
```

## What it creates

| Area | Resources |
|---|---|
| APIs | Enables Compute Engine and Kubernetes Engine |
| Network | Custom-mode VPC, a subnet with Pod and Service secondary ranges, VPC Flow Logs, Private Google Access, and Cloud Router plus Cloud NAT for outbound traffic |
| Cluster | Regional GKE Autopilot cluster on a release channel, with private nodes, a control plane locked to the networks you allow, Binary Authorization enforcement and Workload Identity (always on in Autopilot) |

## Security defaults

- **No public IPs on nodes.** Egress goes through Cloud NAT; Google APIs are reached privately.
- **Control plane access is allow-listed.** Only the CIDRs in `master_authorized_networks` can reach it. Set `enable_private_endpoint = true` to remove the public endpoint completely.
- **Workload Identity** instead of service account keys. Bind a Kubernetes service account to a Google service account with `roles/iam.workloadIdentityUser`.
- **Binary Authorization** is enforced with the project's policy, so you can require signed images later without touching the cluster.
- **Deletion protection** is on by default.

## Usage

```hcl
module "gke" {
  source = "github.com/kanjanivikram/gke-autopilot-terraform"

  project_id = "my-project"
  region     = "us-central1"

  master_authorized_networks = [
    { cidr_block = "203.0.113.10/32", display_name = "my-workstation" },
  ]
}
```

Runnable example:

```bash
cd examples/basic
cp terraform.tfvars.example terraform.tfvars   # set your project and IP
gcloud auth application-default login
terraform init && terraform apply
$(terraform output -raw get_credentials_command)
kubectl get nodes
```

> Autopilot bills per Pod resource request. Run `terraform destroy` when you finish testing (the example turns deletion protection off).

## Inputs

| Name | Description | Default |
|---|---|---|
| `project_id` | Project for the network and cluster | required |
| `region` | Region for the subnet and cluster | `us-central1` |
| `cluster_name` | Cluster name | `autopilot-main` |
| `network_name` | VPC name | `gke-vpc` |
| `subnet_cidr` / `pods_cidr` / `services_cidr` | Node, Pod and Service ranges | `10.10.0.0/20`, `10.20.0.0/16`, `10.30.0.0/20` |
| `master_ipv4_cidr_block` | /28 for the control plane | `172.16.0.0/28` |
| `master_authorized_networks` | CIDRs allowed to reach the control plane | `[]` |
| `enable_private_endpoint` | Private-only control plane | `false` |
| `release_channel` | `RAPID`, `REGULAR` or `STABLE` | `REGULAR` |
| `deletion_protection` | Block `terraform destroy` | `true` |

## Outputs

| Name | Description |
|---|---|
| `cluster_name` | Cluster name |
| `cluster_endpoint` | Control plane endpoint (sensitive) |
| `get_credentials_command` | `gcloud` command to configure `kubectl` |
| `network_name` | VPC name |
| `workload_identity_pool` | `PROJECT_ID.svc.id.goog` |

## Roadmap

- [ ] Example workload using Workload Identity to read from Cloud Storage
- [ ] Gateway API with a global external load balancer
- [ ] Optional Shared VPC host project
- [ ] Cloud Deploy pipeline example

## License

Apache 2.0
