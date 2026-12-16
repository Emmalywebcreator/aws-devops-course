# Phase 2 exit contract

**What this is:** the exact repo layout, names, inputs and outputs that **Phase 3 relies on**. Phase 3 modules were written against this contract before Phase 2 was rewritten (decision 2026-11-17). When Phase 2 modules 2.1–2.9 are rewritten (MAPPING.md), they **must** produce everything below — or this file and the Phase 3 modules that depend on it must be updated in the same change.

**Status:** draft 2026-11-17. Derived from MAPPING.md (decisions M-1…M-8, approved 2026-11-17) and the legacy Months 1–4 design.

## 1. One repo

The learner's GitHub repo **`aws-devops-platform`**, created in Phase 1.1 and extended by every module. Phase 3 adds to it; it never forks it.

```
aws-devops-platform/
├── app/
│   ├── main.py               # FastAPI app — see §3
│   └── requirements.txt      # what the app needs to RUN: every dependency (incl. transitive) pinned with ==
├── requirements-dev.txt      # -r app/requirements.txt + test tools (pytest, httpx2), pinned (from 1.1)
├── README.md
├── tests/                    # pytest
├── Dockerfile                # FROM python:3.12.16-slim (exact), non-root, listens on 8000
├── compose.yaml
├── .github/workflows/
│   ├── ci.yml                # on pull_request: pytest + docker build
│   ├── deploy.yml            # on push to main: build → push ECR sha tag → deploy dev (terraform apply, only if dev is up; 2.3)
│   ├── release.yml           # Run workflow on main, input vX.Y.Z: retag main's sha image (no rebuild) + git tag (2.5)
│   └── terraform.yml         # on pull_request (infra paths): fmt, validate, plan dev as gha-plan; daily + on demand: drift check (2.4)
├── infra/
│   ├── bootstrap/            # long-lived, see §2 — NOT destroyed by Phase 2 teardown
│   ├── modules/
│   │   ├── network/
│   │   ├── ecs-service/
│   │   └── monitoring/
│   └── envs/
│       └── dev/              # the only environment in Phases 1–2 (M-3)
├── scripts/
│   ├── teardown.sh           # ./scripts/teardown.sh <env>  — destroys envs/<env>, then verifies
│   ├── check_tags.py         # lists tagged resources still present; exit 1 if any
│   ├── sli.sh                # <env> [minutes]: availability + latency SLIs for /orders from Logs Insights vs docs/slo.md (2.7)
│   ├── traffic.sh            # <base-url> <seconds>: ~1 req/s to /orders with X-Request-Id (2.7)
│   ├── approve.sh            # <env> continue|rollback: answer a paused blue/green deployment (2.6; AWS CLI ≥ 2.34.49)
│   ├── verify_deploy.sh      # <env> <tag>: wait for stable, exit 0 only if <tag> is running (2.3)
│   ├── env_is_up.sh          # <env>: prints up=true|false; exit 1 on unexpected errors (2.4)
│   └── tf_plan.sh            # <env>: plan against live state + live image tag; exit 0/2/1 like -detailed-exitcode (2.4)
└── docs/
    ├── runbook.md            # release, approve, roll back, alarms (2.6, 2.8)
    ├── slo.md                # availability 99.5%, latency 95% ≤ 300 ms (2.7)
    ├── incidents/            # TEMPLATE.md + the 2.8 drill report
    ├── adr/                  # 0001–0005: no NAT, single dev, ECS blue/green, OIDC, S3 state + local bootstrap state (2.9)
    ├── cost.md               # real Phase 2 cost from Cost Explorer, by phase/env tag (2.9)
    ├── phase-2-summary.md    # one-page system summary (2.9)
    └── phase-2-evidence.md   # Phase 2 gate evidence (2.9)
```

README.md has a **Rebuild from scratch** section, proven by a clean-room rebuild (2.9).

