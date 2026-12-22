# FluxCD multi-cluster layout

**Analogy:** one cookbook (base), with a sticky note per kitchen (cluster
overlay) for local differences — region, replica counts, feature flags.

```
clusters/
  prod-eu/        # Flux entrypoint per cluster
  prod-us/
  homelab/
apps/
  base/           # shared Kustomize base for every app
  prod-eu/        # overlay: patches only
  prod-us/
infrastructure/
  base/           # cert-manager, external-secrets, ingress
  overlays/
```

**Rules that keep this sane at fleet scale:**
1. Overlays patch, never fork. If two clusters need different manifests,
   parameterise the base instead.
2. Promote by Git: homelab -> staging -> prod overlays merge in order,
   so a bad change is caught by the smallest blast radius first.
3. Pin chart/image versions in base; bump via PR so every cluster's
   upgrade is a reviewable diff, not a surprise.
