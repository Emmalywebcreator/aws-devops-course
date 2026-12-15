---
phase: "phase-2"
moduleId: "2.8"
title: "Observability II: alarms, dashboards, incident drill"
goal: "Get an email within minutes when users are hurting, have one page that shows why, and practise answering a real outage end to end, from the alarm to a written incident report."
timeEstimate: "6-7.5h"
costEstimate: "<$1"
costAssumptions: "us-east-1, on-demand, no free tier; dev env prices as 2.1 (≈ USD 0.050/h), up about 5-6.5 h ≈ USD 0.25-0.33; green task during ≈ 4 blue/green deployments ≈ USD 0.02; alarm (USD 0.10 per alarm metric-month), Logs and Logs Insights prices from the AWS price list 2026-12-15; dashboard (USD 3/month, prorated by the hour, ≈ 6 h ≈ USD 0.02-0.03) and SNS email from the pricing pages, to re-confirm; 2 alarms with 4 alarm metrics < USD 0.01; ≈ 20 SNS emails ≈ USD 0; CloudWatch Logs, Logs Insights and metric API calls < USD 0.01; GitHub Free Actions minutes ≈ 50-70 min (more if approvals wait: up to 50 min per Deploy run); if you skip teardown ≈ $1.32/day"
lastVerified: null
prerequisites: ["2.7"]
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

# Phase 2 · Module 2.8 — Observability II: alarms, dashboards, incident drill

## 1. Goal

Get an email within minutes when users are hurting, have one page that shows why, and practise answering a real outage end to end, from the alarm to a written incident report.

## 2. Prerequisites

- **Modules:** [2.7 Observability I](../07-logs-metrics-slos/module.md): the JSON request logs, the ALB metrics, `traffic.sh`, the SLOs. Also used directly:
  - [2.6 Safe releases II](../06-blue-green-approval-rollback/module.md): the two target groups, the deploy alarm `orders-dev-deploy-5xx`, `approve.sh`, the runbook (`docs/runbook.md`).
  - [2.4 Terraform in CI](../04-terraform-in-ci/module.md): `tf_plan.sh`, the drift check, `gha-plan`, applying `infra/bootstrap` yourself.
  - [2.2 Terraform for real](../02-terraform-for-real/module.md): the security groups (`orders-dev-alb-sg`, `orders-dev-app-sg`), `teardown.sh`.
  - [0.0 Account safety](../../phase-0/00-account-safety/module.md): your billing alarm, which already emails you through SNS.
- **Tools installed:** AWS CLI 2.34.49 (2.6), Terraform 1.17.2, Python 3.12.
- **Access:** your AWS account (admin user), GitHub, and an **email inbox you can open during the labs** (alarm emails go there).
- Update the course clone for the lab files: `git -C ~/aws-devops-course pull`.

> **End every sitting with the teardown** (section 9): `./scripts/teardown.sh dev`.

## 3. Time estimate

**6–7.5 hours**, over two sittings. Dev is up for about 5–6.5 hours (every lab needs it).

| Lab | Time |
|---|---|
| 1 — Where alerts go: a topic and your email | 1 h (bring-up included) |
| 2 — Two alarms that cover both target groups | 1–1.5 h |
| 3 — One dashboard, and the runbook | 1 h |
| 4 — Incident drill and write-up | 1.5–2 h |
| Debugging lab | 45 min |
| Teardown | 0.5 h |
| Reading the concepts | 0.5 h |

## 4. Cost estimate

