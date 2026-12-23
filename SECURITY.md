# Security policy

## Reporting a vulnerability

Please do not open a public issue for security problems. Use GitHub's **Report a vulnerability** button on the Security tab of this repository to send a private advisory. You'll get a reply within 5 working days.

## Supported versions

Only the latest commit on `main` gets fixes.

## How this repository is checked

Every pull request and every push to `main` runs these. Any failure turns the build red.

| Check | Tool |
|---|---|
| Formatting | `terraform fmt` |
| Schema validation of the platform, modules and environments | `terraform validate` |
| Lint, with the Google Cloud rules | `tflint` |
| 30 unit tests with mocked providers | `terraform test` |
| Do the tests catch a weakened control? | `scripts/sabotage-tests.sh` |
| Attack tests on a real Kubernetes cluster | `scripts/cluster-tests.sh` |
| Every pinned image exists | `scripts/check-images.sh` |
| Terraform, Kubernetes and workflow security scan | `checkov`, with results in the Security tab |

GitHub Actions are pinned to full commit SHAs and run with a read-only token. Only the scan job may write, and only to the Security tab. Dependabot proposes version updates every month.

## Safe use

- Apply to a sandbox project first, and keep `binauthz_enforcement_mode` in dry-run until the audit logs are clean.
- Only upload model weights you're licensed to use, and record their source and checksum.
- Pin container images by digest so Binary Authorization can verify them.
- Give `ai-access=true` only to namespaces you trust. The label is the key to the model, and it goes around the Model Armor gateway.
- Keep the right to edit cluster settings and ComputeClasses to a few people, and update clusters affected by GKE security bulletin GCP-2026-097.
- Never commit `terraform.tfvars` or state files. `.gitignore` excludes them.
- Store state in a CMEK-encrypted Cloud Storage backend with versioning and restricted access.
