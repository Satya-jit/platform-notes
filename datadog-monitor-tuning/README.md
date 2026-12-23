# Datadog monitor tuning: composite monitors + the noise knobs

**Analogy:** a composite monitor is a two-key safe. One key is "error
rate is high", the other is "there is enough traffic for that rate to
mean anything" — the alarm only sounds when both turn. A single-key
alarm pages you at 03:00 because 2 of 3 requests failed.

**Code:** `monitors.tf` — two silent component monitors (no
`@handles` in their messages, so they evaluate without notifying) and
one composite (`<id-a> && <id-b>`) that owns the notification. The
error-rate component carries the anti-flap settings; the traffic
component carries `notify_no_data`, because "no requests at all" is
the incident an error-rate monitor is structurally blind to.

**The knobs that matter more than the threshold:**

| Knob | Noise it kills | Starting point |
|---|---|---|
| Recovery threshold (`critical_recovery`) | Flapping around the threshold, one incident paging five times | Recover at ~40% of the alert value |
| `require_full_window` | New pod/host judged on two data points | `true` for dense metrics; `false` for sparse ones, or evaluations get skipped |
| `new_group_delay` | HPA scale-out and deploys paging during warm-up | Real startup time of the workload, in seconds |
| `evaluation_delay` | Cloud metrics (AWS/GCP) arriving minutes late, judged on incomplete windows | 300–900s for cloud-provider metrics; small for APM/agent metrics |
| `notify_no_data` + `no_data_timeframe` | Silent death: green dashboard, dead service | On for traffic/heartbeat monitors, off for error monitors |
| `renotify_interval` + `escalation_message` | Alert acknowledged by nobody, forever | 60m, with a message that reads as escalation |

**When to use a composite:** when the paging condition is genuinely a
conjunction — rate *and* volume, latency *and* saturation, errors
*and* a deploy in progress. It is also the clean way to gate a noisy
signal behind a guard you already trust.

**When not to:** when you are using `&&` to hide a monitor you do not
understand. A composite whose components nobody can explain is two
mysteries instead of one, and debugging means checking three monitors'
states during an incident. If a single well-tuned monitor (window,
recovery threshold, group delay) fixes the noise, prefer it —
composites earn their complexity only when the guard is real.

**Production trade-off:** every noise knob trades detection latency
for trust. Full windows, group delays and evaluation delays all mean
"page later, but mean it"; taken too far, the monitor is a historian.
The calibration that works: page on symptoms users feel (error rate
with traffic, latency at volume), ticket on causes (saturation,
restarts), and review any monitor that paged without an action taken
— that review, not the threshold, is what keeps the pager credible.