**Account state after 2.9:** the user-defined tag keys `course`, `phase` and `env` are **active cost allocation tags** (backfilled to the start of Phase 2), so Phase 3 cost reports can group by `env` without a 24-hour wait. Bootstrap's Terraform state is still a **local file** in the learner's usual clone (ADR 0005); Phase 3 must not assume it's in S3.

## 2. Long-lived bootstrap (`infra/bootstrap/`, local or S3 state)

Created in Phase 1.4 (ECR repository) and 1.5 (OIDC provider, `gha-deploy` role) / 2.2 (state bucket) and kept through Phase 3 because it's cheap and everything depends on it.

| Resource | Name | Notes |
|---|---|---|
| ECR repository | `aws-devops-platform` | `image_tag_mutability = "IMMUTABLE"` (from 2.5); lifecycle keeps last 10 images |
| IAM OIDC provider | `token.actions.githubusercontent.com` | |
| IAM role (CI) | `gha-deploy` | trust limited to the learner's repo, **`…:ref:refs/heads/main` only** (immutable subject `repo:OWNER@OWNER-ID/REPO@REPO-ID:…`, repos created after 15 July 2026). Permissions: ECR push (1.5) + inline `deploy-dev` (2.3): read for refresh, register/deregister task definitions, `ecs:UpdateService` on `orders-dev/orders-api`, `iam:PassRole` on the two `orders-dev` task roles to `ecs-tasks.amazonaws.com`, read/write dev's state and lock. It cannot create or change infrastructure. Secret: `AWS_DEPLOY_ROLE_ARN`. |
| IAM role (CI, read-only) | `gha-plan` | *(2.4; revised 2026-12-13: replaces the earlier plan to add `:pull_request` to `gha-deploy`, which would have let unreviewed branches push images.)* Trusts `…:pull_request` **and** `…:ref:refs/heads/main` (scheduled drift check). Inline `plan-dev`: the shared `terraform_read_actions` list, `s3:GetObject` on dev's state, Get/Put/Delete on dev's `.tflock` only. Phase 3 PR jobs (3.1 matrix, 3.2 `policy`) use this role via `AWS_PLAN_ROLE_ARN`, extending state/lock read to each new `envs/*` key. |
| S3 bucket (Terraform state) | `tfstate-<account-id>-<region>` | versioned, encrypted, public access blocked; backend uses `use_lockfile = true`; **lifecycle rule expires noncurrent object versions after 30 days** |

