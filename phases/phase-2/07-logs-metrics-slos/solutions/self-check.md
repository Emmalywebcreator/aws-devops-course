# Self-check answers · 2.7 Observability I: structured logs, metrics, SLOs

> Not linked from the module.

**1. Logs vs metrics.** A log is one record per event, with details; a metric is a number counted or measured over time. Logs answer "what happened to *this* request?" (request `find-me-42`: which status, how slow?). Metrics answer "how is the service doing *overall*, over time?" (requests per minute, 5xx per minute, p95 response time) cheaply, even for months, and even when the app writes nothing.

**2. JSON lines.** Each field has a name, so tools don't guess where values are, and a wording change doesn't break searches. Logs Insights discovers JSON fields automatically, so `filter path = "/orders" and latency_ms > 300 | stats count(*)` works directly. With free text you'd need a fragile `parse` pattern for every format.

**3. `request_id`.** It ties one request's log line to the request a person saw: a user (or another service) sends `X-Request-Id`, or the app makes one up and returns it in the answer. With that value, `filter request_id = "…"` finds exactly that request.

**4. `/health` at DEBUG.** The load balancer calls `/health` every 30 seconds per task, all day, whether anyone uses the app or not. At `INFO` that's thousands of lines a day of noise, paid for at ingestion, and slower to search. `sli.sh` wouldn't change (it filters on `/orders`), but every other query would have to exclude it.

**5. Zero in the logs, 300 at the ALB.** For example: logging turned down (`LOG_LEVEL=ERROR`, the debugging lab), so successful requests aren't written; the logs aren't reaching CloudWatch (wrong log group or the `awslogs` settings in the task definition, the execution role's log permissions); the query is wrong (a different log group, a time window that misses the traffic, a filter on a field name that doesn't exist); or the traffic goes to other paths than `/orders`.

**6. The SLIs and SLOs.** Availability: share of `/orders` requests that didn't answer 5xx; SLO 99.5% over rolling 30 days. Latency: share of `/orders` requests answered within 300 ms, measured in the app; SLO 95% over rolling 30 days. `/orders` only, because that's what users rely on; `/health` and `/version` are for machines and operators, and counting them (thousands of fast, always-OK calls) would make the numbers look better than users' experience.

**7. The budget at 2 requests a second.** 2 × 86,400 = 172,800 requests a day; × 30 = 5,184,000 in 30 days. 0.5% of that = **25,920** failed requests in 30 days, **864** a day.

**8. Alarm vs SLO.** The alarm isn't wrong; it has a different job. It fires on 5 or more errors in one minute, which means "this release is a disaster: roll it back now", and that must not fire on a single unlucky error. The SLO measures the share of good requests over a long window and catches slow leaks: 2% errors and +400 ms is not a disaster in any one minute, but it spends the month's budget in hours. You need both: the alarm for fast, automatic protection during releases; the SLO for deciding whether the service is reliable enough.
