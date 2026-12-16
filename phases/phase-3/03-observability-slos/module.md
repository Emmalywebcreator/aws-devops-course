---
phase: "phase-3"
moduleId: "3.3"
title: "Advanced observability: burn-rate alerting, error budgets and tracing"
goal: "Page a human only when the orders API is burning its error budget fast enough to matter, block releases when the budget is spent, and follow one failing request end to end with a distributed trace."
timeEstimate: "7-9h"
costEstimate: "<$1"
costAssumptions: "us-east-1, on-demand, no free tier assumed; dev ≈ USD 0.055/h + monitoring USD 3.50/month (Phase 2 contract §6, author's figures 2026-11-17, not yet checked); sidecar +≈ USD 0.012/h; 4 metric-math alarms + 2 composites ≈ USD 2.20/month; X-Ray within its free 100,000 traces; if you skip teardown ≈ $1.80/day"
lastVerified: null
prerequisites: ["0.6", "2.9", "3.1", "3.2"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "terraform": "1.17.2"
  "hashicorp/aws": "6.75.0"
  "aws-cli": "2.34.49"
  "python": "3.12.16"
  "opentelemetry-sdk": "1.46.1"
  "opentelemetry-exporter-otlp": "1.46.1"
  "opentelemetry-instrumentation-fastapi": "0.67b1"
  "opentelemetry-sdk-extension-aws": "2.1.0"
  "opentelemetry-propagator-aws-xray": "1.0.2"
  "aws-otel-collector": "v0.51.0"
  "runner": "ubuntu-24.04"
  "actions/checkout": "v7"
  "aws-actions/configure-aws-credentials": "v6"
---

# Phase 3 · Module 3.3 — Advanced observability: burn-rate alerting, error budgets and tracing

## 1. Goal

Page a human only when the orders API is burning its error budget fast enough to matter, block releases when the budget is spent, and follow one failing request end to end with a distributed trace.

## 2. Prerequisites

- **Gates:** [Phase 0 exit gate](../../../assessments/gate-rules.md#part-2-the-phase-0-exit-gate-module-06) passed **and the [Phase 2 gate](../../../assessments/phase-2-gate.md) passed** (repo matches [the Phase 2 exit contract](../../phase-2/CONTRACT.md)). Phase 2 already taught you, and this module does **not** repeat:
  - structured logs, the SLIs, SLOs and error budget in `docs/slo.md` ([2.7](../../phase-2/07-logs-metrics-slos/module.md));
  - threshold alarms, the dashboard, the runbook and the incident drill ([2.8](../../phase-2/08-alarms-dashboards-incidents/module.md));
  - failure flags, blue/green with approval, and alarm rollback ([2.6](../../phase-2/06-blue-green-approval-rollback/module.md));
  - drift found by a plan ([2.4](../../phase-2/04-terraform-in-ci/module.md)).
- **Modules:**
  - [3.1 Multi-environment Terraform](../01-multi-env-terraform/module.md): the three env directories with identical code, `terraform.tfvars`, `gha-plan`'s access, promotion files;
  - [3.2 DevSecOps](../02-devsecops/module.md): `enable_api_key_secret` stays `false` here; `security.yml` checks this module's changes.
- **Tools:** Terraform 1.17.2, AWS CLI 2.34.49, Python 3.12 venv, Docker.
- **Access:** admin profile `p0-admin`; repo secrets `AWS_PLAN_ROLE_ARN` and `ALERT_EMAIL`; the email inbox your alarms go to.

## 3. Time estimate

**7–9 hours** (before you start: 45 min · Lab 1: 1 h · Lab 2: 1.5–2 h incl. alarm waits · Lab 3: 1 h · Lab 4: 1–1.5 h · Incident lab: 1–1.5 h · teardown 15 min).

## 4. Cost estimate

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| `dev` env (ALB + task + 3 public IPv4) | **yes** | ≈ USD 0.055/hour (Phase 2 contract §6) | ≤ 8 h | ≤ USD 0.44 |
| Dev's monitoring (dashboard + 5 alarm metrics, Phase 2) | **yes**, prorated | USD 3.50/month | ≤ 8 h | ≈ USD 0.04 |
| Green task during blue/green deployments | yes, while both run | ≈ USD 0.005 per deployment (Phase 2 contract §6) | ≈ 6 (bring-up, drill on/off, tracing on, incident, its rollback) | ≈ USD 0.03 |
| Task size raised to 0.5 vCPU / 1 GB for the tracing sidecar (Lab 4) | **yes** | Fargate ≈ USD 0.04048/vCPU-h + 0.004445/GB-h → +≈ USD 0.012/h | ≤ 4 h | ≤ USD 0.05 |
| Metric-math alarms (4) | yes, prorated | USD 0.10 per metric per alarm-month; 3 metrics each → USD 1.20/month | ≤ 1 day | ≤ USD 0.04 |
| Composite alarms (2) | yes, prorated | USD 0.50 per composite alarm-month → USD 1.00/month | ≤ 1 day | ≤ USD 0.04 |
| CloudWatch Logs ingestion (app logs; DEBUG during the incident; ADOT collector logs) | per GB | USD 0.50/GB ingested (first 5 GB/month free not counted) | < 50 MB | < USD 0.03 |
| Secrets Manager | — | **none created**: `enable_api_key_secret` stays `false` (3.2) | 0 | USD 0 |
| X-Ray traces | per trace | first 100,000 traces recorded/month free; then USD 5.00/million | < 10,000 | USD 0 |
| `GetMetricData` (Lab 1, `error_budget.py`) | per metric requested | USD 0.01 per 1,000 metrics | < 500 | < USD 0.01 |
| GitHub Actions minutes | only while running | GitHub Free | 2–3 PRs + their Deploy runs (dev down: publish only) | USD 0 |

- **Pricing assumptions:** Region `us-east-1`; on-demand; no free tier except the X-Ray allowance stated. Author's figures as of 2026-11-17, **not yet checked** against https://aws.amazon.com/cloudwatch/pricing/, https://aws.amazon.com/xray/pricing/, https://aws.amazon.com/fargate/pricing/.
- **Total if you follow teardown:** under **USD 1** (≈ USD 0.70).
- **If you skip teardown: ≈ USD 1.80/day** (env with sidecar (0.055 + 0.012) × 24 = 1.61 + Phase 2 monitoring 0.12 + burn-rate alarms ≈ 0.07).

## 5. Concepts

### The problem with threshold alarms

2.8's `orders-dev-5xx` emails you when there are 5 or more 5xx answers a minute, in 2 of 3 minutes. That's right for "users are hurting now". But it ignores *how much* traffic there is (5 errors in 50 requests and in 50,000 look the same), it fires for a short spike that spends almost no budget, and it stays silent for a slow leak of 1% errors all week, which can spend your whole monthly budget. What you actually care about is: **"at this rate, will we break the SLO?"**

### Burn rate (building on 2.7's SLO)

2.7 defined the availability SLO (99.5% of `/orders` requests not 5xx, over 30 days) and its error budget (0.5% may fail). This module keeps the target and adds one idea:

- **Burn rate** = current error ratio ÷ budget ratio. Error ratio 0.5% → burn 1 (budget lasts exactly 30 days). Error ratio 7.2% → burn 14.4 → **2% of the month's budget gone in 1 hour**.
- Worked example: 1,000 requests/hour, 72 failing → ratio 0.072 → burn 0.072 / 0.005 = **14.4**.

**One deliberate change of source.** 2.7 measures the SLI from the app's JSON logs, for `/orders` only (`sli.sh`), and calls the load balancer's metrics "a second opinion". An alarm can't run a Logs Insights query; it needs a metric. So the alarms and the release gate here use the **load balancer's** request and 5xx counts. They count every path, not only `/orders`, and they include 5xx answered by the load balancer itself. It's a close stand-in, not the same SLI: Lab 2 adds a sentence saying so to `docs/slo.md`.

### Multi-window, multi-burn-rate alerts

Page only when a high burn rate is **sustained** (long window) **and still happening** (short window), so you neither miss real problems nor get paged for ones that already stopped:

| Severity | Long window | Short window | Burn rate | Budget spent if it continues for the long window |
|---|---|---|---|---|
| **Page** (fast burn) | 1 h | 5 min | > 14.4 | 2% |
| **Ticket** (slow burn) | 6 h | 30 min | > 6 | 5% |

Each row = two CloudWatch metric-math alarms combined by a **composite alarm** (`ALARM(long) AND ALARM(short)`).
Source: Google SRE Workbook, "Alerting on SLOs" — https://sre.google/workbook/alerting-on-slos/ · CloudWatch metric math: https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/using-metric-math.html · composite alarms: https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/Create_Composite_Alarm.html

### Error budget as a release policy

If the budget for the window is spent, **feature releases stop** until reliability work earns it back. Encoded as a pipeline step, that's a rule people can't forget at 5 p.m. on a Friday.

### Distributed tracing

Logs tell you *what* one component saw; metrics tell you *how much*. A **trace** follows **one request** through every component, as a tree of timed **spans**. **OpenTelemetry** (OTel) is the vendor-neutral standard for producing them; the **AWS Distro for OpenTelemetry (ADOT) collector** runs next to the app as a **sidecar** container and forwards spans to **AWS X-Ray**.
Sources: https://opentelemetry.io/docs/concepts/signals/traces/ · https://aws-otel.github.io/docs/setup/ecs

### Drills under blue/green

Since 2.6, every change to the task definition is a blue/green deployment: it pauses for your approval, then **bakes** for 5 minutes while `orders-dev-deploy-5xx` watches the app's 5xx and rolls back. That's what you want for real releases, and it would also undo this module's drills. So every drill here follows one rule: **approve it, and send no traffic until the bake is over** (`verify_deploy.sh` says `OK`). No traffic means no 5xx, so the deploy alarm has nothing to roll back on. Then start the traffic. The gap this exploits is real: a release that fails only under traffic the bake didn't see gets through. That's why you still need the alarms that watch *all the time*.

---

## 6. Labs

> **Region:** `us-east-1` for every lab.
>
> **Every new terminal** (Phase 2's lines):
>
> ```bash
> cd ~/aws-devops-platform
> export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
> aws login --profile p0-admin          # if your session has expired
> eval "$(aws configure export-credentials --profile p0-admin --format env)"
> ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
> export TF_VAR_alert_email=you@example.com
> ```
>
> **Reference solution:** `~/aws-devops-course/phases/phase-3/03-observability-slos/solutions/aws-devops-platform/` (`app/`, `scripts/error_budget.py`, `infra/modules/slo/`, `infra/modules/ecs-service/`).

### Before you start — Ship the tracing code, switched off

Lab 4 needs an image that *can* send traces. An image is only built when a change is merged to `main` (2.3), and merging while dev is up would make the Deploy run apply `main`'s code to dev, without this module's alarms. So ship the app change first, with dev **down**, and switched off: nothing changes until `OTEL_ENABLED=1`.

```bash
./scripts/env_is_up.sh dev                         # expect: up=false
git switch main && git pull && git switch -c feature/tracing-code
R=~/aws-devops-course/phases/phase-3/03-observability-slos/solutions/aws-devops-platform
cp "$R/app/tracing.py" app/ && cp "$R/app/main.py" app/main.py && cp "$R/app/requirements.txt" app/requirements.txt
git diff app/                                      # read it: setup_tracing(app), and 25 new pinned packages
deactivate 2>/dev/null; source .venv/bin/activate          # the app's venv (1.1)
python -m pip install -r requirements-dev.txt && python -m pytest -q       # expect: all pass (tracing is off)
```

`app/requirements.txt` gains the five OpenTelemetry packages **and everything they depend on**, each pinned with `==` (Phase 2 contract §1). It was made the 1.1 way: a fresh venv, `pip install` of the five, `pip check`, `pip freeze`. The versions follow FastAPI's: FastAPI already depends on `opentelemetry-api` 1.46.1, so the SDK must be 1.46.1 too (the 1.45 line can't be installed next to it). `app/main.py` is 3.2's, plus two lines: the import and `setup_tracing(app)`.

`tracing.py` (read it in the reference solution) does nothing unless `OTEL_ENABLED=1`. When it is, it names the service `orders-api`, makes X-Ray-compatible trace IDs, and sends spans to a collector on `localhost:4317`: the sidecar Lab 4 adds.

Merge it the Phase 2 way (pull request, CI and `security` green, merge commit, delete the branch; UI as of 2026-12-16). The Deploy run only publishes. Then:

```bash
git switch main && git pull
IMAGE_TAG="sha-$(git rev-parse HEAD | cut -c1-12)"; echo "$IMAGE_TAG"     # the image every lab below uses
git switch -c phase3/slo
terraform -chdir=infra/envs/dev init -input=false -backend-config="bucket=tfstate-${ACCOUNT_ID}-us-east-1"
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"
./scripts/approve.sh dev continue             # repeat after a minute if it "isn't waiting for approval (yet?)"
./scripts/verify_deploy.sh dev "$IMAGE_TAG"
ALB="http://$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)"
```

Confirm the new alert subscription email. Every `terraform … apply` below passes `-var "image_tag=$IMAGE_TAG"`: dev has no promotion file (3.1).

### Lab 1 — Compute the burn rate with metric math

- **Region:** `us-east-1`
- **Task:** generate traffic, then compute the error ratio and burn rate with metric math from the CLI.

```bash
LB="$(terraform -chdir=infra/envs/dev output -raw alb_arn_suffix)"
./scripts/traffic.sh "$ALB" 360 &            # 2.7's traffic: ~1 request a second for 6 minutes

cat > /tmp/sli.json <<EOF
[
  {"Id":"req","MetricStat":{"Metric":{"Namespace":"AWS/ApplicationELB","MetricName":"RequestCount","Dimensions":[{"Name":"LoadBalancer","Value":"$LB"}]},"Period":300,"Stat":"Sum"},"ReturnData":false},
  {"Id":"t5xx","MetricStat":{"Metric":{"Namespace":"AWS/ApplicationELB","MetricName":"HTTPCode_Target_5XX_Count","Dimensions":[{"Name":"LoadBalancer","Value":"$LB"}]},"Period":300,"Stat":"Sum"},"ReturnData":false},
  {"Id":"e5xx","MetricStat":{"Metric":{"Namespace":"AWS/ApplicationELB","MetricName":"HTTPCode_ELB_5XX_Count","Dimensions":[{"Name":"LoadBalancer","Value":"$LB"}]},"Period":300,"Stat":"Sum"},"ReturnData":false},
  {"Id":"burn","Expression":"((FILL(t5xx,0)+FILL(e5xx,0))/FILL(req,1))/0.005","Label":"burn rate (SLO 99.5%)"}
]
EOF
sleep 420
aws cloudwatch get-metric-data --metric-data-queries file:///tmp/sli.json \
  --start-time "$(date -u -d '-15 min' +%Y-%m-%dT%H:%M:%SZ)" --end-time "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  --query 'MetricDataResults[0].[Label,Values]' --output json
```

(macOS: replace `date -u -d '-15 min'` with `date -u -v-15M`.) Compare with 2.7's `./scripts/sli.sh dev 10`: the same traffic, measured from the logs.

- **Expected result:** the `burn rate` values are `0.0` (healthy app, no 5xx).
- **Verification command:** the `get-metric-data` command above returns at least one value and every value is `0.0`.
- **Teardown command:** `rm -f /tmp/sli.json` (`traffic.sh` ends by itself).
- **Cost note:** a few `GetMetricData` metrics — < USD 0.01.

### Lab 2 — Multi-window burn-rate alarms in Terraform

- **Region:** `us-east-1`
- **Task:** add `infra/modules/slo/`, call it from every env, and drill it on dev.

**1. The module.** Copy `infra/modules/slo/` (`variables.tf`, `main.tf`, `versions.tf`) from the reference solution and read `main.tf` with the concepts open. The heart of it, for each of the four windows:

```hcl
resource "aws_cloudwatch_metric_alarm" "burn" {
  for_each            = local.windows # fast_long, fast_short, slow_long, slow_short
  alarm_name          = "orders-${var.env}-burn-${each.key}"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  threshold           = each.value.burn # 14.4 for the fast pair, 6 for the slow pair
  treat_missing_data  = "notBreaching"
  # metric_query: RequestCount, Target 5xx and ELB 5xx over the window, then:
  # burn = ((FILL(t5xx,0) + FILL(e5xx,0)) / FILL(req,1)) / budget
}
```

and two composite alarms (`orders-<env>-slo-fast-burn` and `-slow-burn`), each `ALARM(long) AND ALARM(short)`, sending to 2.8's SNS topic.

**2. Call it from every env,** with `env = var.env`, so the three envs keep identical code (3.1 Lab 2). Add to each env's `main.tf`:

```hcl
# Burn-rate pages (3.3). Window lengths come from terraform.tfvars: dev uses short "lab mode" windows.
module "slo" {
  source             = "../../modules/slo"
  env                = var.env
  alb_arn_suffix     = module.ecs_service.alb_arn_suffix
  alerts_topic_arn   = module.monitoring.alerts_topic_arn
  fast_long_seconds  = var.slo_fast_long_seconds
  fast_short_seconds = var.slo_fast_short_seconds
}
```

to each env's `variables.tf`:

```hcl
variable "slo_fast_long_seconds" {
  description = "Fast-burn long window (3.3). 3600 everywhere except dev's lab mode."
  type        = number
  default     = 3600
}

variable "slo_fast_short_seconds" {
  description = "Fast-burn short window (3.3). 300 everywhere except dev's lab mode."
  type        = number
  default     = 300
}
```

and to **dev's** `terraform.tfvars` only, the lab mode, so drills finish in minutes (staging and prod keep the real windows):

```hcl
slo_fast_long_seconds  = 600 # lab mode: 10 min instead of 1 h
slo_fast_short_seconds = 60  # lab mode: 1 min instead of 5 min
```

Then add one line under **SLIs** in `docs/slo.md`: *"The burn-rate alarms and the release gate (3.3) use the load balancer's request and 5xx counts for every path, a close stand-in for the log-based SLI: alarms need a metric."*

```bash
terraform fmt -recursive infra
for e in dev staging prod; do diff infra/envs/dev/main.tf "infra/envs/$e/main.tf" >/dev/null && echo "$e: same main.tf"; done
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"     # adds 6 alarms; no deployment
```

**3. Drill it** (Concepts: "Drills under blue/green"). Turn on 20% errors with 2.6's failure flag, approve, and wait for the bake with **no traffic**:

```bash
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG" -var 'failure_flags={ERROR_RATE="0.2"}'
./scripts/approve.sh dev continue
./scripts/verify_deploy.sh dev "$IMAGE_TAG"         # waits through the 5-minute bake; expect: verify: OK
./scripts/traffic.sh "$ALB" 900 &                   # now the traffic: 15 minutes, in the background
```

- **Expected result:** 20% errors ÷ 0.5% budget = burn 40 > 14.4.
  - Within a few minutes, 2.8's `orders-dev-5xx` emails you: about 12 errors a minute is over its threshold.
  - Within roughly 10–15 minutes, `orders-dev-slo-fast-burn` goes to `ALARM` and emails you too.
  - The slow-burn composite may fire too. A burn rate is errors ÷ requests **in the window**, so when dev has had almost no traffic except the drill, the 6 h window is mostly drill as well. On real traffic, hours of healthy requests would dilute it.
  - `traffic.sh`'s summary shows about 20% `500`s.

  Two alarms for one problem: in a real team you'd keep the burn-rate page and turn the threshold alarm into a ticket. (Time-to-alarm for long-period metric-math alarms is unverified on a real run.)
- **Verification command:**

```bash
aws cloudwatch describe-alarms --alarm-names orders-dev-slo-fast-burn orders-dev-slo-slow-burn \
  --alarm-types CompositeAlarm --query 'CompositeAlarms[].[AlarmName,StateValue]' --output text
# during the drill: orders-dev-slo-fast-burn ALARM · orders-dev-slo-slow-burn OK or ALARM (low-traffic dev, see above)
```

Then end the drill with a normal apply (no flags), and approve it: `terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"`, `./scripts/approve.sh dev continue`, `./scripts/verify_deploy.sh dev "$IMAGE_TAG"`. Keep traffic going: the composite returns to `OK` once the short window clears (that's the point of the short window).

- **Teardown command:** section 9 (the alarms go with dev).
- **Cost note:** 4 metric-math alarms × 3 metrics × USD 0.10 + 2 composites × USD 0.50 = USD 2.20/month, prorated ≈ USD 0.07/day while they exist; two deployments ≈ USD 0.01.

### Lab 3 — Error budget as a release gate

- **Region:** `us-east-1`
- **Task:** add `scripts/error_budget.py`, which reads the last N days of an env's load-balancer metrics and exits non-zero when the budget is spent, and run it on every promotion PR.

**1. The script.** Copy `scripts/error_budget.py` from the reference solution and read it. Like `check_tags.py` (2.2), it calls the AWS CLI, so it needs no Python packages. It finds the load balancer **by name** (`orders-<env>-alb`), so a rebuilt dev (new load balancer, new metric dimension) needs no reconfiguration. Exit `0` = budget left, `1` = spent, `2` = couldn't measure (env down, no traffic, AWS error). "Couldn't measure" never counts as "fine".

```bash
chmod +x scripts/error_budget.py
python3 scripts/error_budget.py dev 1; echo "exit: $?"
```

**2. Let the read-only role read metrics.** The gate runs on pull requests, so it uses `gha-plan` (a PR may never use `gha-deploy`, which trusts only `main`, 2.4). `gha-plan` can already describe load balancers; add `cloudwatch:GetMetricData` in `infra/bootstrap/plan-role.tf`, as one more statement in `gha_plan_dev`:

```hcl
  # 3.3: the error-budget gate reads load-balancer metrics (read-only; Describe/Get calls can't be scoped).
  statement {
    sid       = "ErrorBudgetRead"
    actions   = ["cloudwatch:GetMetricData"]
    resources = ["*"]
  }
```

and apply bootstrap yourself, as always (ADR 0005): `terraform -chdir=infra/bootstrap plan` (expect: `plan-dev` changes in place), then `apply`.

**3. The gate.** In 3.1, you promote by a PR that changes `infra/envs/staging/release.auto.tfvars`. Gate exactly that PR with `.github/workflows/promotion-gate.yml`:

```yaml
# Promotion gate (3.3): a PR that promotes a release is blocked while dev's error budget is spent.
# The "budget-override" label is the reviewed way to ship a reliability fix anyway.
name: promotion-gate
on:
  pull_request:
    types: [opened, synchronize, reopened, labeled, unlabeled]
    paths:
      - "infra/envs/staging/release.auto.tfvars"
      - "infra/envs/prod/release.auto.tfvars"
permissions:
  id-token: write
  contents: read
jobs:
  error-budget:
    runs-on: ubuntu-24.04
    timeout-minutes: 5
    if: ${{ !contains(github.event.pull_request.labels.*.name, 'budget-override') }}
    steps:
      - uses: actions/checkout@v7
      - uses: aws-actions/configure-aws-credentials@v6
        with:
          role-to-assume: ${{ secrets.AWS_PLAN_ROLE_ARN }} # read-only gha-plan
          aws-region: us-east-1
      - name: Is there error budget left on dev?
        run: python3 scripts/error_budget.py dev 7 0.995
```

The runner image has Python 3 and the AWS CLI, and the script needs nothing else. If dev is down, the script can't measure and the gate fails (exit 2) with a message saying so: bring dev up for a day before promoting, or use the override.

- **Expected result:** after the Lab 2 drill (20% errors on several hundred requests), dev's budget for the last day is spent: the script prints a negative `budget_remaining` and exits `1`. A promotion PR shows `promotion-gate / error-budget` failing until a reviewer adds the label `budget-override` (UI as of 2026-12-16: the PR's **Labels** box in the right-hand column).
- **Verification command:**

```bash
python3 scripts/error_budget.py dev 1; echo "exit: $?"
# expect after the drill: budget_remaining=<negative %> and exit: 1
python3 scripts/error_budget.py nosuchenv 1; echo "exit: $?"
# expect: orders-nosuchenv-alb doesn't exist … can't measure the budget, and exit: 2
terraform -chdir=infra/bootstrap plan -detailed-exitcode >/dev/null; echo "bootstrap plan exit: $?"
# expect: bootstrap plan exit: 0
```

- **Teardown command:** none (code only; the `gha-plan` statement stays, free).
- **Cost note:** 3 metrics per run — < USD 0.01.

### Lab 4 — Trace a request with OpenTelemetry and X-Ray

- **Region:** `us-east-1`
- **Task:** add the collector sidecar to the service module, turn tracing on for dev, and find a failing request's trace.

**4a. The code is already in the image** ("Before you start"). Check:

```bash
curl -s "$ALB/version"; echo                      # expect: {"version":"<IMAGE_TAG>"}: the image with tracing.py
```

**4b. Add the collector sidecar.** Make these changes in **your** `infra/modules/ecs-service/` by hand. Don't copy the reference files over yours: yours carries 3.2's Checkov skips, and `security / python` would fail without them. The reference solution's `main.tf` and `variables.tf` show the end result. There's a variable `enable_tracing` (`bool`, default `false`), and when it's `true`:

- a second container in the task definition, `adot-collector` (image `public.ecr.aws/aws-observability/aws-otel-collector:v0.51.0`, `essential = false`, logs to the app's log group with the prefix `adot`);
- `OTEL_ENABLED=1` and `ENV=<env>` added to the app's environment, so the app sends spans and X-Ray shows which env they came from;
- the AWS-managed policy `AWSXRayDaemonWriteAccess` attached to the **task role** (the collector sends traces with the task's own credentials).

In `variables.tf`, add:

```hcl
variable "enable_tracing" {
  description = "3.3: add the ADOT collector sidecar, let the task role write to X-Ray, and set OTEL_ENABLED=1."
  type        = bool
  default     = false
}
```

In `main.tf`, inside `aws_ecs_task_definition.app`, change the start of `container_definitions` from `jsonencode([{` to `jsonencode(concat([{`, make the app's environment use `local.app_env`, and replace the closing `}])` with the collector, added only when tracing is on:

```hcl
  container_definitions = jsonencode(concat([{
    # ... name, image, essential, portMappings as before ...
    environment = [for k, v in local.app_env : { name = k, value = v }]
    # ... secrets, logConfiguration as before ...
    }], var.enable_tracing ? [{
    name      = "adot-collector"
    image     = "public.ecr.aws/aws-observability/aws-otel-collector:v0.51.0"
    essential = false # if the collector stops, the app keeps serving (it just stops sending traces)
    command   = ["--config=/etc/ecs/ecs-default-config.yaml"]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.app.name
        awslogs-region        = data.aws_region.current.region
        awslogs-stream-prefix = "adot"
      }
    }
  }] : []))
```

and below the task definition:

```hcl
# 3.3: the app's settings, plus what tracing needs when it's on (ENV names the environment in X-Ray).
locals {
  app_env = merge(var.container_env, var.enable_tracing ? { OTEL_ENABLED = "1", ENV = var.env } : {})
}

# 3.3: the collector sends traces with the TASK role's credentials (the task's own permissions, not ECS's).
resource "aws_iam_role_policy_attachment" "xray" {
  count      = var.enable_tracing ? 1 : 0
  role       = aws_iam_role.task.name
  policy_arn = "arn:aws:iam::aws:policy/AWSXRayDaemonWriteAccess"
}
```

Run `terraform fmt -recursive infra`, then 3.2's `checkov -d infra --framework terraform --compact --quiet`: suppress any new finding on these resources with a reason, as in 3.2 Lab 4.

The ADOT default configuration also runs a metrics pipeline that writes to CloudWatch. This module grants only the X-Ray policy, so expect some `AccessDenied` lines for metrics in the `adot` log stream. They're harmless: traces still flow.

Pass it through from every env (identical code again): in each env's `variables.tf`,

```hcl
variable "enable_tracing" {
  description = "Run the ADOT collector sidecar and send traces to X-Ray (3.3). Needs cpu >= 512, memory >= 1024."
  type        = bool
  default     = false
}
```

and in each env's `main.tf`, inside `module "ecs_service"`: `enable_tracing = var.enable_tracing`. Turn it on for **dev only**, with a bigger task for the sidecar, in dev's `terraform.tfvars`: `cpu = 512`, `memory = 1024`, `enable_tracing = true`. Then:

```bash
terraform fmt -recursive infra
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"
./scripts/approve.sh dev continue
./scripts/verify_deploy.sh dev "$IMAGE_TAG"
```

- **Expected result:** after ~20 requests, X-Ray shows traces for `orders-api` with a span per request; during a drill (`ERROR_RATE` on, as in Lab 2), a request that failed shows `http.status_code = 500` on its span.
- **Verification command:**

```bash
./scripts/traffic.sh "$ALB" 30; sleep 60
aws xray get-trace-summaries --start-time "$(date -u -d '-10 min' +%s)" --end-time "$(date -u +%s)" \
  --query 'length(TraceSummaries)'
# expect: a number > 0
aws xray get-trace-summaries --start-time "$(date -u -d '-10 min' +%s)" --end-time "$(date -u +%s)" \
  --filter-expression 'service("orders-api") AND http.status = 500' --query 'length(TraceSummaries)'
# expect: 0 now (ERROR_RATE is off); > 0 during a drill
```

(The v0.51.0 `ecs-default-config.yaml` sends the OTLP traces pipeline to the `awsxray` exporter, and X-Ray names the segment from `service.name`, so traces appear as `orders-api` — https://aws-otel.github.io/docs/setup/ecs.)

- **Teardown command:** section 9. To keep tracing code but stop paying for the sidecar: `enable_tracing = false`, `cpu = 256`, `memory = 512` in dev's `terraform.tfvars`, apply, approve.
- **Cost note:** +≈ USD 0.012/hour for the bigger task; traces within the free 100,000/month; one deployment ≈ USD 0.005.

## 7. Debugging lab (incident)

- **Scenario — the email you get:**

> 🚨 **Email from AWS Notifications — 14:07 — `ALARM: "orders-dev-slo-fast-burn"`.** Burn rate > 14.4 on both windows. Dashboard (2.8): request rate normal, p95 latency normal, 5xx rising. Nobody has merged anything today. **You're on call: stop the burn, find what changed and who changed it, and make Terraform agree with reality again.**

- **How to create the broken state** (dev up with Labs 2 and 4 applied, no drill running, no deployment in progress):

```bash
export COURSE=~/aws-devops-course                     # your clone of this course repo
bash "$COURSE/phases/phase-3/03-observability-slos/labs/incident-burn/break.sh"
# it takes 5-10 minutes and sends no traffic. When it prints "Done", start normal traffic for 15 minutes:
./scripts/traffic.sh "$ALB" 900
```

- **Symptom you will see:** within ~10–15 min the fast-burn composite alarm fires and the alert email arrives (2.8's `orders-dev-5xx` too). `/health` still returns 200: the service is "up" but failing a share of real requests.
- **Your task:**
  - **Find the change.** Use X-Ray (`get-trace-summaries` with a `http.status = 500` filter, then `batch-get-traces` on one ID), the app's JSON logs (`aws logs tail /ecs/orders-dev --since 20m --filter-pattern '{ $.status = 500 }'`), `aws ecs describe-services` (deployments and events) and `aws ecs describe-task-definition` (diff revisions).
  - **Stop the burn first.** A rollback is a deployment too: approve it.
  - **Then fix it properly,** so a plan shows no drift (2.4).
  - **Write it up:** a 3-line incident note including budget spent, or a full report with 2.8's `docs/incidents/TEMPLATE.md`.

  The drift part is 2.4's lesson and 2.8's drill again; what's new here is finding it from traces and burn rate.
- **Done when:**

```bash
aws cloudwatch describe-alarms --alarm-names orders-dev-slo-fast-burn --alarm-types CompositeAlarm \
  --query 'CompositeAlarms[0].StateValue' --output text                           # OK
./scripts/tf_plan.sh dev >/dev/null 2>&1; echo "plan exit: $?"                   # plan exit: 0
```

- **Teardown:** the hotfix revision was registered by hand, without Terraform's tags, so neither `teardown.sh` (which deletes inactive revisions) nor `check_tags.py` would ever find it. Once dev is back on Terraform's revision, deregister and delete it:

```bash
N=<the hotfix revision number>          # from your diagnosis
aws ecs deregister-task-definition --task-definition "orders-dev:$N" >/dev/null
aws ecs delete-task-definitions --task-definitions "orders-dev:$N" --query 'failures' --output text   # expect: no output
```

Diagnosis path: `solutions/incident.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. SLO 99.5%. In one hour you served 2,000 requests and 50 failed. What's the burn rate, and would the fast-burn page fire?
2. Why does each alert pair a long window with a short one? What goes wrong with only the long one? Only the short one?
3. Why does dev use 10 min / 1 min windows, and why must staging and prod not? Where in your code is that difference, and why there?
4. Show the composite alarm rule for the fast-burn page. What happens if one of the two child alarms is missing data?
5. Run `scripts/error_budget.py dev`. Explain each number it prints, and why "couldn't measure" exits 2 instead of 0.
6. What can a trace tell you that the JSON log line for the same request can't?
7. Which IAM role needs `AWSXRayDaemonWriteAccess` — the task role or the execution role — and why?
8. During an incident, why do you roll back *before* you start debugging the root cause? And why did every drill in this module wait for the bake to finish before sending traffic?

## 9. Teardown

```bash
./scripts/teardown.sh dev; echo "exit: $?"     # removes the env, its alarms (module.slo), composites and sidecar
```

**Confirm nothing is left:**

```bash
aws cloudwatch describe-alarms --alarm-name-prefix orders-dev --alarm-types MetricAlarm CompositeAlarm \
  --query '[MetricAlarms[].AlarmName, CompositeAlarms[].AlarmName][]' --output text
# expect: no output
python3 scripts/check_tags.py dev; echo "exit: $?"
# expect: … nothing tagged env=dev left …, exit: 0
aws secretsmanager list-secrets --include-planned-deletion \
  --query "SecretList[?starts_with(Name, 'orders/')].Name" --output text
# expect: no output (enable_api_key_secret = false — module 3.2)
```

X-Ray traces expire on their own (30-day retention) and aren't billed for storage.

Before merging `phase3/slo` (dev down; merge commit, delete the branch; UI as of 2026-12-16): put dev back to the size later modules assume: `enable_tracing = false`, `cpu = 256`, `memory = 512` in `infra/envs/dev/terraform.tfvars`. (Left at 512/1024, every later dev session costs ≈ USD 0.067/h instead of 0.055/h.) Keep the lab-mode windows in dev's file: they only make drills faster.

## 10. Last verified

- **Date:** NOT YET VERIFIED — drafted 2026-11-17; rewritten 2026-12-16 against the finished Phase 2 (session 23).
- **Verified by:** —
- **Region:** `us-east-1`
- **Versions:** Terraform 1.17.2 · `hashicorp/aws` 6.75.0 · AWS CLI 2.34.49 · Python 3.12.16 · opentelemetry-sdk / exporter-otlp 1.46.1 · opentelemetry-instrumentation-fastapi 0.67b1 · opentelemetry-sdk-extension-aws 2.1.0 · opentelemetry-propagator-aws-xray 1.0.2 · ADOT collector `v0.51.0` · runner `ubuntu-24.04` · `actions/checkout@v7` · `aws-actions/configure-aws-credentials@v6`
- **Notes (author checks, not a verification):**
  - **The app:** the reference `app/requirements.txt` was built in a fresh Python 3.12 venv; `pip check` is clean. All 23 tests pass with tracing off. With `OTEL_ENABLED=1`, a request still answers 200, with spans exported to the (absent) collector.
  - **Terraform:** the reference `slo` and `ecs-service` modules pass `terraform fmt -check` and `terraform validate` (Terraform 1.17.2, `hashicorp/aws` 6.75.0) in the Phase 2 dev env with the Lab 2 and 4b additions.
  - **`error_budget.py`:** tested against a stubbed AWS CLI (budget left, spent, no traffic, env down).
  - **`break.sh`:** syntax-checked only.
  - **Not run against AWS:** composite-alarm timing, X-Ray output, the ADOT sidecar.
