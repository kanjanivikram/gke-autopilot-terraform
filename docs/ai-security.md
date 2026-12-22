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

Threat categories follow the OWASP Top 10 for LLM Applications and Google's Secure AI Framework (SAIF).

| Threat | Control | Where |
|---|---|---|
| Model theft from storage | Bucket with public access prevention, uniform access, CMEK (HSM), read-only access for one identity | `ai-workload`, `kms` |
| Model or image tampering (supply chain) | Binary Authorization requires a CI-signed attestation; image signed with an HSM key; object versioning on weights | `binary-authorization`, `ai-workload` |
| Credential theft | Workload Identity Federation for GKE; no service account keys exist | `ai-workload` |
| Data exfiltration from the Pod | Default-deny NetworkPolicies; egress limited to DNS, the metadata server and HTTPS; private nodes; VPC Service Controls (with the landing zone) | `networkpolicy.yaml` |
| Container breakout | Pod Security `restricted`, non-root UID, all capabilities dropped, no privilege escalation, RuntimeDefault seccomp | `namespace.yaml`, `deployment.yaml` |
| Sensitive data in logs | vLLM `--disable-log-requests`; Data Access audit logs record callers without storing prompt text | `deployment.yaml` |
| Unauthorized callers | ClusterIP Service only; ingress allowed only from namespaces labelled `ai-access=true` | `service.yaml`, `networkpolicy.yaml` |
| Model denial of service | GPU and memory requests per Pod; `--max-model-len` caps context size | `deployment.yaml` |
| Vulnerable dependencies | Container scanning, GKE vulnerability scanning, release channel upgrades in maintenance windows | `gke-autopilot` |
| Secrets in etcd | Application-layer Secrets encryption with CMEK; Secret Manager add-on | `gke-autopilot`, `kms` |

## Recommended additions for production

These aren't built into this module, but most regulated deployments need them:

1. **Prompt and response screening** with Model Armor or an equivalent gateway, to catch prompt injection, jailbreaks and sensitive data before they reach the model or the user.
2. **Sensitive Data Protection** (DLP) scans of any data used for fine-tuning or retrieval.
3. **An API gateway** in a namespace labelled `ai-access=true` that handles authentication, rate limits and per-user quotas.
4. **Model inventory and validation**: record each model's source, licence, evaluation results and approval before it's uploaded to the bucket.
5. **Output monitoring** for drift, toxicity and bias, with human review for high-impact decisions.

## Framework alignment

| Framework | Relevant areas |
|---|---|
| OWASP Top 10 for LLM Applications | Supply chain, sensitive information disclosure, unbounded consumption, excessive agency |
| Google Secure AI Framework (SAIF) | Strong security foundations, extended detection and response, automated defenses, platform-level controls |
| NIST AI RMF 1.0 | MANAGE (risk treatment), MEASURE (monitoring) |
| EU AI Act (high-risk systems) | Art. 12 record-keeping, Art. 15 accuracy, robustness and cybersecurity |

> These controls support, but don't on their own satisfy, any regulatory requirement. Validate them with your security and compliance teams.