**Under USD 1** (about USD 0.35–0.40) if you end every sitting with the teardown. Unit prices (`us-east-1`): 2.1's for the environment; alarms, Logs and Logs Insights from the AWS price list (read 2026-12-15); the dashboard and SNS email from https://aws.amazon.com/cloudwatch/pricing/ and https://aws.amazon.com/sns/pricing/ (author's figures, not in the price data read; re-confirm on the human run).

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| Dev environment (ALB + 1 task (Fargate 0.25 vCPU / 0.5 GB) + 3 public IPv4) | **yes, every hour it's up** | ≈ USD 0.050/h (2.2's breakdown; ALB capacity units negligible at lab traffic) | ≈ 5–6.5 h | ≈ USD 0.25–0.33 |
| Green task during blue/green deployments (2.6) | yes, while both run | ≈ USD 0.017/h (task + its public IPv4) | ≈ 4 deployments × ≈ 15–20 min (bring-up × 2, the merges in Labs 3 and 4) ≈ 1–1.3 h | ≈ USD 0.02 |
| CloudWatch dashboard `orders-dev` | **yes, every hour it exists** | USD 3/month, prorated by the hour (the first 3 dashboards in an account are free: not assumed) | ≈ 6 h | ≈ USD 0.02–0.03 |
| The two new alarms (4 alarm metrics: each alarm adds up two metrics) | **yes**, prorated | USD 0.10 per alarm metric per month | ≈ 6 h | < USD 0.01 |
| The deploy alarm (2.6) | yes, prorated | USD 0.10/month | ≈ 6 h | < USD 0.01 |
| SNS topic and email notifications | per notification | topic: free; email: USD 2.00 per 100,000 (first 1,000/month free: not assumed) | ≈ 20 emails | ≈ USD 0 |
| CloudWatch Logs, Logs Insights (incl. the dashboard's log table), metric API calls | per GB / per query / per request | as 2.7: USD 0.50/GB ingested, USD 0.005/GB scanned, USD 0.01 per 1,000 requests | ≈ 3 MB of logs; ≈ 30 dashboard refreshes and queries × a few MB; ≈ 50 metric calls | < USD 0.01 |
| GitHub Actions minutes | only while running | GitHub Free: 2,000 minutes/month for private repos (1.3) | 2 PRs (Labs 3, 4) × ≈ 5–8 min; 2 Deploy runs with dev up ≈ 20 min each (approval + bake); 2.4's daily drift check ≈ 1 min/day | ≈ 50–70 min (more if an approval waits: a Deploy run can take up to 50 min), USD 0 |

- **Pricing assumptions:** Region `us-east-1`; on-demand; standard-resolution alarms (one check a minute, the cheaper kind); no AWS free tier assumed; GitHub Free for Actions.
- **Total if you follow the teardown steps:** under USD 1.
- **If you skip teardown: about USD 1.32/day** (2.7's USD 1.21, plus the dashboard USD 3 ÷ 30 = 0.10, plus the two alarms' 4 × USD 0.10 ÷ 30 ≈ 0.013).
- **Ongoing after teardown:** as 2.7: the ECR images (up to 2 more from this module's merges) and the daily drift check. The topic, alarms and dashboard go with dev: `teardown.sh` now checks the dashboard by name too (dashboards can't carry tags, so `check_tags.py` can't see them).

## 5. Concepts

> Each concept is short and used straight away in a lab.

### Alerting: a person finds out before users tell them

- **Problem it solves:** in 2.7 you could measure everything, but only by running a command. At 03:00, or while you're in a meeting, nobody runs `sli.sh`. Users notice first, and they tell you (or they leave).
- **How it works:** a **CloudWatch alarm** watches one number (a metric, or a small calculation over metrics) every minute and has three states:
  - **`OK`**: the number is fine;
  - **`ALARM`**: the number has crossed the threshold for long enough;
  - **`INSUFFICIENT_DATA`**: not enough data to decide (a brand-new alarm, for example).

  When the state changes, the alarm runs its **actions**. Here the action is "publish a message to an **SNS topic**". SNS (Simple Notification Service) delivers each message to everyone **subscribed** to the topic: here your email. The alarm doesn't know who is listening. You can add a second person, or a chat tool, later without touching any alarm. You've used this pair before: your billing alarm (0.0) emails you through SNS.

  An email subscription does nothing until you click the **Confirm subscription** link AWS sends you; unconfirmed subscriptions are deleted after 48 hours.
- **Applied in:** Lab 1.
- **Sources:** https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/AlarmThatSendsEmail.html · https://docs.aws.amazon.com/sns/latest/dg/sns-email-notifications.html

### Alarm on symptoms users feel, not on everything

- **Problem it solves:** an alarm that fires when nothing is wrong teaches people to ignore alarms. An alarm on "CPU above 80%" fires on a busy but healthy afternoon, and stays quiet when the app answers every request with an error at 5% CPU.
- **How it works:** alarm on what users experience. This module has two alarms, both on the load balancer's metrics (2.7):
  1. **`orders-dev-5xx`: users are getting errors.** It adds up two metrics with a small formula (CloudWatch calls this **metric math**): `HTTPCode_Target_5XX_Count` (the app answered 5xx) **+** `HTTPCode_ELB_5XX_Count` (the load balancer answered 5xx itself, because it couldn't get an answer from a healthy task). Threshold: 5 or more a minute.
  2. **`orders-dev-no-healthy-targets`: nobody can serve users.** `HealthyHostCount` is reported **per target group**. (AWS calls each registered task a *target*, and this metric counts healthy *hosts*: here all three words mean a running task.) Since 2.6, users are on one of *two* target groups, and which one changes with every release. So the alarm adds up both groups and fires when the sum is below 1.

  Three settings decide how jumpy an alarm is:
  - **period** and **evaluation periods**: each data point covers 60 seconds; the alarm looks at the last 3;
  - **datapoints to alarm**: 2 of those 3 must be bad. One bad minute (a blip) doesn't send anyone an email; two do. The price: about 2–3 minutes before the email. Example: minute 1 has 7 errors, minute 2 has 0, minute 3 has 6: 2 bad minutes out of 3, so `ALARM`. Only minute 1 bad: still `OK`;
  - **missing data**: what an empty minute means. For 5xx, no data = no errors (`notBreaching`). For healthy tasks, no data = no registered targets at all (`breaching`): the worst case, not a quiet one.

  2.6's deploy alarm is different on purpose: it counts only the app's 5xx and **rolls back a release**; nobody gets an email. These two **wake a person**, whatever the cause.
- **Applied in:** Lab 2 and the debugging lab.
- **Sources:** https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/alarm-evaluation.html · https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/alarms-and-missing-data.html · https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/using-metric-math.html · https://docs.aws.amazon.com/elasticloadbalancing/latest/application/load-balancer-cloudwatch-metrics.html

### A dashboard: one page for the person who got the email

- **Problem it solves:** the email says *that* something is wrong. The next question is *what*, and typing five `get-metric-statistics` commands while users wait is slow.
- **How it works:** a **CloudWatch dashboard** is a page of **widgets**, defined as JSON (here, in Terraform). This one has, top to bottom: the two alarms' states; requests and both kinds of 5xx; p95 response time with the 300 ms SLO line from 2.7; healthy tasks per target group; and a table of the latest `ERROR` lines from the app's logs (a Logs Insights query that runs when you open the page). A dashboard costs USD 3 a month, by the hour, even when nobody looks at it: it's created and destroyed with dev.
- **Applied in:** Lab 3.
- **Source:** https://docs.aws.amazon.com/AmazonCloudWatch/latest/APIReference/CloudWatch-Dashboard-Body-Structure.html

### Incidents: restore first, then understand, then write it down

- **Problem it solves:** under pressure, people guess, change three things at once, and afterwards nobody remembers what happened or why. The same outage happens again a month later.
- **How it works:** an **incident** is any time users are hurt. Answering one has an order:
  1. **Acknowledge** and note the time: you're on it.
  2. **Restore service** first, by the fastest safe route: roll back a release (2.6) or put back a change. A full understanding can wait.
  3. **Find the cause** from evidence: the runbook's three questions (are users affected? did we change something? did someone change AWS by hand?).
  4. **Write it up** within a day (an **incident report**, also called a postmortem): what users experienced, a timeline, the root cause, and actions that stop it happening again. The write-up is **blameless**: it describes how the system *allowed* the problem ("a rule could be deleted by hand, and nothing flagged it for a day"), not who to blame ("Sam deleted a rule"). People who expect blame hide mistakes; people who don't, report them early.

  **Drift** is the cause you'll meet in Lab 4: AWS changed by hand, so it no longer matches the code. `tf_plan.sh` (2.4) shows it, and `terraform apply` puts AWS back the way the code says.
- **Applied in:** Lab 4.
- **Source:** https://sre.google/sre-book/postmortem-culture/ (Google SRE book, "Postmortem Culture: Learning from Failure")

## 6. Labs

> **Region:** `us-east-1` for every lab.
>
> **Where:** `~/aws-devops-platform`.
>
> **Every new terminal:** 2.2's lines, **plus one new line** for this module. Terraform needs your alert address on every plan and apply. Rather than typing `-var` each time, export it once: Terraform reads any `TF_VAR_<name>` environment variable as the value of the variable `<name>`, so every `plan`, `apply` and script picks it up.
>
> ```bash
> cd ~/aws-devops-platform
> export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
> aws login --profile p0-admin          # if your session has expired
> eval "$(aws configure export-credentials --profile p0-admin --format env)"
> ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
> IMAGE_TAG="$(aws ecr describe-images --repository-name aws-devops-platform \
>   --query 'sort_by(imageDetails,&imagePushedAt)[-1].imageTags[0]' --output text)"; echo "$IMAGE_TAG"
> export TF_VAR_alert_email=you@example.com   # NEW in 2.8: where alarm emails go
> ```
>
> **Reference solution:** `~/aws-devops-course/phases/phase-2/08-alarms-dashboards-incidents/solutions/aws-devops-platform/` (`infra/modules/monitoring/`, `infra/envs/dev/`, `infra/bootstrap/deploy-permissions.tf`, the two workflows, `scripts/tf_plan.sh`, `scripts/teardown.sh`, `docs/runbook.md`, `docs/incidents/TEMPLATE.md`).

### Lab 1 — Where alerts go: a topic and your email

- **Region:** `us-east-1`.
- **Task:** give the CI roles permission to read the new resources, tell GitHub your alert address, create the monitoring module with only its topic and email subscription, and bring dev up with it.

**1. Permissions first.** CI doesn't apply `infra/bootstrap`; you apply it yourself, as in 2.6. Copy `infra/bootstrap/deploy-permissions.tf` from the reference solution and read the diff: four read actions are added to the shared list, so that `gha-deploy` and `gha-plan` can refresh the dashboard, the topic and the subscription.

```bash
git switch main && git pull && git switch -c feature/monitoring
git diff infra/bootstrap                     # 4 added lines: cloudwatch:GetDashboard, sns:GetTopicAttributes, ...
terraform -chdir=infra/bootstrap plan        # read it: deploy-dev and plan-dev change in place, nothing else
terraform -chdir=infra/bootstrap apply
```

**2. The address, for CI.** The Deploy and Terraform workflows now apply and plan the monitoring module, so they need the address too. Store it as a **secret**, not a variable: GitHub hides secrets in logs, and your plan output is posted in run summaries.

(UI as of 2026-12-15, from GitHub's docs, not click-checked): your repo → **Settings** → **Secrets and variables** → **Actions** → **New repository secret**. Name: **`ALERT_EMAIL`**, value: your address → **Add secret**.

Copy the two workflows from the reference solution. The only change is one `env:` line per job: `TF_VAR_alert_email: ${{ secrets.ALERT_EMAIL }}` (in `deploy.yml`'s `deploy` job, and `terraform.yml`'s `plan` and `drift` jobs). Copy `scripts/tf_plan.sh` (it now stops with a clear message if `TF_VAR_alert_email` isn't set) and `scripts/teardown.sh` (it sets a placeholder address for `destroy`, and checks the dashboard is gone).

**3. The module, part 1.** Create `infra/modules/monitoring/` with `versions.tf`, `variables.tf` and `outputs.tf` copied from the reference solution, and a `main.tf` with **only** the top of the reference file: the `locals` block, `data "aws_region"`, and the two SNS resources:

```hcl
# Monitoring (2.8): tell a person when users are hurting, and give them one page to look at.

locals {
  name = "orders-${var.env}"
  # The two target groups (2.6). Whichever one users are on, the alarm watches both.
  target_groups = [var.target_group_arn_suffix, var.alternate_target_group_arn_suffix]
}

data "aws_region" "current" {}

# --- Who gets told: an SNS topic, and your email subscribed to it ------------------------------------
resource "aws_sns_topic" "alerts" {
  name = "${local.name}-alerts"
}

# Email subscriptions must be confirmed by clicking the link AWS emails you; until then nothing is delivered.
resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}
```

Until Lab 3, `outputs.tf` refers to resources that don't exist yet: keep only its `alerts_topic_arn` output for now.

`variables.tf` marks `alert_email` as `sensitive` (plans print `(sensitive value)` instead of your address) and checks that it looks like an email address.

**4. Use it from dev.** Copy `infra/envs/dev/main.tf`, `variables.tf` and `outputs.tf` from the reference solution, then remove the `alarm_names` and `dashboard_name` outputs from `infra/envs/dev/outputs.tf` until Labs 2 and 3. `main.tf` gains a `module "monitoring"` block; `variables.tf` gains `alert_email`. A new module needs `init` again:

```bash
terraform -chdir=infra/envs/dev init -backend-config="bucket=tfstate-${ACCOUNT_ID}-us-east-1"
terraform -chdir=infra/envs/dev plan -var "image_tag=$IMAGE_TAG" | grep -E 'module.monitoring|sensitive|Plan:'
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"
./scripts/approve.sh dev continue      # if it says "isn't waiting for approval", wait a minute and run it again
./scripts/verify_deploy.sh dev "$IMAGE_TAG"
```

Until you merge in Lab 3, dev has the monitoring resources but `main` doesn't have their code. Two things follow. Don't merge anything else to `main` while dev is up: its Deploy run would try to remove the monitoring resources, and `gha-deploy` isn't allowed to. And the daily drift check (2.4) will report them as drift until you merge. That's expected.

**5. Confirm, then test.** Open the email from **AWS Notifications** (subject like "AWS Notification - Subscription Confirmation") and click **Confirm subscription**. Then send a test message through the topic:

```bash
TOPIC="$(terraform -chdir=infra/envs/dev output -raw alerts_topic_arn)"
aws sns list-subscriptions-by-topic --topic-arn "$TOPIC" --query 'Subscriptions[].SubscriptionArn' --output text
aws sns publish --topic-arn "$TOPIC" --subject "orders-dev test" --message "If you can read this, alerts reach you."
```

- **Expected result:**
  - the plan's monitoring lines are `module.monitoring.aws_sns_topic.alerts` and `module.monitoring.aws_sns_topic_subscription.email` (both `will be created`), and the endpoint shows as `(sensitive value)`;
  - before you click the link, `list-subscriptions-by-topic` prints `PendingConfirmation`; after, an ARN ending in a long ID (`arn:aws:sns:us-east-1:<account>:orders-dev-alerts:…`);
  - the test email arrives within a minute or two (check spam the first time).
- **Verification command:**

```bash
aws sns list-subscriptions-by-topic --topic-arn "$TOPIC" --query 'Subscriptions[0].SubscriptionArn' --output text | grep -c '^arn:'   # expect: 1
```

- **Teardown command:** continue to Lab 2, or `./scripts/teardown.sh dev` (the topic and its subscription go with dev; you'll confirm a new subscription next sitting).
- **Cost note:** the topic is free; the test email ≈ USD 0.

### Lab 2 — Two alarms that cover both target groups

- **Region:** `us-east-1`.
- **Task:** add the two alarms, apply, and prove each one can reach you without breaking anything.

**1. Add the alarms.** From the reference `infra/modules/monitoring/main.tf`, copy the two resources `aws_cloudwatch_metric_alarm.errors` and `aws_cloudwatch_metric_alarm.no_healthy_targets` into your `main.tf` (below the SNS resources). Here's the first one, shortened, with what each part does:

```hcl
resource "aws_cloudwatch_metric_alarm" "errors" {
  alarm_name          = "${local.name}-5xx"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 5              # 5 or more errors in a minute is a bad minute
  evaluation_periods  = 3              # look at the last 3 minutes...
  datapoints_to_alarm = 2              # ...and alarm if 2 of them were bad
  treat_missing_data  = "notBreaching" # an empty minute = no errors
  alarm_actions       = [aws_sns_topic.alerts.arn] # email on ALARM...
  ok_actions          = [aws_sns_topic.alerts.arn] # ...and when it's over

  metric_query { id = "app" ... }      # fetch: the app's 5xx per minute
  metric_query { id = "lb" ... }       # fetch: the load balancer's 5xx per minute
  metric_query {
    id          = "errors"
    expression  = "FILL(app, 0) + FILL(lb, 0)" # add them; FILL(x, 0) = treat an empty minute as 0
    return_data = true                         # this sum is what the alarm watches
  }
}
```

`no_healthy_targets` has the same shape, with three differences: its two metrics are `HealthyHostCount` for `local.target_groups[0]` **and** `[1]` (both target groups); missing data is `breaching`; and it has a `warm_up_configuration`. After the alarm is **created**, it stays in `INSUFFICIENT_DATA` and sends nothing for 10 minutes (`only_start_evaluating_after_warm_up_period_ends = true`: the full 10, even if data arrives sooner), so bringing dev up doesn't email you while the first task starts.

Add the `alarm_names` output back, in both the module's `outputs.tf` and `infra/envs/dev/outputs.tf`.

```bash
terraform fmt -recursive infra
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"
aws cloudwatch describe-alarms --alarm-name-prefix orders-dev \
  --query 'MetricAlarms[].[AlarmName,StateValue]' --output table
```

**2. Test the email path** without an outage. `set-alarm-state` changes an alarm's state by hand, until its next evaluation (about a minute later) puts it back:

```bash
aws cloudwatch set-alarm-state --alarm-name orders-dev-5xx --state-value ALARM \
  --state-reason "Lab 2: testing that the alarm email reaches me"
```

**3. Read the alarm's history** (what you'll use for timelines in Lab 4):

```bash
aws cloudwatch describe-alarm-history --alarm-name orders-dev-5xx --history-item-type StateUpdate \
  --query 'AlarmHistoryItems[].[Timestamp,HistorySummary]' --output text
```

- **Expected result:**
  - `describe-alarms` lists three alarms: `orders-dev-deploy-5xx` (2.6), `orders-dev-5xx` (`OK`, or `INSUFFICIENT_DATA` for its first minutes), `orders-dev-no-healthy-targets` (`INSUFFICIENT_DATA` while it warms up, then `OK`);
  - within a minute or two of `set-alarm-state`, an email with the subject `ALARM: "orders-dev-5xx" in US East (N. Virginia)`, and about a minute later an `OK: "orders-dev-5xx" …` email;
  - the history shows `Alarm updated from OK to ALARM` and `Alarm updated from ALARM to OK`.
- **Verification command:**

```bash
aws cloudwatch describe-alarms --alarm-names orders-dev-5xx orders-dev-no-healthy-targets \
  --query 'MetricAlarms[].[AlarmName,StateValue,length(AlarmActions),length(OKActions)]' --output text
# expect: both alarms, state OK (wait out the warm-up), 1, 1
```

- **Teardown command:** continue to Lab 3, or `./scripts/teardown.sh dev`.
- **Cost note:** the alarms cost USD 0.40/month together, by the hour (< USD 0.01 for this module).

### Lab 3 — One dashboard, and the runbook

- **Region:** `us-east-1`.
- **Task:** add the dashboard, update the runbook with what to do when each alarm fires, and get all of it onto `main` through a pull request.

**1. The dashboard.** Copy the last resource, `aws_cloudwatch_dashboard.this`, from the reference `main.tf`, and the `dashboard_name` outputs (module and `envs/dev`). The body is `jsonencode({ … })`: Terraform turns the HCL into the JSON CloudWatch expects. Each widget has a `type` (`alarm`, `metric` or `log`), a position (`x`, `y`, `width`, `height`, on a 24-column grid) and `properties`.

```bash
terraform fmt -recursive infra
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"
ALB="$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)"
```

In a second terminal, start traffic for 15 minutes: `./scripts/traffic.sh "http://$ALB" 900`

**2. Read it** (UI as of 2026-12-15, from AWS's docs, not click-checked): **CloudWatch** → **Dashboards** → **`orders-dev`**. After 5–10 minutes of traffic, answer from the page only:
- How many requests a minute is dev getting? Any 5xx, and from whom?
- What's the p95 response time, compared with the SLO line?
- Which target group are users on right now? (One line is at 1; the other has no data.)

**3. The runbook.** Copy `docs/runbook.md` and `docs/incidents/TEMPLATE.md` from the reference solution. Read the new **Alarms** section: the three questions, and one section per alarm. You'll follow it in Lab 4.

**4. Pull request.** Everything is already applied (you applied it as admin); CI's plan should show **no changes** to monitoring.

```bash
git add infra .github scripts docs && git commit -m "Monitoring: alerts topic, two alarms, dashboard, runbook" && git push -u origin feature/monitoring
```

Open the pull request. Read the **terraform** job's plan in the run summary: **No changes.** `tf_plan.sh` plans with the image dev runs now, and everything else in the PR is already applied. Merge when green. Dev is up, so the **Deploy** run rolls out the merge's image: approve it as in 2.6 (`./scripts/approve.sh dev continue`).

- **Expected result:**
  - `apply` adds 1 resource (`module.monitoring.aws_cloudwatch_dashboard.this`);
  - the dashboard shows the alarms (both `OK`), about 60 requests a minute, no 5xx, p95 a few milliseconds (far below the 0.3 line), one target group at 1 healthy task, and an empty error table;
  - the PR's plan shows `No changes.`; the Deploy run is green after your approval.
- **Verification command:**

```bash
aws cloudwatch get-dashboard --dashboard-name orders-dev --query 'DashboardBody' --output text \
  | python3 -c 'import json,sys; print([w["type"] for w in json.load(sys.stdin)["widgets"]])'
# expect: ['alarm', 'metric', 'metric', 'metric', 'log']
git switch main && git pull && ./scripts/tf_plan.sh dev >/dev/null 2>&1; echo "plan exit: $?"   # expect: plan exit: 0
```

- **Teardown command:** continue to Lab 4, or `./scripts/teardown.sh dev`.
- **Cost note:** the dashboard ≈ USD 0.004/hour (USD 3/month). One deployment ≈ USD 0.005 of green task. Close the dashboard tab when you're done: each refresh runs its log query (a fraction of a cent, but it adds up if left open).

### Lab 4 — Incident drill and write-up

- **Region:** `us-east-1`.
- **Task:** something will break dev the way a real person might, by hand. You don't know what. Answer the alarm, restore service, find the cause, and write the incident report.

**1. Set up.** Dev up (Lab 3), alarms `OK`, `TF_VAR_alert_email` set, the runbook open. Start traffic in a second terminal for 40 minutes, and leave it running:

```bash
./scripts/traffic.sh "http://$ALB" 2400
```

Open a notes file and write down times (UTC: `date -u +%H:%M`) as you go: you need them for the timeline.

**2. Start the incident:**

```bash
bash ~/aws-devops-course/phases/phase-2/08-alarms-dashboards-incidents/labs/incident-sg-rule/break.sh
```

Don't read the script. It prints the time it ran: that's when the incident started.

**3. Answer it,** using **only** the runbook (`docs/runbook.md`, section **Alarms**) and the dashboard. Rules for the drill:
- restore service with a change that **stays**: through Terraform, not the console;
- every step you take goes in your notes, with the time and what it showed.

**4. Write it up.** When both alarms are back to `OK`:

```bash
git switch -c incident/2-8-drill
cp docs/incidents/TEMPLATE.md "docs/incidents/$(date -u +%F)-drill.md"
aws cloudwatch describe-alarm-history --alarm-name orders-dev-no-healthy-targets --history-item-type StateUpdate \
  --query 'AlarmHistoryItems[].[Timestamp,HistorySummary]' --output text
aws cloudwatch describe-alarm-history --alarm-name orders-dev-5xx --history-item-type StateUpdate \
  --query 'AlarmHistoryItems[].[Timestamp,HistorySummary]' --output text
```

Fill in every section: summary, impact, timeline, time to detect and time to fix, root cause (blameless), what went well, and at least two actions. Open a pull request, and merge it when CI is green (dev is up: approve its Deploy run as in Lab 3).

- **Expected result:**
  - within 3–6 minutes of `break.sh`: an `ALARM` email for `orders-dev-no-healthy-targets`. Usually one for `orders-dev-5xx` too; the walkthrough explains why it can come late, or not at all;
  - `traffic.sh` prints nothing until it ends (it's counting);
  - the runbook leads you to a cause and a fix in about 15–30 minutes;
  - a few minutes after your fix, `OK` emails (a new task needs 3 passing health checks, 30 s apart, before it counts as healthy); when `traffic.sh` ends, its counts include `200` and also failures;
  - `000` = curl gave up after 5 s; `503`/`504` = the load balancer answered for the app;
  - your report has a timeline with at least 6 rows, both times, a root cause that names no person, and actions that would have stopped or caught it sooner.
- **Verification command:**

```bash
./scripts/tf_plan.sh dev >/dev/null 2>&1; echo "plan exit: $?"     # expect: plan exit: 0 (AWS matches the code again)
aws cloudwatch describe-alarms --alarm-names orders-dev-5xx orders-dev-no-healthy-targets \
  --query 'MetricAlarms[].StateValue' --output text                  # expect: OK OK
ls docs/incidents/                                                   # expect: TEMPLATE.md and your report
```

- **Teardown command:** continue to the debugging lab, or `./scripts/teardown.sh dev`.
- **Cost note:** no new resources. During the outage ECS keeps replacing the failing task (same count, so no extra cost to speak of); one more deployment for the merge (≈ USD 0.005).

The walkthrough and an example report are in `solutions/incident-drill.md`. Read them **after** you've written yours.

## 7. Debugging lab

- **Region:** `us-east-1`.
- **Scenario:** a teammate tidied up the monitoring module: one of the two lines on the "healthy tasks" graph was always flat, so they simplified the alarm to "watch the one that matters". It went through review and was applied. Since then, the alarm email keeps saying nobody can serve users.
- **How to create the broken state:** with dev up, no deployment in progress, `traffic.sh` running, and the "every new terminal" lines done, from your repo root:

```bash
git switch main && git pull && git switch -c debug/false-alarm
bash ~/aws-devops-course/phases/phase-2/08-alarms-dashboards-incidents/labs/debug-false-alarm/break.sh
```

- **Symptom you will see:** within about 5 minutes, an `ALARM: "orders-dev-no-healthy-targets"` email. But `traffic.sh` keeps getting `200`s, `curl "http://$ALB/health"` answers `{"status":"ok"}`, and `orders-dev-5xx` stays `OK`.
- **Your task:**
  1. Are users affected? Prove it with two different sources.
  2. Which target group are users on? Which target group(s) is the alarm watching? Show both from the CLI.
  3. Find the change in the code that did this.
  4. Fix it so that it **stays** fixed after the next release. Why is "point the alarm at the target group users are on" not a fix?
  5. Write one sentence: what was wrong, and which output proved it.
- **Done when:**

```bash
aws cloudwatch describe-alarms --alarm-names orders-dev-no-healthy-targets --query 'MetricAlarms[0].StateValue' --output text   # expect: OK (a few minutes after the fix)
./scripts/tf_plan.sh dev >/dev/null 2>&1; echo "plan exit: $?"     # expect: plan exit: 0
git diff main --stat -- infra                                      # expect: nothing (your fix restored the original line)
```

- **Teardown:** `git switch main && git branch -D debug/false-alarm`, then section 9, even if you haven't solved it.

The diagnosis and model explanation are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. Why does an alarm publish to an SNS topic instead of emailing you directly? What would you change to also alert a second person?
2. `orders-dev-5xx` adds `HTTPCode_Target_5XX_Count` and `HTTPCode_ELB_5XX_Count`; 2.6's deploy alarm uses only the first. Why does each one use what it uses?
3. Why does `orders-dev-no-healthy-targets` add up `HealthyHostCount` from **both** target groups? What happens after the next release if it watches only `orders-dev-tg`?
4. Why is missing data `notBreaching` for the 5xx alarm but `breaching` for the healthy-tasks alarm?
5. What does `datapoints_to_alarm = 2` of 3 protect you from, and what does it cost you?
6. Give the command that proves alarm emails reach you, without breaking anything.
7. In the drill: which three outputs pointed you to the cause? Why fix it with `terraform apply` rather than by re-adding the rule in the console?
8. Rewrite "Sam deleted the security group rule and broke dev" as a blameless root cause, and name one action that would have caught it sooner.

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

`teardown.sh` doesn't need `TF_VAR_alert_email` (it uses a placeholder for `destroy`). Don't merge to `main` while it runs: wait for `exit: 0`.

**Confirm nothing is left:**

```bash
python3 scripts/check_tags.py dev; echo "exit: $?"                                                  # expect: … nothing tagged env=dev left …, exit: 0
./scripts/env_is_up.sh dev                                                                          # expect: up=false
aws cloudwatch describe-alarms --alarm-names orders-dev-5xx orders-dev-no-healthy-targets orders-dev-deploy-5xx \
  --query 'length(MetricAlarms)' --output text                                                       # expect: 0 (all three alarms)
aws cloudwatch list-dashboards --dashboard-name-prefix orders-dev \
  --query "length(DashboardEntries[?DashboardName=='orders-dev'])" --output text                     # expect: 0
aws sns list-topics --query "length(Topics[?ends_with(TopicArn, ':orders-dev-alerts')])" --output text   # expect: 0
aws sns list-subscriptions --query "length(Subscriptions[?ends_with(TopicArn, ':orders-dev-alerts')])" --output text   # expect: 0 (deleting a topic deletes its subscriptions, even unconfirmed ones)
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/dev/" | grep -c tflock                           # expect: 0
```

Deleting a topic deletes its subscriptions: https://docs.aws.amazon.com/sns/latest/dg/sns-delete-subscription-topic.html

**Kept on purpose:** the 4 read actions on `gha-deploy` and `gha-plan` (free), the `ALERT_EMAIL` secret (free), the runbook and your incident report. Next time you bring dev up, AWS emails you a new confirmation link: the subscription is recreated with the topic.

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-12-15. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** `us-east-1`.
- **Versions:** AWS CLI 2.34.49 · Terraform 1.17.2 · `hashicorp/aws` 6.75.0 · Python 3.12.16 (`python:3.12.16-slim`) · `hashicorp/setup-terraform@v4` · `aws-actions/configure-aws-credentials@v6` · `aws-actions/amazon-ecr-login@v2` · `actions/checkout@v7` · runner `ubuntu-24.04`.
- **Notes (author dry run, not a verification):** `terraform fmt` and `terraform validate` pass on `infra/envs/dev` (network, ecs-service, monitoring) with Terraform 1.17.2 and `hashicorp/aws` 6.75.0. A mock-provider `terraform test` of the monitoring module checked the names, that the healthy-tasks alarm uses both target groups, the dashboard's widget order, and that a malformed `alert_email` is rejected. Both `break.sh` scripts ran against moto 5 with fake credentials: the security group rule was revoked (and a second run refused), and the debugging script picked the idle target group either way round and rewrote only the `target_groups` line. **Not run against real AWS or GitHub:** the email confirmation and alarm emails, alarm timings (warm-up, 2 of 3, the drill's time to alarm; whether `orders-dev-5xx` fires in the drill), the dashboard rendering, the CI runs with `ALERT_EMAIL`, and the dashboard and SNS email prices (pricing pages, to re-confirm).
