# AI security and threat model

This document covers the AI model-serving workload in `workloads/ai-inference` and the platform controls in this module. It's written for security, risk and compliance reviewers at regulated organizations.

## What's being protected

| Asset | Why it matters |
|---|---|
| Model weights | Intellectual property; a swapped or poisoned model gives wrong or harmful answers |
| Prompts and completions | Can contain customer PII, PHI or account data |
| Serving infrastructure | A foothold for lateral movement into the rest of the platform |
| Cloud credentials | Lead straight to data in Cloud Storage, BigQuery and Vertex AI |

## Threats and controls

`scripts/cluster-tests.sh` tries several of these on a real Kubernetes cluster in every pull request.

Threat categories follow the OWASP Top 10 for LLM Applications and Google's Secure AI Framework (SAIF).

| Threat | Control | Where |
|---|---|---|
| Model theft from storage | Bucket with public access prevention, uniform access, CMEK (HSM), read-only access for one identity | `ai-workload`, `kms` |
| Model or image tampering (supply chain) | Binary Authorization requires a CI-signed attestation. The optional pipeline copies, scans and signs images with an HSM key. Object versioning on weights, and an optional alert when they change | `binary-authorization`, `image-pipeline`, `ai-workload`, `security-alerts` |
| Prompt injection and jailbreaks | Optional gateway sends every prompt and answer through Model Armor, and refuses the request if Model Armor can't answer | `prompt-screening`, `workloads/ai-gateway` |
| Credential theft | Workload Identity Federation for GKE; no service account keys exist | `ai-workload` |
| Data exfiltration from the Pod | Default-deny NetworkPolicies. Egress is limited to DNS, the metadata server and the restricted Google APIs range, which private DNS points to. VPC Service Controls (with the landing zone) stops copies to other Google Cloud projects | `networkpolicy.yaml`, `network` |
| Container breakout | Pod Security `restricted`, non-root UID, read-only root filesystem, all capabilities dropped, no privilege escalation, RuntimeDefault seccomp, no Kubernetes API token | `namespace.yaml`, `deployment.yaml` |
| Stolen node identity | Nodes have their own service account that can write logs and metrics. Alert when cluster settings or ComputeClasses change | `gke-autopilot`, `security-alerts` |
| Sensitive data in logs | vLLM `--no-enable-log-requests`, Model Armor doesn't log prompts by default; Data Access audit logs record callers without storing prompt text | `deployment.yaml` |
| Unauthorized callers | ClusterIP Service only, and a quota that refuses public load balancers; ingress allowed only from namespaces labelled `ai-access=true` | `service.yaml`, `networkpolicy.yaml`, `quota.yaml` |
| Model denial of service and runaway cost | GPU quota for the namespace, resource limits per Pod, `--max-model-len` caps context size | `quota.yaml`, `deployment.yaml` |
| Vulnerable dependencies | Artifact Registry scans every image, and critical findings with a fix stop the signature (optional pipeline). Release channel upgrades in maintenance windows | `image-pipeline`, `gke-autopilot` |
| Secrets in etcd | Application-layer Secrets encryption with CMEK; Secret Manager add-on | `gke-autopilot`, `kms` |

## Recommended additions for production

These aren't built into this module, but most regulated deployments need them:

1. **User sign-in and rate limits** in front of the model. The gateway screens content, but it doesn't know who is calling. Identity-Aware Proxy or your own API gateway can do that.
2. **Sensitive Data Protection** (DLP) scans of any data used for fine-tuning or retrieval.
3. **Model inventory and validation**: record each model's source, licence, evaluation results and approval before it's uploaded to the bucket.
4. **Output monitoring** for drift, toxicity and bias, with human review for high-impact decisions.

## Framework alignment

| Framework | Relevant areas |
|---|---|
| OWASP Top 10 for LLM Applications | Supply chain, sensitive information disclosure, unbounded consumption, excessive agency |
| Google Secure AI Framework (SAIF) | Strong security foundations, extended detection and response, automated defenses, platform-level controls |
| NIST AI RMF 1.0 | MANAGE (risk treatment), MEASURE (monitoring) |
| EU AI Act (high-risk systems) | Art. 12 record-keeping, Art. 15 accuracy, robustness and cybersecurity |

> These controls support, but don't on their own satisfy, any regulatory requirement. Validate them with your security and compliance teams.
