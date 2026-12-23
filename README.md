# platform-notes

Small, sharp platform experiments: FluxCD, Datadog, External Secrets,
cert-manager, Gateway API, GKE specifics. Each folder is code plus a short
README with an analogy and the production trade-off.

## Notes
- [x] `flux-multicluster/` — one repo, many clusters: base + overlays layout
- [x] `datadog-monitor-tuning/` — composite monitors + alert-noise reduction
- [ ] `external-secrets/` — ESO with GCP Secret Manager, rotation behaviour
- [ ] `cert-manager/` — DNS-01 with Cloud DNS, renewal failure alerting
- [ ] `gateway-api/` — HTTPRoute patterns vs Ingress annotations