Ongoing cost (`us-east-1`, author's figures as of 2026-11-17, not yet checked against https://aws.amazon.com/ecr/pricing/ and https://aws.amazon.com/s3/pricing/): ECR storage USD 0.10/GB-month × (≈ 150 MB image × 10 kept ≈ 1.5 GB) ≈ **USD 0.15/month**; S3 state (a few MB, versions expire after 30 days) < **USD 0.01/month**. Phase 3 assumes these exist.

## 3. The app

| Item | Contract |
|---|---|
| Port | `8000` |
| Python | 3.12.16 (Docker `python:3.12.16-slim`; CI `actions/setup-python` `python-version: "3.12.16"`). Local development in 1.1 uses the learner's Python 3.12.3; same minor version, so the same pinned packages install. |
| Endpoints | `GET /health` → `200 {"status":"ok"}` · `GET /orders` · `POST /orders` · `GET /version` → `{"version": "<APP_VERSION>"}` |
| Env vars | `APP_VERSION` · `LOG_LEVEL` (default `INFO`) · `FAIL_HEALTH` (`1` → `/health` returns 503) · `SLOW_MS` (adds latency to `/orders`) · `ERROR_RATE` (`0.0`–`1.0`: fraction of `/orders` requests that return 500; default `0`) · `ORDERS_API_KEY` (optional; if set, `POST /orders` requires header `x-api-key`) |
| Logs | one JSON object per line on stdout with keys `ts`, `level`, `msg`, `request_id`, `method`, `path`, `status`, `latency_ms` |
| Image tags | `sha-<first 12 chars of git SHA>`; never `latest` |

> **New vs legacy:** `ERROR_RATE`, `GET /version` and `ORDERS_API_KEY` are required by Phase 3 (3.2 secrets, 3.3 SLO drills, 3.4/3.5 version checks). **`GET /version` and `APP_VERSION` are built in Phase 1.1** (decision M-8a, MAPPING.md); Phase 2.6 (failure flags) adds `ERROR_RATE` and `ORDERS_API_KEY`.

## 4. Terraform

| Item | Contract |
|---|---|
| Terraform CLI | **1.17.2** (exact, in `setup-terraform` `terraform_version` and local install); `required_version = "~> 1.17.0"` |
| AWS provider | `~> 6.73` with `.terraform.lock.hcl` committed (6.73.0 when this contract was drafted; 1.4's reference lock file pins 6.75.0, 2026-12-12) |
| Region | `var.region`, default `us-east-1` |
| Default tags | `course = "aws-devops-platform"`, `phase = "<n>"`, `env = var.env`, `managed_by = "terraform"` |
| Backend key | `envs/<env>/terraform.tfstate` in the bootstrap state bucket |

### `modules/network`
Inputs: `env`, `cidr_block` (default `10.0.0.0/16`). Creates VPC, IGW, **two public subnets in two AZs**, public route table. **No NAT Gateway** (legacy no-NAT design; tasks get public IPs, protected by security groups).
Outputs: `vpc_id`, `public_subnet_ids`.

### `modules/ecs-service`
Inputs: `env`, `image_uri`, `desired_count` (default 1), `cpu` (default 256), `memory` (default 512), `container_env` (map(string), default `{}`), **`container_secrets`** (map(string) of env-var name → Secrets Manager ARN, default `{}`), `vpc_id`, `public_subnet_ids`.
The task execution role is granted `secretsmanager:GetSecretValue` on **exactly** the ARNs in `container_secrets` (none if empty).
**Deployment circuit breaker:** `enable = true, rollback = true` (from 2.3). **Blue/green (from 2.6):** `deployment_configuration.strategy = "BLUE_GREEN"`, bake 5 min, a `PAUSE` hook at `POST_TEST_TRAFFIC_SHIFT` (timeout 15 min → `ROLLBACK`; input `require_approval`, default `true`), deployment alarm `orders-<env>-deploy-5xx` with rollback, second target group `orders-<env>-tg-alt`, test listener `:8080`, infrastructure role `orders-<env>-ecs-infra`. Bringing an env up now ends with `./scripts/approve.sh <env> continue`. `gha-deploy` has `iam:PassRole` on the infrastructure role (to `ecs.amazonaws.com`). **Deployment controller: `ECS`** (rolling updates in 2.3; **ECS-native blue/green** in 2.6 — closes decision D11). Phase 3 relies on this: `aws ecs update-service --task-definition …` and Terraform task-definition changes must work, which they don't under the CodeDeploy controller.
Creates: cluster `orders-<env>`, service `orders-api`, task family `orders-<env>`, ALB `orders-<env>-alb` (HTTP :80 default; HTTPS optional per M-5), target group `orders-<env>-tg` health-checking `/health`, security groups, log group `/ecs/orders-<env>`, task execution role `orders-<env>-task-exec`, task role `orders-<env>-task`.
Outputs: `alb_dns_name`, `alb_arn_suffix`, `target_group_arn_suffix`, `cluster_name`, `service_name`, `task_exec_role_name`, `task_role_name`, `log_group_name`; from 2.6 also `alternate_target_group_arn_suffix`, `test_url`. **Note for 2.8:** traffic alternates between the two target groups, so a per-target-group alarm must cover both.

### `modules/monitoring`
*(Built in 2.8, 2026-12-15: inputs extended for blue/green and the dashboard's log table.)*
Inputs: `env`, `alb_arn_suffix`, `target_group_arn_suffix`, `alternate_target_group_arn_suffix`, `log_group_name`, `alert_email` (sensitive; must look like an email address).
Creates: SNS topic `orders-<env>-alerts` (+ email subscription, confirmed by a person), **two** alarms, both with alarm and OK actions to the topic: `orders-<env>-5xx` (metric math: Target 5xx + ELB 5xx ≥ 5/min, 2 of 3 minutes) and `orders-<env>-no-healthy-targets` (metric math: `HealthyHostCount` summed over **both** target groups < 1, 2 of 3 minutes, missing data breaching, 10-minute warm-up); one dashboard `orders-<env>` (alarms, requests + 5xx, p95 latency, healthy tasks per target group, latest `ERROR` log lines). Dashboards can't be tagged: `teardown.sh` checks it by name.
Outputs: `alerts_topic_arn`, `alarm_names`, `dashboard_name`.

### `envs/dev`
Calls the three modules with `env = "dev"`. Variables `image_tag` (required) and **`alert_email`** (required, sensitive, from 2.8): set locally as `TF_VAR_alert_email`, in CI from the repository secret **`ALERT_EMAIL`** (`TF_VAR_alert_email` at job level in `deploy.yml`'s `deploy` job and `terraform.yml`'s `plan` and `drift` jobs). `tf_plan.sh` exits 1 if it's unset; `teardown.sh` uses a placeholder. The shared `terraform_read_actions` list gains `cloudwatch:GetDashboard`, `sns:GetTopicAttributes`, `sns:ListTagsForResource`, `sns:GetSubscriptionAttributes` (2.8). Outputs re-export all module outputs above **plus `image_tag`** (the tag currently deployed).

## 5. Bring-up and teardown commands Phase 3 uses

```bash
export AWS_REGION=us-east-1
IMAGE_TAG="sha-$(git rev-parse --short=12 HEAD)"     # an image that exists in ECR
terraform -chdir=infra/envs/dev init
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"
curl -fsS "http://$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)/health"   # {"status":"ok"}

./scripts/teardown.sh dev       # destroy + check_tags.py; exit 0 only when nothing tagged env=dev remains
                                # (except ECS resources already INACTIVE / DELETE_IN_PROGRESS / gone: they cost nothing;
                                #  a DRAINING service counts; any failed check exits 2 — rule set in 2.2)
```

## 6. Cost baseline Phase 3 assumes for one running env

Region `us-east-1`, on-demand, author's figures as of 2026-11-17, **not yet checked** against https://aws.amazon.com/elasticloadbalancing/pricing/, https://aws.amazon.com/fargate/pricing/, https://aws.amazon.com/vpc/pricing/, https://aws.amazon.com/cloudwatch/pricing/.

| Item | Unit price (assumption) | Per hour |
|---|---|---|
| ALB | USD 0.0225/h + ≈ USD 0.008/h LCU at lab traffic | 0.0225–0.0305 |
| Fargate task 0.25 vCPU / 0.5 GB | USD 0.04048/vCPU-h, USD 0.004445/GB-h | 0.0123 |
| 3 public IPv4 (2 ALB, 1 task) | USD 0.005/h each | 0.015 |
| **Running env** | | **≈ USD 0.050–0.058/h → USD 1.20–1.39/day** |
| Monitoring module: 1 dashboard + 2 alarms (4 alarm metrics: each alarm sums two) | dashboard USD 3/month, prorated by the hour (first 3 free; pricing-page figure, to re-confirm); alarm metric USD 0.10/month (first 10 free; AWS price list 2026-12-15) | with free tier: 0 · without: USD 3.40/month ≈ **USD 0.11/day** |
| CloudWatch Logs ingestion | USD 0.50/GB (first 5 GB/month free) | lab traffic: < 10 MB/day ≈ 0 |

Phase 3 modules use **USD 0.055/h (USD 1.32/day)** as the per-env figure (the top of the range above, as headroom; Phase 2 modules use ≈ USD 0.050/h. 2.8's skip-teardown USD 1.32/day is 0.050/h plus its alarms and dashboard, not this figure) and add the monitoring line when they state "no free tier".
