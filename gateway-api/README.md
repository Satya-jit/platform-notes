# Gateway API: routing without the annotation soup

**Analogy:** Ingress is a shared office whiteboard. Anyone can write
routing rules on it, and the facilities team reads the notes in the
margins — "please also do TLS", "split 5% to the new team" — each
written in a dialect only one facilities crew understands. Gateway API
splits the board in two: facilities owns the building entry (the
`Gateway`: listeners, TLS, who may attach), each team owns its own
signage (the `HTTPRoute`: paths, backends, weights). Nobody edits the
other half by accident.

## What's here

- `gateway.yaml` — one `Gateway` in `gateway-system` with HTTPS and
  HTTP listeners for `*.example.com`. Only namespaces labelled
  `gateway-access: public` may attach routes.
- `httproute.yaml` — the app team's routes: `/api` split 95/5 between
  stable and canary, typed timeouts, a header filter, and a separate
  HTTP-to-HTTPS redirect route pinned to the HTTP listener.

Names, hostnames and the gateway class are placeholders. The shape is
the point.

## Decisions that matter

**`allowedRoutes` is an access control, not a convenience.** Leave it
unset and only the Gateway's own namespace may attach, which is safe
but rarely what you want; set it to `All` and any namespace in the cluster can attach a route to your public
listener and claim a hostname, including one belonging to another
team. First route to claim a hostname/path combination wins ties by
creation time, so this is a squatting problem, not just tidiness.
Selector on a label the platform team controls, as here, keeps
attachment a deliberate act.

**Cross-namespace references need consent from the other side.** A
route pointing at a Service in another namespace needs a
`ReferenceGrant` in that namespace saying it's allowed. Same for a
Gateway referencing a TLS Secret elsewhere. It's one more object to
remember, and the failure mode is silent-ish — the route shows
`ResolvedRefs: False` in status and traffic 500s — but it's the
difference between "referenced" and "permitted", which Ingress never
had. When a route doesn't work, `kubectl describe httproute` and read
the conditions first: `Accepted` and `ResolvedRefs` tell you which
half said no.

**Weights are relative, and that's a footgun in review.** 95/5 and
19/1 are identical, weights don't need to sum to 100, and a backend
with no weight defaults to 1 — so adding a canary at weight 5 next to
a stable with no weight is a 17/83 split, not 95/5. Write both
weights, always, even when one is boring.

**Timeouts and retries are typed now — check your controller honours
them.** `timeouts.request` is standard; retries live in the extended
channel depending on implementation. Gateway API's conformance
profiles mean the core fields behave the same across controllers, but
extended features are where implementations diverge, quietly, the same
way annotations used to. The annotation soup didn't die; it moved to
policy CRDs (`BackendTrafficPolicy` and friends, each controller's
own). Budget for that when picking an implementation.

**Pin `sectionName`.** A route without it attaches to every listener
it matches. That's how an app ends up serving plain HTTP because
someone added an HTTP listener for redirects and the existing routes
helpfully attached to it too.

## When to use / when not to

Use Gateway API for new clusters and anywhere multiple teams share an
entry point — the ownership split is the feature, more than any single
routing trick. Canary weights, header filters and redirects without
annotations are the daily payoff.

Don't migrate a working Ingress setup just for fashion. Ingress is
frozen, not broken; it stays supported, and a single-team cluster with
three Ingresses gains nothing but a migration. Migrate when you hit an
annotation your controller doesn't have, a second team needs the same
listener, or you're changing controllers anyway — Gateway API is what
makes that last one survivable.

**Production trade-off:** you trade one object everyone half-understands
for three objects with clear owners, plus status conditions you have to
actually monitor. An unaccepted route fails closed and quiet: no error
in the app namespace, just no traffic. Alert on `Accepted=False` for
routes you care about, the same way you'd alert on a certificate
expiring — the cert-manager note's lesson, one layer up.
