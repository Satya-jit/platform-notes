# Flux ordering: dependsOn is only half the sentence

**Analogy:** a relay race where the baton pass is the whole point.
`dependsOn` says who runs after whom. But if a runner can pass the
baton the moment they *start* running, the order on paper means
nothing. `wait` and `healthChecks` define what "finished my leg"
actually means.

## What's here

`kustomizations.yaml` — three layers: `infrastructure` (controllers
and CRDs), `issuers` (needs cert-manager up), `apps` (needs both).
Names and paths are placeholders.

## The trap this exists for

By default a Kustomization reports `Ready: True` once its manifests
are applied. Applied is not running. So the classic failure: fresh
cluster, everything reconciles in the right order, and issuers still
fail because cert-manager's webhook pod was pulling its image while
Flux cheerfully marked infrastructure ready. It self-heals on retry,
which is why people live with it — and why bootstrap takes three
reconciles and a shrug instead of one clean pass.

Two fields close the gap:

- **`wait: true`** — Flux health-checks everything the Kustomization
  applied (kstatus semantics, same as `kubectl wait`) before calling
  it Ready. Right default for a layer.
- **`healthChecks:`** — name the specific objects that matter. Right
  when the layer is mostly config and one Deployment is the actual
  gate, as with the issuers layer here.

They don't combine. With `wait: true`, Flux ignores `healthChecks`.
Pick one per Kustomization, and if a reviewer asks why, the answer
should be in a comment — it is, above.

## Decisions that matter

**Say what you need, not just what's before you.** `apps` depends on
both layers explicitly, even though the chain through `issuers`
implies it. Chains get edited; explicit needs survive the edit. The
day the issuers layer is deleted, apps shouldn't quietly lose its
infrastructure ordering in the same PR.

**Timeout is part of the design.** `timeout` bounds the health check;
without it you're waiting on the reconcile interval to notice.
Too short and a slow image pull flaps the layer not-ready and blocks
everything downstream. Too long and a genuinely broken deploy holds
the whole chain hostage while looking "in progress". Five minutes
for infrastructure, three for a webhook that's already running —
tune to what the layer actually starts.

**Fix the topmost red one.** When the chain stalls, downstream
Kustomizations report dependency-not-ready, which reads like their
fault and isn't. `flux get kustomizations` shows the whole chain;
the first one that's failing on its own merits is the bug, the rest
is echo. Same reading skill as conditions on a CR: find the root
cause, not the loudest symptom.

**Ordering is not a substitute for idempotency.** dependsOn orders
reconciles; it doesn't make an app tolerant of its dependency
restarting later. Apps still need retries and readiness probes of
their own. GitOps ordering solves bootstrap, not runtime.

## When to use / when not to

Use dependsOn between layers with a real apply-time or readiness
dependency: CRDs before the objects that use them, controllers
before their config, issuers before certificates. Don't build a
dependency graph between every app that merely talks to another app
at runtime — that couples their deploys for no bootstrap benefit,
and one stuck service then blocks unrelated releases. Runtime
dependencies belong in probes and retries, not in Flux.

## Production trade-off

`wait: true` makes every reconcile of that layer slower and couples
its Ready status to the slowest thing it owns — one wedged
Deployment and the layer is not-ready, blocking dependents even for
changes that don't touch it. That's the honest price of a Ready
signal that means something. The alternative, applied-means-ready,
is faster and lies exactly when you need it most: first bootstrap
and disaster recovery, when everything is cold at once.

Checked: YAML parses as three `kustomize.toolkit.fluxcd.io/v1`
Kustomizations with the fields above. Not applied to a cluster —
paths and the GitRepository are placeholders, so there's nothing
real for Flux to reconcile yet. First real test is the homelab
bootstrap, watching whether the chain goes green in one pass.
