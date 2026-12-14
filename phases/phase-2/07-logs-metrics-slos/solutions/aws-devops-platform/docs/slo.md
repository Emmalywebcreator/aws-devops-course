# Service level objectives: orders-api

Owner: <you>. Reviewed: <date>. Applies to: every environment; measured on dev in this course.

## What users need

People (and other services) call `/orders` to list and create orders. They need two things:
it answers **without an error**, and it answers **quickly**. `/health` and `/version` are for machines
and operators, so they're not part of the SLOs.

## SLIs (what we measure)

Both come from the app's JSON request logs (one line per request), with `scripts/sli.sh <env> [minutes]`.

| SLI | Good event | Valid events |
|---|---|---|
| Availability | a `/orders` request that did **not** answer 5xx | every `/orders` request |
| Latency | a `/orders` request answered within **300 ms** (`latency_ms <= 300`) | every `/orders` request |

`latency_ms` is measured inside the app (from the request arriving to the answer leaving), so it doesn't
include the network or the load balancer. The load balancer's `TargetResponseTime` metric is a second
opinion that does.

## SLOs (the targets)

| SLO | Target | Window |
|---|---|---|
| Availability | **99.5%** of `/orders` requests are good | rolling 30 days |
| Latency | **95%** of `/orders` requests are answered within 300 ms | rolling 30 days |

Why not 100%: nothing is 100% available, and chasing it makes every change slow and expensive. 99.5% says
"rare failures are acceptable; regular ones are not".

## Error budget

The error budget is what the SLO allows to go wrong: **0.5%** of requests may fail, **5%** may be slow.

Worked example, at one request a second (about 2.6 million requests in 30 days):

- availability: 0.5% × 2,592,000 ≈ **12,960** failed requests allowed in 30 days (≈ 432 a day);
- latency: 5% × 2,592,000 ≈ **129,600** slow requests allowed in 30 days.

How we use it:

- **Budget left:** release normally (blue/green, approval, automatic rollback: 2.6).
- **Budget burning fast** (e.g. a day's budget gone in an hour): stop and fix before the next release.
- **Budget spent:** only fixes that improve reliability are released until the window recovers.

## Where the numbers come from

- `scripts/sli.sh dev 60`: both SLIs, p95 latency, and "met"/"MISSED" for the last hour, from the logs.
- The load balancer's metrics (`RequestCount`, `HTTPCode_Target_5XX_Count`, `TargetResponseTime`) count
  every request on every path, so they're a cross-check, not the SLI.
