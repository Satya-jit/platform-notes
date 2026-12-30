# platform-notes

Small, sharp platform experiments: FluxCD, Datadog, External Secrets,
cert-manager, Gateway API, GKE specifics. Each folder is code plus a short
README with an analogy and the production trade-off.

## Notes
- [x] `flux-multicluster/` — one repo, many clusters: base + overlays layout
- [x] `datadog-monitor-tuning/` — composite monitors + alert-noise reduction
- [x] `external-secrets/` — ESO with GCP Secret Manager, rotation behaviour
- [x] `cert-manager/` — DNS-01 with Cloud DNS, renewal failure alerting
- [x] `gateway-api/` — HTTPRoute patterns vs Ingress annotations
- [x] `flux-ordering/` — dependsOn ordering, and why Ready needs
      wait/healthChecks before it means anything
- [x] `flux-notifications/` — Provider + Alert so reconcile
      failures reach a human, error severity only

## Status: paused here (30 Dec 2026)

This is the last note in this series for now. Seven experiments in,
the thread running through all of them is the same: the tool already
knows what happened, and the work is making that visible before a
human has to go looking. Flux ordering and notifications are two
sides of that coin — one defines what "ready" means, the other makes
sure a failure reaches someone. Datadog tuning was the same lesson
from the alerting side: a monitor nobody trusts is worse than none.

What I would pick up first if this resumes:

- Image automation: Flux ImageUpdateAutomation end to end, and where
  it fights with a human-reviewed promotion flow.
- Progressive delivery with Flagger, especially the analysis
  templates and what a bad metric query does to a rollout.
- Policy with Kyverno or OPA Gatekeeper, starting from the rules I
  would actually want enforced on a shared cluster.

Nothing here is production config. It is a lab notebook, and it
stays useful exactly as long as each folder says what broke, not
just what worked.
