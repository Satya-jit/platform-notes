# External Secrets with GCP Secret Manager: references in git, values nowhere near it

**Analogy:** a hotel safe-deposit box. Git holds the claim ticket — "the
database password, box `app-database-password`" — and External Secrets
Operator is the clerk who fetches it from the vault (GCP Secret Manager)
and leaves it in the room (a plain Kubernetes Secret) before the guest
arrives. The app never talks to the vault, and the ticket is useless to
anyone who steals the git repo.

## What's here

- `secret-store.yaml` — a namespaced `SecretStore` pointing at GCP
  Secret Manager, authenticating with GKE Workload Identity. No JSON
  key, no static credential to rotate or leak.
- `external-secret.yaml` — one `ExternalSecret` mapping two Secret
  Manager entries into one Kubernetes Secret, refreshed hourly.

Names, project and cluster are placeholders. The shape is the point.

## Decisions that matter

**Namespaced store by default.** A `ClusterSecretStore` any namespace
can reference is a skeleton key: one compromised namespace can ask for
every secret the store's identity can read. A namespaced `SecretStore`
plus a per-team ServiceAccount, with `secretAccessor` granted on
specific secrets rather than the project, keeps the blast radius at one
team. If a cluster store is genuinely needed, restrict which namespaces
may reference it and write down why.

**Rotation is a chain, and ESO is only one link.** Rotate in Secret
Manager → ESO notices within `refreshInterval` (it's polling, not push)
→ the Kubernetes Secret updates → pods keep using the old value until
they restart, because env vars and mounted files don't reload
themselves. So a rotation story needs the last link too: a reloader
that rolls pods on Secret change, or an app that re-reads its config.
Without it, "we rotate hourly" quietly means "the Secret object rotates
hourly". Pinning a version in `remoteRef` breaks the first link on
purpose — occasionally right, always worth a comment.

**ESO keeps secrets out of git, not out of etcd.** The output is an
ordinary Secret, base64 and all. Anyone with `get secret` in the
namespace, or an etcd snapshot, can read it. That's not a flaw, it's
the design — but it means namespace RBAC and encryption at rest are
part of this pattern, not optional extras. If a workload must never
have its secret materialised in the cluster at all, that's a different
tool (CSI driver with in-memory mounts, or fetching from the app
itself), with its own costs.

**Failure mode is stale, not empty.** If Secret Manager or IAM breaks,
ESO keeps the last synced Secret and reports the failure on the
ExternalSecret's status. Apps keep running on the old value, which is
usually what you want at 03:00 — but it also means a broken sync can
hide until the old credential expires. Alert on the ExternalSecret
`Ready` condition going false, not just on app errors.

## When to use / when not to

Use it when secrets live in a cloud secret manager and apps consume
plain Kubernetes Secrets — which is most platform setups, and exactly
the GitOps case: the manifest in git is reviewable and contains nothing
sensitive.

Skip it for a homelab with two secrets and no cloud account; sealed
secrets or plain SOPS is less machinery. And don't adopt it as a
substitute for IAM hygiene — ESO with a project-wide `secretAccessor`
is just a convenient way to copy every secret into the cluster.

**Production trade-off:** one more controller in the critical path of
every deploy that needs a secret, and a polling delay on rotation, in
exchange for no secret values in git, one audit trail in Secret
Manager, and apps that need zero cloud SDK code. At fleet scale that
trade is easy; the work is in the per-team IAM scoping, not the YAML.

Checked: both manifests parse as YAML and use the `external-secrets.io/v1`
API. Not applied to a cluster — the Workload Identity binding and IAM
grants are the parts that need a real project to prove.
