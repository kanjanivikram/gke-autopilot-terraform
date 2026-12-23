# Contributing

Open an issue first for anything larger than a fix, so we can agree on the approach.

## Before you open a pull request

You need Terraform 1.9 or later, `tflint`, `checkov`, `kubectl` and `kind`. None of the checks need a Google Cloud account.

```bash
terraform fmt -recursive
checkov -d . --framework terraform kubernetes github_actions --skip-path workloads/overlays --quiet --compact

# For each module you changed, and for terraform/ itself
terraform -chdir=terraform/modules/network init -backend=false
terraform -chdir=terraform/modules/network test

# If you changed anything in workloads/
kind create cluster --config scripts/kind.yaml
scripts/cluster-tests.sh
kind delete cluster
```

`pre-commit install` runs the format check and the scan on every commit.

## Rules

- A new security control needs a test that fails when the control is weakened. For Terraform, add a line to `scripts/sabotage-tests.sh`. For manifests, add a check with a control to `scripts/cluster-tests.sh`.
- An exception to the scan needs a reason that a reviewer can check.
- New layers are off by default.
- If you add a variable, update the inputs table in the README.
- Say in the pull request whether you deployed the change to a sandbox project.
