# cert-manager: DNS-01 with Cloud DNS, and alerting before it bites

**Analogy:** HTTP-01 is proving you live somewhere by answering the
door. DNS-01 is proving it by putting a note in the land registry.
The second works when nobody can reach your door (private services),
covers the whole building at once (wildcards), and doesn't care
whether the doorbell — your ingress — is even installed yet. The
price: whoever can write the note can claim the building, so the DNS
credential is the thing to guard.

## The setup

`cluster-issuers.yaml` has staging and prod Let's Encrypt issuers
solving DNS-01 against Cloud DNS. No JSON key anywhere: on GKE,
cert-manager uses ambient credentials (on by default for
`ClusterIssuer`; a namespaced `Issuer` needs
`--issuer-ambient-credentials` on the controller), so the
controller's Kubernetes service account acts as a GCP service
account through Workload Identity. That link has two halves and
both have to exist: `roles/iam.workloadIdentityUser` on the GCP
service account for the cert-manager KSA, and the
`iam.gke.io/gcp-service-account` annotation on the KSA itself. The
GCP account holds `roles/dns.admin` on the project holding the
zone. `certificate.yaml` issues `example.com` plus the wildcard
into a Secret, renewing 30 days before expiry.

Start every new domain on the staging issuer. Production Let's
Encrypt allows 5 certificates per exact set of names every 7 days,
refilling one every 34 hours, and that limit is global across
accounts. A broken setup that keeps reissuing can burn the budget
before you've fixed the actual problem. Staging exists so your
mistakes are free.

## The parts that bite

- **`roles/dns.admin` is broader than the job.** cert-manager only
  needs to create and delete `_acme-challenge` TXT records, but the
  role is read-write on every Cloud DNS resource in the project —
  records, zones, policies, the lot. `roles/dns.editor` is only a
  step narrower; it can still edit every record and create or
  delete zones. So the practical containment is a dedicated DNS
  project: the blast radius of a compromised cert-manager is then
  "the zones in that project", not every zone the org owns. A
  custom role is the tighter option — cert-manager's docs list
  `dns.resourceRecordSets.*`, `dns.changes.*` and
  `dns.managedZones.list` — weigh it against maintaining it.
- **Renewal failure is silent.** The old certificate keeps working
  until expiry day, and cert-manager retries quietly in the
  background. Nothing pages you. That's why `prometheus-rules.yaml`
  alerts on time-to-expiry (21 days warning, 7 days critical, both
  inside the 30-day `renewBefore`) rather than on errors — by the
  time expiry is close, renewal has already been failing for a
  while. The `absent()` rule covers the meta-failure: metrics gone
  looks exactly like everything being fine. One catch — it also
  fires when the cluster simply has no Certificates yet, so expect
  it on a fresh install until the first one lands. And a
  certificate that never issued reports an expiry of 0, which the
  expiry rules filter out; that case shows up in
  `certmanager_certificate_ready_status`, not here.
- **Propagation is part of the challenge.** cert-manager writes the
  TXT record, then checks it's visible before telling ACME to
  verify. Split-horizon DNS or a zone delegated somewhere unexpected
  shows up here as challenges stuck in `pending` — `kubectl describe
  challenge` and the order's status say which check is failing.
  Debugging DNS from inside the cluster (what the pod resolves) vs
  from the public internet (what Let's Encrypt resolves) are
  different questions; ask both.
- **The account key Secret matters a little.** `privateKeySecretRef`
  holds the ACME account key in the cluster resource namespace
  (`cert-manager` by default). Losing it just registers a new
  account, though you then can't revoke certificates issued under
  the old one. In a GitOps setup it's one of the few Secrets
  cert-manager creates for itself — know it's there before a
  namespace rebuild surprises you. Staging and prod are separate
  ACME accounts, which is why each issuer gets its own key Secret.

## When to use / when not to

DNS-01 when you need wildcards, when the service isn't publicly
reachable, or when you want certificates issued before ingress
exists. HTTP-01 when the name is public, per-host certs are fine,
and you'd rather not hand any in-cluster component DNS write access
at all — it's the smaller credential footprint. Plenty of platforms
run both: HTTP-01 by default, DNS-01 for the wildcard and the
internal names.

## Production trade-off

You trade a powerful credential (DNS write, held by an in-cluster
controller) for certificates that issue and renew without inbound
reachability. Contained in its own DNS project with Workload
Identity instead of a static key, and watched by expiry alerts that
fire weeks ahead, that's a good trade. Uncontained — dns.admin on
the main project, a JSON key in a Secret, no alerting — it's how a
cluster compromise becomes a domain takeover, discovered at expiry.

Checked on 2026-12-26: all three manifests parse as YAML, use
current APIs (`cert-manager.io/v1`, `monitoring.coreos.com/v1`),
and cross-reference cleanly (issuer name, secret names, thresholds
inside `renewBefore`). Ambient credentials, the custom-role
permissions, the expiry metric and its labels, the Let's Encrypt
endpoints and rate limit were checked against cert-manager's,
Let's Encrypt's and Google's docs. No cluster validation —
kubeconform/kubectl/promtool weren't available locally, and the
Workload Identity binding and zone delegation need a real project
to prove.
