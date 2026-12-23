# Scanned and signed images, without keys

`image.yml` brings one image into your private registry. It copies the image, waits for the vulnerability scan, and signs the digest if there's no critical finding with a fix. Binary Authorization then lets the cluster run it. GitHub signs in with Workload Identity Federation, so it holds no Google Cloud key.

This workflow hasn't been run against real Google Cloud yet. Try it with a sandbox project first.

## Set it up

**1. Turn on the layer.** Get your repository's numeric IDs and add them to `terraform.tfvars`, then apply:

```bash
gh api repos/OWNER/REPO --jq '.id, .owner.id'
```

```hcl
image_pipeline = {
  repository_id = "123456789"
  owner_id      = "987654321"
}
```

**2. Add these repository variables** in GitHub under Settings > Secrets and variables > Actions > Variables:

| Variable | Terraform output |
|---|---|
| `REGISTRY` | `image_pipeline`, `registry` |
| `PIPELINE_PROVIDER` | `image_pipeline`, `workload_identity_provider` |
| `PIPELINE_SERVICE_ACCOUNT` | `image_pipeline`, `service_account` |
| `ATTESTOR` | `binauthz_attestor` |
| `SIGNING_KEY` | `image_signing_key` |
| `PROJECT_ID` | Your project ID |

**3. Create the `images` environment** under Settings > Environments and limit it to the `main` branch. Google Cloud refuses the workflow from anywhere else.

**4. Copy `image.yml`** to `.github/workflows/` and run it from the Actions tab with:

- source: `vllm/vllm-openai@sha256:626d4b152473e627bf5e90e91e4e37a654e9e3701c27926e89acec55a6cc3c56`
- name: `vllm-openai`

The job summary shows the signed image. `workloads/overlays/production` already uses that digest: replace `IMAGE_REGISTRY` in its `kustomization.yaml` and apply it.

If the scan finds critical vulnerabilities with a fix, the job lists them and stops before signing. Pick a newer image.
