# Design decisions

Why the platform is built this way, and what each choice costs.

## 1. The model server can only reach Google APIs

A hijacked model server holds prompts and weights, so where it can send them matters more than anything else. Its network policy opens one range for HTTPS: `199.36.153.4/30`, the restricted Google APIs. Private DNS makes `googleapis.com`, `gcr.io` and `pkg.dev` resolve to it.

An earlier version allowed HTTPS to any address and counted on Cloud NAT to limit it. Cloud NAT doesn't filter anything.

The cost: APIs that VPC Service Controls doesn't support can't be called from this network.

## 2. Nodes have their own service account

Without one, GKE uses the Compute Engine default service account. That account often has the Editor role, and any Pod that breaks out to the node gets it. In an organization that blocks automatic role grants, such as [the landing zone](https://github.com/kanjanivikram/gcp-landing-zone-terraform), it has no role at all and the cluster can't write logs.

The nodes' account has one role, `roles/container.defaultNodeServiceAccount`.

## 3. Prompt screening happens at the load balancer

Model Armor runs as an extension of the gateway, so the app and the model server don't change and nobody can forget to call it. It fails closed: no answer from Model Armor means no answer for the client.

The cost: about a quarter of a second per check, and streamed answers aren't covered.

## 4. Images are copied, scanned, then signed

Public images move and disappear. The pipeline copies one platform of one digest into a private registry, waits for the scan of exactly that digest, and signs it. The signature means "scanned, with no critical finding that has a fix".

Google shut down vulnerability scanning inside GKE, so the registry is where scanning happens now.

## 5. Rules are tested on a real cluster

Schema checks can't tell whether a network policy blocks anything. CI starts a small Kubernetes cluster, applies the same files and attacks them. Every "blocked" check has a control that shows the target answers, and the last checks weaken a rule on purpose to show that the test would notice.

The cost: a kind cluster isn't GKE. GPUs, Workload Identity, Cloud Storage FUSE and Binary Authorization still need a real deployment.

## 6. New layers are off by default

Someone who already uses this module can take the next version without paying for a gateway or a registry. Fixes to the core are on by default, because leaving a known hole open isn't a sensible default.
