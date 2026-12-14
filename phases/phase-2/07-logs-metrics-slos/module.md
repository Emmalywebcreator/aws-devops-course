---
phase: "phase-2"
moduleId: "2.7"
title: "Observability I: structured logs, metrics, SLOs"
goal: "Make every request leave one searchable JSON log line, read the load balancer's metrics, and turn both into two service level objectives you can measure with one command."
timeEstimate: "7-8h"
costEstimate: "<$1"
costAssumptions: "us-east-1, on-demand, no free tier; prices from the AWS price list 2026-12-13 (as 2.1): dev env ≈ USD 0.050/h, up about 4-5 h ≈ USD 0.25; green task during ≈ 7 blue/green deployments ≈ USD 0.04; CloudWatch Logs ingestion USD 0.50/GB (≈ 3 MB ≈ USD 0.002), storage USD 0.03/GB-month, Logs Insights USD 0.005/GB scanned (< USD 0.001); metric API calls and the deploy alarm < USD 0.01; GitHub Free Actions minutes ≈ 40-60 min; if you skip teardown ≈ $1.21/day"
lastVerified: null
prerequisites: ["2.6"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "aws-cli": "2.34.49"
  "terraform": "1.17.2"
  "hashicorp/aws": "6.75.0"
  "python": "3.12.16"
  "hashicorp/setup-terraform": "v4"
  "aws-actions/configure-aws-credentials": "v6"
  "aws-actions/amazon-ecr-login": "v2"
  "actions/checkout": "v7"
  "runner": "ubuntu-24.04"
---

# Phase 2 · Module 2.7 — Observability I: structured logs, metrics, SLOs

## 1. Goal

Make every request leave one searchable JSON log line, read the load balancer's metrics, and turn both into two service level objectives you can measure with one command.

## 2. Prerequisites

- **Modules:** [2.6 Safe releases II](../06-blue-green-approval-rollback/module.md): blue/green with approval (`approve.sh`), the deploy alarm, the failure flags (`SLOW_MS`, `ERROR_RATE`) and `failure_flags`. Also used directly:
  - [2.2 Terraform for real](../02-terraform-for-real/module.md): the log group `/ecs/orders-dev` and the `awslogs` driver in the task definition.
  - [1.2 Containers](../../phase-1/02-containers/module.md): the `Dockerfile`, `docker logs`.
  - [1.1 The app](../../phase-1/01-app-local/module.md): `app/main.py`, `pytest`, running with `uvicorn`.
  - [0.0 Account safety](../../phase-0/00-account-safety/module.md): CloudWatch, where your billing alarm lives.
- **Tools installed:** AWS CLI 2.34.49 (2.6), Terraform 1.17.2, Docker, Python 3.12 with the repo's `requirements-dev.txt`.
- **Access:** your AWS account (admin user) and GitHub.
- Update the course clone for the lab files: `git -C ~/aws-devops-course pull`.

> **End every sitting with the teardown** (section 9): `./scripts/teardown.sh dev`. Lab 1 doesn't need dev up.

## 3. Time estimate

**7–8 hours**, over two sittings. Dev is up for about 4–5 hours (Labs 2–4 and the debugging lab).

| Lab | Time |
|---|---|
| 1 — One JSON line per request | 1–1.5 h |
| 2 — Search the logs in CloudWatch | 1.5 h |
| 3 — The load balancer's metrics | 1 h |
| 4 — Two SLOs, an error budget, and a drill | 1.5–2 h |
| Debugging lab | 1 h |
| Teardown | 0.5 h |
| Reading the concepts | 0.5 h |

## 4. Cost estimate

**Under USD 1** (about USD 0.30) if you end every sitting with the teardown. Unit prices are 2.1's and the CloudWatch pricing page's (`us-east-1`, checked 2026-12-13).

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| Dev environment (ALB + 1 task (Fargate 0.25 vCPU / 0.5 GB) + 3 public IPv4) | **yes, every hour it's up** | ≈ USD 0.050/h (2.2's breakdown; ALB capacity units negligible at lab traffic) | ≈ 4–5 h | ≈ USD 0.25 |
| Green task during blue/green deployments (2.6) | yes, while both run | ≈ USD 0.017/h (task + its public IPv4) | ≈ 7 deployments × ≈ 15–20 min (bring-up ×2, Lab 4's drill and clearing, Lab 4's merge, debugging lab's break and fix) ≈ 2–2.3 h | ≈ USD 0.04 |
| CloudWatch Logs: ingestion | per GB | USD 0.50/GB | one ≈ 220-byte line per request, ≈ 1 request/s for ≈ 4 h ≈ 14,000 lines ≈ 3 MB | ≈ USD 0.002 |
| CloudWatch Logs: storage | per GB-month | USD 0.03/GB-month, 14-day retention (2.4) | ≈ 3 MB for 14 days | ≈ USD 0 |
| CloudWatch Logs Insights | per GB scanned | USD 0.005/GB | ≈ 10 `sli.sh` runs × 4 queries + ≈ 10 in Lab 2 ≈ 50 queries × a few MB each ≈ 0.2 GB | ≈ USD 0.001 |
| CloudWatch metric API calls (`get-metric-statistics`) | per request | USD 0.01 per 1,000 requests | ≈ 50 | < USD 0.001 |
| The deploy alarm (2.6) | per alarm-month, prorated | USD 0.10/month | ≈ 5 h | < USD 0.01 |
| GitHub Actions minutes | only while running | GitHub Free: 2,000 minutes/month for private repos (1.3) | 2 PRs (Lab 1, Lab 4) × ≈ 8 min; 2 Deploy runs: Lab 1's merge with dev down ≈ 5 min, Lab 4's merge with dev up ≈ 20 min (approval + bake); plus local re-runs if any; 2.4's daily drift check ≈ 1 min/day | ≈ 40–60 min, USD 0 |

- **Pricing assumptions:** Region `us-east-1`; on-demand; standard log class; no free tier assumed for AWS; GitHub Free for Actions.
- **Total if you follow the teardown steps:** under USD 1.
- **If you skip teardown: about USD 1.21/day** (ALB 0.54 + task 0.30 + 3 public IPv4 0.36 + the alarm ≈ 0.003, as 2.6). Logs from idle traffic (health checks are logged at DEBUG, so not at all by default) add nothing measurable.
- **Ongoing after teardown:** as 2.5: the ECR images (2 more from this module's merges; ≈ USD 0.10/month in this course, USD 0.40/month at the lifecycle caps) and the daily drift check. The log group is deleted with dev.

## 5. Concepts

> Each concept is short and used straight away in a lab.

### Observability: answering questions you didn't plan for

- **Problem it solves:** so far you've known dev was working because `verify_deploy.sh` said `OK` and `/version` answered. When a user says "my order failed at 14:03", that's no help: which request? How slow? Was it only them? You need the system to tell you what happened inside it.
- **How it works:** **observability** is how well you can answer new questions about a running system from what it records. The two kinds of record in this module:
  - **logs**: one record per event (here, per request), with details: which path, what status, how long;
  - **metrics**: numbers counted or measured over time, cheap to keep and graph: requests per minute, 5xx per minute, response time.

  Logs tell you *what happened to this request*; metrics tell you *how the whole service is doing*. You'll use both.
- **Applied in:** every lab.

### Structured logs: one JSON line per request

- **Problem it solves:** a log line like `INFO: 10.0.1.5 - "GET /orders" 500` is readable, but to ask "how many `/orders` requests took over 300 ms?" a machine has to guess where each value is. Change the format slightly and every search breaks.
- **How it works:** the app writes **one JSON object per line**, with named fields (the contract every later module relies on):

  ```json
  {"ts": "2026-12-14T10:15:02.114+00:00", "level": "INFO", "msg": "request", "request_id": "3f2a…",
   "method": "GET", "path": "/orders", "status": 200, "latency_ms": 3.2}
  ```

  - a **middleware** (code FastAPI runs around *every* request) times it and writes the line, whatever happens inside;
  - `request_id` comes from the caller's `X-Request-Id` header (or is made up) and goes back in the answer, so a user's "my request failed" can be matched to exactly one line;
  - `level`: `ERROR` for 5xx, `DEBUG` for `/health` (the load balancer calls it every 30 s: noise), `INFO` for the rest. Levels are ordered, `DEBUG` < `INFO` < `WARNING` < `ERROR`, and `LOG_LEVEL` sets the lowest one printed: with `LOG_LEVEL=INFO`, `DEBUG` lines are dropped;
  - uvicorn's own plain-text access log is switched off (`--no-access-log`) so each request isn't logged twice.

  ECS's `awslogs` driver (2.2) sends every line to the log group `/ecs/orders-dev`. **CloudWatch Logs Insights** finds the JSON fields by itself, so you can query `filter status >= 500 and path = "/orders"` straight away.
- **Applied in:** Labs 1 and 2.
- **Source:** https://docs.aws.amazon.com/AmazonCloudWatch/latest/logs/CWL_AnalyzeLogData-discoverable-fields.html

### Metrics from the load balancer

- **Problem it solves:** logs only exist for requests that *reached* the app. If the app is down, there are no lines to count, and silence looks like "no problems".
- **How it works:** the ALB publishes metrics to CloudWatch for free, every minute, about every request it handled: `RequestCount`, `HTTPCode_Target_5XX_Count` (5xx answers from the app: 2.6's alarm uses it), `HTTPCode_ELB_5XX_Count` (5xx the load balancer made up itself, e.g. no healthy task) and `TargetResponseTime` (seconds, from the ALB's point of view). They count every path, not only `/orders`, and they keep counting when the app is silent.

  A **statistic** turns a period's data into one number: `Sum` for counts, or `Average`. A **percentile** is another statistic: `p95` = 0.2 s means 95 of every 100 requests took 0.2 s or less.
- **Applied in:** Lab 3 and the debugging lab.
- **Source:** https://docs.aws.amazon.com/elasticloadbalancing/latest/application/load-balancer-cloudwatch-metrics.html

### SLIs, SLOs and the error budget

- **Problem it solves:** "is the service OK?" has no answer until you say what OK means. Without a definition, every slow minute is either a crisis or ignored, depending on who's looking.
- **How it works:**
  - an **SLI** (service level *indicator*) is a measurement of what users care about, as a share of good events: "the share of `/orders` requests that didn't answer 5xx";
  - an **SLO** (service level *objective*) is the target for it over a window: "99.5% over 30 days";
  - the **error budget** is what the SLO allows to fail: 0.5%. At one request a second: 86,400 requests a day, and 0.5% of that is 432 that may fail. Budget left: release normally. Budget gone: slow down and fix reliability first.

  This module's two SLOs (written down in `docs/slo.md`): **availability** 99.5% of `/orders` requests not 5xx; **latency** 95% of `/orders` requests within 300 ms. `scripts/sli.sh dev 15` measures both for the last 15 minutes from the logs, with four Logs Insights queries.

  SLOs and the deploy alarm do different jobs: the alarm (5 errors in a minute) catches a **sudden failure** during a release; an SLO catches a **slow leak** that never trips an alarm. Lab 4 shows the difference.
- **Applied in:** Lab 4.
- **Source:** https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/CloudWatch-ServiceLevelObjectives.html (AWS's own SLO feature, which uses the same ideas; this module measures them with a script instead, at no cost)

## 6. Labs

> **Region:** `us-east-1` for every lab.
>
> **Where:** `~/aws-devops-platform`.
>
> **Every new terminal:** 2.2's lines:
>
> ```bash
> cd ~/aws-devops-platform
> export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
> aws login --profile p0-admin          # if your session has expired
> eval "$(aws configure export-credentials --profile p0-admin --format env)"
> ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
> IMAGE_TAG="$(aws ecr describe-images --repository-name aws-devops-platform \
>   --query 'sort_by(imageDetails,&imagePushedAt)[-1].imageTags[0]' --output text)"; echo "$IMAGE_TAG"
> ```
>
> **Reference solution:** `~/aws-devops-course/phases/phase-2/07-logs-metrics-slos/solutions/aws-devops-platform/` (`app/main.py`, `tests/test_logging.py`, `Dockerfile`, `scripts/traffic.sh`, `scripts/sli.sh`, `docs/slo.md`).

### Lab 1 — One JSON line per request

- **Region:** `us-east-1` (nothing in AWS yet).
- **Task:** add the logging middleware and its tests, switch off uvicorn's access log, and see the JSON lines from a local container.

```bash
git switch main && git pull && git switch -c feature/json-logs
```

Copy from the reference solution: `app/main.py` (read `JsonFormatter`, `_make_logger` and `log_each_request` with the concepts open), `tests/test_logging.py`, and the `Dockerfile` (one change: `--no-access-log` in `CMD`).

```bash
python -m pytest -q
docker build --build-arg APP_VERSION=local-json -t orders-api:json .
docker run -d --name json -p 8000:8000 orders-api:json
curl -fsS --retry 15 --retry-all-errors --retry-delay 1 -o /dev/null http://127.0.0.1:8000/health
curl -si -H 'X-Request-Id: lab1-demo' http://127.0.0.1:8000/orders | grep -i x-request-id
curl -s -X POST -H 'content-type: application/json' -d '{"item":"tea"}' http://127.0.0.1:8000/orders; echo
docker logs json 2>&1 | tail -3
docker rm -f json
git add app tests Dockerfile && git commit -m "One JSON log line per request, with a request ID" && git push -u origin feature/json-logs
```

Open the pull request, merge it when **CI** is green, and delete the branch (UI as of 2026-12-14). With dev down, its **Deploy** run publishes the image and deploys nothing.

- **Expected result:**
  - `pytest`: `19 passed` (14 from before, 5 new);
  - the `curl -si` line prints `x-request-id: lab1-demo`;
  - `docker logs` ends with two JSON lines, for example `{"ts": "…", "level": "INFO", "msg": "request", "request_id": "lab1-demo", "method": "GET", "path": "/orders", "status": 200, "latency_ms": 1.4}` and one for the `POST` with `"status": 201` and a 32-character `request_id`. No line for `/health` (DEBUG), and no plain-text `INFO: … "GET /orders"` lines (uvicorn's startup lines still appear, as plain text: they aren't requests).
- **Verification command:**

```bash
git switch main && git pull && git branch -d feature/json-logs && git fetch --prune
grep -c -- '--no-access-log' Dockerfile         # expect: 1
```

- **Teardown command:** `docker rm -f json; docker rmi orders-api:json` (local only).
- **Cost note:** USD 0.

### Lab 2 — Search the logs in CloudWatch

- **Region:** `us-east-1`.
- **Task:** bring dev up on the logging build, send it traffic, and answer three questions from the logs.

**1. Bring dev up** (2.6: an apply, then one approval). Copy `scripts/traffic.sh` and `scripts/sli.sh` from the reference solution first (`chmod +x`).

```bash
IMAGE_TAG="sha-$(git rev-parse HEAD | cut -c1-12)"; echo "$IMAGE_TAG"      # Lab 1's merge
terraform -chdir=infra/envs/dev init -backend-config="bucket=tfstate-${ACCOUNT_ID}-us-east-1"
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"
./scripts/approve.sh dev continue
./scripts/verify_deploy.sh dev "$IMAGE_TAG"
ALB="$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)"
```

**2. Traffic** (terminal 2, leave it running about 10 minutes): `./scripts/traffic.sh "http://$ALB" 600`

**3. Read the logs.** Live, as they arrive (Ctrl+C to stop):

```bash
aws logs tail /ecs/orders-dev --since 5m --follow --format short
```

**4. Ask questions with Logs Insights.** A query runs in the background: `start-query` returns an ID, `get-query-results` returns the answer when it's ready.

```bash
QID="$(aws logs start-query --log-group-name /ecs/orders-dev \
  --start-time "$(( $(date +%s) - 900 ))" --end-time "$(date +%s)" \
  --query-string 'filter msg = "request" | stats count(*) as requests, avg(latency_ms) as avg_ms by method, path, status' \
  --query queryId --output text)"
until [ "$(aws logs get-query-results --query-id "$QID" --query status --output text)" = Complete ]; do sleep 2; done
aws logs get-query-results --query-id "$QID" --output text | grep -v '^STATISTICS'
```

The `until` line waits for the query to finish (`Complete`); a few seconds is normal.

Now two more, the same way (replace the `--query-string`):
- the five slowest requests: `filter msg = "request" | sort latency_ms desc | limit 5 | fields ts, request_id, path, status, latency_ms`
- one request, end to end: send `curl -s -H 'X-Request-Id: find-me-42' "http://$ALB/orders"`, wait a minute, then `filter request_id = "find-me-42"`.

The same queries work in the console (UI as of 2026-12-14): **CloudWatch** → **Logs Insights** → log group `/ecs/orders-dev`.

- **Expected result:**
  - `aws logs tail` shows one JSON line per request, about one a second, `GET` and `POST`, all `200`/`201`, `latency_ms` in single digits; no `/health` lines;
  - the `stats` query prints one row per method/path/status, e.g. `GET /orders 200` with about four times the requests of `POST /orders 201` (traffic.sh's 4-to-1 mix);
  - the slowest requests are a few milliseconds;
  - `find-me-42` returns exactly one line.
- **Verification command:**

```bash
aws logs filter-log-events --log-group-name /ecs/orders-dev --start-time "$(( ($(date +%s) - 600) * 1000 ))" \
  --filter-pattern '{ $.request_id = "find-me-42" }' --output json \
  | python3 -c 'import json,sys; print(len(json.load(sys.stdin)["events"]))'                     # expect: 1
```

- **Teardown command:** continue to Lab 3, or `./scripts/teardown.sh dev`, then section 9's **Confirm nothing is left**.
- **Cost note:** dev ≈ USD 0.05/hour; logs and queries: fractions of a cent.

### Lab 3 — The load balancer's metrics

- **Region:** `us-east-1`.
- **Task:** read the ALB's request count, 5xx count and p95 response time for the last 15 minutes, and compare them with the logs.

Keep `traffic.sh` running (start it again if it finished). `M` is a small shell function, so you don't retype the long command; `"${@:2}"` passes along everything after the metric name.

```bash
LB="$(terraform -chdir=infra/envs/dev output -raw alb_arn_suffix)"
M() {  # metric name, then the statistic options
  aws cloudwatch get-metric-statistics --namespace AWS/ApplicationELB --metric-name "$1" \
    --dimensions Name=LoadBalancer,Value="$LB" --period 300 \
    --start-time "$(date -u -d '-15 min' +%FT%TZ)" --end-time "$(date -u +%FT%TZ)" "${@:2}" \
    --query 'sort_by(Datapoints,&Timestamp)[]' --output table
}
M RequestCount --statistics Sum
M HTTPCode_Target_5XX_Count --statistics Sum
M TargetResponseTime --extended-statistics p95
```

(`date -d` is GNU date: Linux and WSL. On macOS use `date -u -v-15M +%FT%TZ`.)

Then compare with the logs: `./scripts/sli.sh dev 15`.

- **Expected result:**
  - `RequestCount`: about 300 per 5-minute period (one a second), so about 900 over the three periods: slightly more than `sli.sh`'s 15-minute `/orders` count, because the ALB also counts your other requests (`/version`, `find-me-42`…) but **not** its own health checks;
  - `HTTPCode_Target_5XX_Count`: usually no data points at all (the ALB documentation: when there's no data for a metric, "the metric is not reported"): no 5xx, nothing to show;
  - `TargetResponseTime` p95: a few thousandths of a second (e.g. `0.004`), close to `sli.sh`'s p95 in milliseconds;
  - the most recent period may be missing or low: the ALB sends its metrics once a minute, and the current period isn't complete yet.
- **Verification command:**

```bash
M RequestCount --statistics Sum | grep -c Sum          # expect: at least 1 (data exists)
```

- **Teardown command:** continue to Lab 4, or `./scripts/teardown.sh dev`, then section 9's **Confirm nothing is left**.
- **Cost note:** a few `get-metric-statistics` calls: < USD 0.001.

### Lab 4 — Two SLOs, an error budget, and a drill

- **Region:** `us-east-1`.
- **Task:** write the SLOs down, measure them, then release a "slow leak" that the deploy alarm doesn't catch and watch both SLOs miss.

**1. Write them down.** Copy `docs/slo.md` from the reference solution, put your name and today's date in it, and read the worked error-budget example.

**2. Baseline** (with `traffic.sh` running for at least 10 minutes):

```bash
./scripts/sli.sh dev 10
```

**3. The drill.** A release where every `/orders` answer takes 400 ms more and 2% of them fail. **This is the point of the lab.** At one request a second, 2% is about one error a minute. That's well under the deploy alarm's 5.

```bash
LIVE="$(terraform -chdir=infra/envs/dev output -raw image_tag)"
terraform -chdir=infra/envs/dev apply -var "image_tag=$LIVE" -var 'failure_flags={SLOW_MS="400",ERROR_RATE="0.02"}'
./scripts/approve.sh dev continue          # when it's waiting (2.6); your quick test on :8080 will pass
./scripts/verify_deploy.sh dev "$LIVE"     # the release completes: no rollback
# keep traffic.sh running 10 more minutes, then:
./scripts/sli.sh dev 10
```

**4. Spend the budget, on paper.** In `docs/slo.md`, add a line under the example: "Drill, <date>: N requests, E failed, budget 0.5% × N = B", with `sli.sh`'s numbers. Then clear the flags (a normal release):

```bash
terraform -chdir=infra/envs/dev apply -var "image_tag=$LIVE"
./scripts/approve.sh dev continue
```

Commit `docs/slo.md` and the two scripts through a pull request.

- **Expected result:**
  - baseline: `availability 100.00% … met`, `latency <= 300 ms 100.00% … met`, p95 a few ms;
  - during the drill: the release is **not** rolled back (`verify: OK`); `sli.sh` shows p95 ≈ 400 ms, `latency <= 300 ms` near `0%` `MISSED`, and `availability` near `98%` `MISSED` (it's random: 96–100% over 10 minutes);
  - with each answer 400 ms slower, `traffic.sh` manages about 430 requests in 10 minutes; 2% of them failing is ≈ 9 failures against ≈ 2 allowed (0.5%): about four times the budget, a slow leak no alarm reported;
  - after clearing: `sli.sh dev 5` (10 minutes later) back to `met`.
- **Verification command:**

```bash
./scripts/tf_plan.sh dev >/dev/null 2>&1; echo "plan exit: $?"     # expect: plan exit: 0 (flags cleared)
grep -c 'Drill' docs/slo.md                                        # expect: 1
```

- **Teardown command:** continue to the debugging lab, or `./scripts/teardown.sh dev`, then section 9's **Confirm nothing is left**.
- **Cost note:** two more deployments (≈ USD 0.01 of green task).

## 7. Debugging lab

- **Region:** `us-east-1`.
- **Scenario:** a small configuration change meant to cut the CloudWatch bill was released. Since then, your SLO report says nobody is using the API.
- **How to create the broken state:** with dev up, `traffic.sh` running, and the "every new terminal" lines done, from your repo root:

```bash
bash ~/aws-devops-course/phases/phase-2/07-logs-metrics-slos/labs/debug-quiet-logs/break.sh
```

- **Symptom you will see:** 10 minutes later, `./scripts/sli.sh dev 10` prints `0` (or almost `0`) `/orders` requests, or `no requests logged: nothing to measure`. `traffic.sh` is still getting `200`s.
- **Your task:**
  1. Is there really no traffic? Prove it either way with a source that doesn't depend on the app's logs.
  2. Are the logs arriving at all? What do the newest lines in `/ecs/orders-dev` say?
  3. What changed in the running configuration, and where can you see it (task definition, Terraform)?
  4. Fix it, so that it stays fixed. Why is "less logging" not a cost saving here? (Section 4.)
  5. Write one sentence: what was wrong, and which output proved it.
- **Done when:**

```bash
./scripts/sli.sh dev 5 | head -1          # expect: a non-zero number of /orders requests (wait 5 minutes after the fix)
./scripts/tf_plan.sh dev >/dev/null 2>&1; echo "plan exit: $?"     # expect: plan exit: 0
```

- **Teardown:** section 9, even if you haven't solved it.

The diagnosis and model explanation are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. What's the difference between a log and a metric? Give one question each answers better.
2. Why one JSON object per line, rather than a readable sentence? Show the Logs Insights query that would be hard without it.
3. What does the `request_id` field let you do, and where does its value come from?
4. Why is `/health` logged at `DEBUG`? What would happen to cost and to `sli.sh` if it were `INFO`?
5. `sli.sh` says 0 requests, the ALB's `RequestCount` says 300. Name two different causes.
6. Define this module's two SLIs and SLOs precisely. Why are they about `/orders` only?
7. At 2 requests a second, how many failed `/orders` requests does the availability SLO allow in 30 days? In one day?
8. The drill in Lab 4 missed both SLOs and the deploy alarm never fired. Is the alarm wrong? What does each one protect against?

## 9. Teardown

**At the end of every sitting:**

```bash
cd ~/aws-devops-platform
export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
eval "$(aws configure export-credentials --profile p0-admin --format env)"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
# stop traffic.sh first (Ctrl+C in its terminal)
./scripts/teardown.sh dev; echo "exit: $?"            # expect: … nothing tagged env=dev left …, exit: 0
```

Don't merge to `main` while `teardown.sh` runs: wait for `exit: 0`.

**Confirm nothing is left:**

```bash
python3 scripts/check_tags.py dev; echo "exit: $?"                                                  # expect: … nothing tagged env=dev left …, exit: 0
./scripts/env_is_up.sh dev                                                                          # expect: up=false
aws logs describe-log-groups --log-group-name-prefix /ecs/orders-dev --query 'length(logGroups)' --output text   # expect: 0 (the logs go with dev)
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/dev/" | grep -c tflock                           # expect: 0
aws cloudwatch describe-alarms --alarm-name-prefix orders-dev --query 'length(MetricAlarms)' --output text   # expect: 0
docker ps -a --filter name=json -q | wc -l                                                          # expect: 0 (Lab 1's local container)
```

**Kept on purpose:** the JSON logging in the app, `traffic.sh`, `sli.sh`, `docs/slo.md` (no cost). The logs themselves are deleted with dev: nothing to pay for after teardown.

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-12-14. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** `us-east-1`.
- **Versions:** AWS CLI 2.34.49 · Terraform 1.17.2 · `hashicorp/aws` 6.75.0 · Python 3.12.16 (`python:3.12.16-slim`) · `hashicorp/setup-terraform@v4` · `aws-actions/configure-aws-credentials@v6` · `aws-actions/amazon-ecr-login@v2` · `actions/checkout@v7` · runner `ubuntu-24.04`.
- **Notes (author dry run, not a verification):** the app's 19 tests (5 new for logging) passed in `python:3.12.16-slim` with the pinned requirements. The image built from the reference `Dockerfile` printed exactly the documented JSON lines (`request_id` echoed from `X-Request-Id` or generated, no `/health` line, no uvicorn access lines). `sli.sh`'s result parsing and SLO arithmetic were checked against sample Logs Insights output (healthy, drill and no-data cases). No Terraform changes in this module. **Not run against real AWS or GitHub:** the Logs Insights queries, the metric calls, the drill's numbers, the debugging lab, the CloudWatch prices (taken from the pricing page, to re-confirm).
