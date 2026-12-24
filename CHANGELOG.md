# Changelog

## 2026-12-24

Everything except the GPU deployed to real Google Cloud, inside the landing zone, then attacked and destroyed.

### Fixed

- The model server could open HTTPS connections to any address on the internet. It can now reach Google APIs only.
- Nodes ran as the Compute Engine default service account. They now have their own, with one role. This also fixes clusters in projects under the landing zone, where the default account has no roles and logging would fail.
- A slow model load could be mistaken for a crash and restarted in a loop. A startup probe now allows 15 minutes.
- The README promised vulnerability scanning in GKE, which Google shut down. Artifact Registry does it now.
- The AI gateway's load balancer never came up. The route matched on the HTTP method, which Kubernetes accepts and GKE refuses. Found by deploying it.
- Certificate Manager is turned on with `enable_prompt_screening`, so the certificate upload no longer fails right after you enable the API by hand.

### Added

- Optional gateway that screens prompts and answers with Model Armor
- Optional private registry, filled by GitHub Actions with scanned and signed images, without stored keys
- Optional security alerts: 10 alerts on audit logs
- Production overlay with two replicas and updates without downtime
- No anonymous access to the control plane, no roles for "everyone signed in", no kubelet read-only port
- GPU quota, and no public load balancers in the model's namespace
- `encrypt_node_disks`, `enable_cloud_nat`, `enable_dns_endpoint`, `rbac_security_group`
- 30 unit tests, a script that checks they catch weakened controls, and attack tests on a real Kubernetes cluster

### Changed

- vLLM 0.6.4 is now 0.35.0, pinned by digest. It runs as the image's own user with a read-only root filesystem.
- The Google provider moved from version 7 to 8. Run `terraform init -upgrade` once.
- `checkov` findings now fail the build, and GitHub Actions are pinned to commit SHAs

### Removed

- `vulnerability_mode`. Delete it from your settings.

### Upgrading an existing cluster

Read the plan before you apply. The new node identity applies to new nodes, so expect nodes to be replaced. Apply the Terraform first and the workloads second: the new network policy needs the private DNS zones.

## 2026-12-22

First version deployed to real Google Cloud: private Autopilot cluster, customer-managed keys, Binary Authorization in dry-run and the model bucket.
