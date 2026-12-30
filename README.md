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
