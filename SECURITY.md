# Security policy

## Reporting a vulnerability

Please do not open a public issue for security problems. Use GitHub's **Report a vulnerability** button on the Security tab of this repository to send a private advisory. You'll get a reply within 5 working days.

## Supported versions

Only the latest commit on `main` gets fixes.

## How this repository is checked

| Check | Tool | When |
|---|---|---|
| Formatting | `terraform fmt` | Every push and pull request |
| Schema validation | `terraform validate` (platform, modules and environments) | Every push and pull request |
| Lint | `tflint` | Every push and pull request |
| Kubernetes manifest schemas | `kubeconform` | Every push and pull request |
| Terraform and Kubernetes security scan | `checkov` | Every push and pull request |

## Safe use

- Apply to a sandbox project first, and keep `binauthz_enforcement_mode` in dry-run until the audit logs are clean.
- Only upload model weights you're licensed to use, and record their source and checksum.
- Pin container images by digest so Binary Authorization can verify them.
- Never commit `terraform.tfvars` or state files. `.gitignore` excludes them.
- Store state in a CMEK-encrypted Cloud Storage backend with versioning and restricted access.
