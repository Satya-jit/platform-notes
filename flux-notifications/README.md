# Flux notifications: failures should come to you

**Analogy:** a building alarm that only lights a panel in the
basement. Flux already knows when a reconcile fails — it's in the
status conditions and Events. But nobody watches `kubectl get
kustomizations` at 2am, so the failure sits there until someone
notices the deploy that never happened. notification-controller is
wiring that panel to a bell where people actually are.

## What's here

`alerts.yaml` — one Provider, one Alert:

- **Provider** `slack-platform`: where messages go. The webhook URL
  is a credential, so it's referenced from a Secret, not written
  here. That Secret would arrive via External Secrets, same as the
  rest of this repo.
- **Alert** `reconcile-failures`: which events are worth sending.
  `eventSeverity: error`, covering GitRepositories and
  Kustomizations in `flux-system`, plus HelmReleases in the `apps`
  namespace.

## Decisions that matter

**Error only, on purpose.** `eventSeverity: info` forwards
successful reconciles too. On a 10-minute interval that's a channel
that trains everyone to mute it within a week — and a muted alert
channel is worse than none, because it looks like coverage in every
review. If deploy notifications are wanted, that's a second Alert
to a second channel with a different social contract: "FYI" and
"wake up" don't share a channel.

**Cover the source, not just the appliers.** A GitRepository that
can't fetch — rotated credentials, renamed repo, expired token —
fails quietly from the Kustomizations' point of view: they just
keep reconciling the last good revision. Including GitRepository in
the sources turns "nothing deployed and no error anywhere" into an
actual message.

**Namespace is part of the filter.** An Alert's `eventSources` with
`name: '*'` matches only its own namespace unless `namespace:` says
otherwise. HelmReleases living in `apps` would be silently uncovered
by an Alert that reads like it covers everything. This is the
classic Flux alerting gap: the manifest looks complete, the
coverage isn't.

**Filter the echo, keep the cause.** The `exclusionList` drops
"dependency is not ready" — during bootstrap that's expected and
self-heals once the lower layers go green (see `../flux-ordering/`).
The trade is explicit: a dependency that stays not-ready also stops
alerting from the dependent's side. But the layer that's actually
broken still alerts on its own error, so the root cause pages and
only the echo doesn't. Every exclusion regex deserves that sentence
written next to it; an unexplained one is a future silent outage.

**Stamp the cluster on every message.** `eventMetadata` adds
`cluster: homelab`. The moment two clusters post to one channel,
"which cluster?" is the first reply in every thread. Answer it in
the message.

## When to use / when not to

Use notification-controller alerts for reconcile failures — the
thing GitOps is supposed to make boring, failing. Don't use them as
your only monitoring: they say nothing about the workloads Flux
successfully applied. An app crashlooping under a green Kustomization
is a metrics/alerting problem (see `../datadog-monitor-tuning/`),
not a Flux problem. And don't alert on info severity to a channel
anyone is expected to act on.

## Production trade-off

Alerts are only as good as the last time someone tested them. A
rotated Slack webhook, a renamed channel, a Secret that stopped
syncing — all fail silently, because the thing that would tell you
is the thing that's broken. The honest setup includes a periodic
test: break something harmless in a scratch namespace, or use
`flux` to trigger a reconcile failure, and confirm the message
lands. Untested alerting is a hope with YAML around it.

Checked: YAML parses as one Provider and one Alert, both
`notification.toolkit.fluxcd.io/v1beta3`, severity `error`, sources
as described. Not applied to a cluster and no message has been sent
— the Secret and channel are placeholders, so first real test is
wiring it to an actual webhook and breaking a scratch Kustomization
on purpose.
