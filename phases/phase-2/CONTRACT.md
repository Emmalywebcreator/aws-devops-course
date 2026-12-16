# Phase 2 exit contract

**What this is:** the exact repo layout, names, inputs and outputs that **Phase 3 relies on**. Phase 3 modules were written against this contract before Phase 2 was rewritten (decision 2026-11-17). When Phase 2 modules 2.1–2.9 are rewritten (MAPPING.md), they **must** produce everything below — or this file and the Phase 3 modules that depend on it must be updated in the same change.

**Status:** reconciled 2026-12-16 (session 22) against what modules 1.1–2.9 actually build (their reference solutions, overlaid in order). Originally drafted 2026-11-17 from MAPPING.md (decisions M-1…M-8) and the legacy Months 1–4 design. What changed, and what Phase 3 must do about it: §7.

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
│   ├── ci.yml                # on pull_request and push to main: pytest + docker build + smoke test (1.3)
│   ├── deploy.yml            # on push to main: build → push ECR sha tag → deploy dev (terraform apply, only if dev is up; 2.3)
│   ├── release.yml           # Run workflow on main, input vX.Y.Z: retag main's sha image (no rebuild) + git tag (2.5)
│   └── terraform.yml         # on pull_request (infra/**, tf_plan.sh, env_is_up.sh, itself): fmt, validate, plan dev as gha-plan; daily 06:17 UTC + on demand: drift check (2.4)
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

## 2. Long-lived bootstrap (`infra/bootstrap/`, **local** state)

Created in Phase 1.4 (ECR repository) and 1.5 (OIDC provider, `gha-deploy` role) / 2.2 (state bucket) / 2.4 (`gha-plan`) and kept through Phase 3 because it's cheap and everything depends on it. Its state is `infra/bootstrap/terraform.tfstate` in the learner's usual clone (not in Git, not in S3: ADR 0005); the learner applies it by hand, CI never does. Every resource is tagged `course = "aws-devops-platform"`, `phase = "1"`, `managed_by = "terraform"` (no `env` tag).

| Resource | Name | Notes |
|---|---|---|
| ECR repository | `aws-devops-platform` | `image_tag_mutability = "IMMUTABLE"` (from 2.5). Lifecycle (2.5): keep the 30 newest `v*` release images, the 10 newest `sha-*` builds (a released build is protected by the first rule), and delete untagged images 7 days after push |
| IAM OIDC provider | `token.actions.githubusercontent.com` | |
| IAM role (CI) | `gha-deploy` | trust limited to the learner's repo, **`…:ref:refs/heads/main` only** (immutable subject `repo:OWNER@OWNER-ID/REPO@REPO-ID:…`, repos created after 15 July 2026). Permissions: ECR push (1.5) + inline `deploy-dev` (2.3, extended in 2.6 and 2.8): the shared `terraform_read_actions` list for refresh, register/deregister task definitions, `ecs:UpdateService` on `orders-dev/orders-api` only, `iam:PassRole` on the two `orders-dev` task roles to `ecs-tasks.amazonaws.com` and on `orders-dev-ecs-infra` to `ecs.amazonaws.com`, read/write dev's state and lock. It cannot create or delete infrastructure (2.9's R6 proves it). **Everything is scoped to `orders-dev`:** a new env needs its own statements. Secret: `AWS_DEPLOY_ROLE_ARN`. |
| IAM role (CI, read-only) | `gha-plan` | *(2.4; revised 2026-12-13: replaces the earlier plan to add `:pull_request` to `gha-deploy`, which would have let unreviewed branches push images.)* Trusts `…:pull_request` **and** `…:ref:refs/heads/main` (scheduled drift check). Inline `plan-dev`: the shared `terraform_read_actions` list, `s3:GetObject` on dev's state, Get/Put/Delete on dev's `.tflock` only. Phase 3 PR jobs (3.1 matrix, 3.2 `policy`) use this role via `AWS_PLAN_ROLE_ARN`, extending state/lock read to each new `envs/*` key. |
| S3 bucket (Terraform state) | `tfstate-<account-id>-<region>` | versioned, encrypted, public access blocked; backend uses `use_lockfile = true`; **lifecycle rule expires noncurrent object versions after 30 days** |

Ongoing cost (`us-east-1`, author's figures as of 2026-11-17, not yet checked against https://aws.amazon.com/ecr/pricing/ and https://aws.amazon.com/s3/pricing/): ECR storage USD 0.10/GB-month × (≈ 150 MB image × the 10 newest builds, plus any older released builds; a release is a second tag on a build, not a second copy ≈ 1.5–2.5 GB) ≈ **USD 0.15–0.25/month**; S3 state (a few MB, versions expire after 30 days) < **USD 0.01/month**. Phase 3 assumes these exist.

## 3. The app

| Item | Contract |
|---|---|
| Port | `8000` |
| Python | 3.12.16 (Docker `python:3.12.16-slim`; CI `actions/setup-python` `python-version: "3.12.16"`). Local development in 1.1 uses the learner's Python 3.12.3; same minor version, so the same pinned packages install. |
| Endpoints | `GET /health` → `200 {"status":"ok"}` · `GET /orders` · `POST /orders` · `GET /version` → `{"version": "<APP_VERSION>"}` |
| Env vars | `APP_VERSION` (default `local`; baked into the image at build time, 1.6) · `LOG_LEVEL` (default `INFO`) · `FAIL_HEALTH` (`1` → `/health` returns 503) · `SLOW_MS` (adds latency to `/orders`) · `ERROR_RATE` (`0.0`–`1.0`: fraction of `/orders` requests that return 500; default `0`). The three failure flags are read on every request and set through `envs/dev`'s `failure_flags` (2.6). **Not in Phase 2:** `ORDERS_API_KEY`, see below. |
| Logs | one JSON object per line on stdout with keys `ts`, `level`, `msg`, `request_id`, `method`, `path`, `status`, `latency_ms` (2.7). `request_id` is the incoming `X-Request-Id` header, or a new one. `/health` requests log at `DEBUG`, so they don't appear at the default level. Log group `/ecs/orders-<env>`, retention 14 days. |
| Image tags | `sha-<first 12 chars of git SHA>`; never `latest` |

> **New vs legacy:** `ERROR_RATE` and `GET /version` are required by Phase 3 (3.3 SLO drills, 3.4/3.5 version checks). **`GET /version` and `APP_VERSION` are built in Phase 1.1** (decision M-8a, MAPPING.md); 2.6 adds `FAIL_HEALTH`, `SLOW_MS` and `ERROR_RATE`.
>
> **`ORDERS_API_KEY` moves to 3.2** (user decision 2026-12-16, session 22). No Phase 2 module builds it: 2.6 left it out because nothing in Phase 2 needs it. Module 3.2, which introduces the Secrets Manager secret, also adds the app change and its tests: if `ORDERS_API_KEY` is set, `POST /orders` requires a matching `x-api-key` header. The `ecs-service` side is already in place: `container_secrets` (§4).

## 4. Terraform

| Item | Contract |
|---|---|
| Terraform CLI | **1.17.2** (exact, in `setup-terraform` `terraform_version` and local install); `required_version = "~> 1.17.0"` |
| AWS provider | `~> 6.73` in every `versions.tf`, with `.terraform.lock.hcl` committed for `bootstrap` and `envs/dev`: both pin **6.75.0** at the end of Phase 2 |
| Region | `var.region`, default `us-east-1` |
| Default tags | `course = "aws-devops-platform"`, `phase = "<n>"` (`"2"` in `envs/dev`, `"1"` in bootstrap), `env = var.env` (envs only), `managed_by = "terraform"`. All are active cost allocation tags after 2.9. |
| Backend key | `envs/<env>/terraform.tfstate` in the bootstrap state bucket |

### `modules/network`
Inputs: `env`, `cidr_block` (default `10.0.0.0/16`). Creates VPC, IGW, **two public subnets in two AZs**, public route table. **No NAT Gateway** (legacy no-NAT design; tasks get public IPs, protected by security groups).
Outputs: `vpc_id`, `public_subnet_ids`.

### `modules/ecs-service`
Inputs: `env`, `image_uri`, `desired_count` (default 1), `cpu` (default 256), `memory` (default 512), `container_env` (map(string), default `{}`), **`container_secrets`** (map(string) of env-var name → Secrets Manager ARN, default `{}`), `vpc_id`, `public_subnet_ids`; from 2.6: `test_listener_port` (default 8080), `bake_time_minutes` (default 5), `require_approval` (default `true`), `approval_timeout_minutes` (default 15).
The task execution role is granted `secretsmanager:GetSecretValue` on **exactly** the ARNs in `container_secrets` (none if empty).
**Deployment circuit breaker:** `enable = true, rollback = true` (from 2.3). **Blue/green (from 2.6):** `deployment_configuration.strategy = "BLUE_GREEN"`, bake `bake_time_minutes`, a `PAUSE` hook at `POST_TEST_TRAFFIC_SHIFT` (timeout `approval_timeout_minutes` → **`ROLLBACK`**; only when `require_approval = true`), deployment alarm `orders-<env>-deploy-5xx` with rollback, second target group `orders-<env>-tg-alt`, test listener `:8080`, infrastructure role `orders-<env>-ecs-infra`. Bringing an env up now ends with `./scripts/approve.sh <env> continue`. `gha-deploy` has `iam:PassRole` on the infrastructure role (to `ecs.amazonaws.com`). **Deployment controller: `ECS`** (rolling updates in 2.3; **ECS-native blue/green** in 2.6 — closes decision D11). Phase 3 relies on this: `aws ecs update-service --task-definition …` and Terraform task-definition changes must work, which they don't under the CodeDeploy controller.
Creates: cluster `orders-<env>`, service `orders-api`, task family `orders-<env>`, ALB `orders-<env>-alb` (HTTP :80 default; HTTPS optional per M-5), target group `orders-<env>-tg` health-checking `/health`, security groups, log group `/ecs/orders-<env>`, task execution role `orders-<env>-task-exec`, task role `orders-<env>-task`.
Outputs: `alb_dns_name`, `alb_arn_suffix`, `target_group_arn_suffix`, `cluster_name`, `service_name`, `task_exec_role_name`, `task_role_name`, `log_group_name`; from 2.6 also `alternate_target_group_arn_suffix`, `test_url`. **Note for 2.8:** traffic alternates between the two target groups, so a per-target-group alarm must cover both.

### `modules/monitoring`
*(Built in 2.8, 2026-12-15: inputs extended for blue/green and the dashboard's log table.)*
Inputs: `env`, `alb_arn_suffix`, `target_group_arn_suffix`, `alternate_target_group_arn_suffix`, `log_group_name`, `alert_email` (sensitive; must look like an email address).
Creates: SNS topic `orders-<env>-alerts` (+ email subscription, confirmed by a person), **two** alarms, both with alarm and OK actions to the topic: `orders-<env>-5xx` (metric math: Target 5xx + ELB 5xx ≥ 5/min, 2 of 3 minutes) and `orders-<env>-no-healthy-targets` (metric math: `HealthyHostCount` summed over **both** target groups < 1, 2 of 3 minutes, missing data breaching, 10-minute warm-up); one dashboard `orders-<env>` (alarms, requests + 5xx, p95 latency, healthy tasks per target group, latest `ERROR` log lines). Dashboards can't be tagged: `teardown.sh` checks it by name.
Outputs: `alerts_topic_arn`, `alarm_names`, `dashboard_name`.

### `envs/dev`
Calls the three modules with `env = "dev"`. Optional variables: `region` (default `us-east-1`), `env` (default `dev`), `desired_count` (default 1), `failure_flags` (map, default `{}`: drills only, 2.6), `require_approval` (default `true`, passed to `ecs-service`). Required: `image_tag`, and **`alert_email`** (sensitive, no default, from 2.8): set locally as `TF_VAR_alert_email`, in CI from the repository secret **`ALERT_EMAIL`** (`TF_VAR_alert_email` at job level in `deploy.yml`'s `deploy` job and `terraform.yml`'s `plan` and `drift` jobs). `tf_plan.sh` exits 1 if it's unset; `teardown.sh` uses a placeholder. The shared `terraform_read_actions` list gains `cloudwatch:GetDashboard`, `sns:GetTopicAttributes`, `sns:ListTagsForResource`, `sns:GetSubscriptionAttributes` (2.8). Outputs re-export all module outputs above **plus `image_tag`** (the tag currently deployed).

## 5. Bring-up and teardown commands Phase 3 uses

Exactly what the README's **Rebuild from scratch** section does (2.9; reference: `phases/phase-2/09-phase-2-gate/solutions/aws-devops-platform/README.md`):

```bash
export AWS_PROFILE=<admin-profile> AWS_REGION=us-east-1
eval "$(aws configure export-credentials --profile "$AWS_PROFILE" --format env)"   # Terraform needs the credentials
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
export TF_VAR_alert_email=you@example.com                # REQUIRED on every plan/apply (2.8); no default
IMAGE_TAG="sha-$(git rev-parse HEAD | cut -c1-12)"       # an image that exists in ECR (every merge to main publishes one)

terraform -chdir=infra/envs/dev init -backend-config="bucket=tfstate-${ACCOUNT_ID}-us-east-1"   # the bucket isn't in the code
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"
./scripts/approve.sh dev continue                        # the first deployment PAUSES for a person (2.6); if it says
                                                         # "isn't waiting for approval (yet?)", wait a minute and repeat
./scripts/verify_deploy.sh dev "$IMAGE_TAG"              # verify: OK, <tag> is live (waits through the 5-minute bake)
curl -fsS "http://$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)/health"   # {"status":"ok"}
# AWS also emails a subscription confirmation to TF_VAR_alert_email: alarms reach nobody until it's clicked.

./scripts/teardown.sh dev       # rolls back a paused deployment, destroys envs/dev (no TF_VAR_alert_email needed),
                                # deletes INACTIVE task definitions, checks the dashboard by name, then check_tags.py:
                                # exit 0 only when nothing tagged env=dev remains in AWS_REGION
                                # (ECS resources already INACTIVE / DELETE_IN_PROGRESS / gone are ignored: they cost nothing;
                                #  a DRAINING service counts); 1 = something is left; 2 = couldn't check
```

**What Phase 3 must allow for:**

- **No approval within `approval_timeout_minutes` (15) means `ROLLBACK`.** A script or CI job that applies and walks away gets a rolled-back deployment. Non-interactive bring-ups either run `approve.sh <env> continue` or set `require_approval = false` for that env.
- **`check_tags.py` and `teardown.sh` look in one region** (`AWS_REGION`), and only at resources tagged `env=<env>`. 2.9's T4 loop is the all-region, untagged backstop.
- **Don't merge to `main` while bringing an env up or tearing it down:** `deploy.yml` applies to dev whenever `env_is_up.sh dev` says `up=true`.

## 6. Cost baseline Phase 3 assumes for one running env

Region `us-east-1`, on-demand, author's figures as of 2026-11-17, **not yet checked** against https://aws.amazon.com/elasticloadbalancing/pricing/, https://aws.amazon.com/fargate/pricing/, https://aws.amazon.com/vpc/pricing/, https://aws.amazon.com/cloudwatch/pricing/.

| Item | Unit price (assumption) | Per hour |
|---|---|---|
| ALB | USD 0.0225/h + ≈ USD 0.008/h LCU at lab traffic | 0.0225–0.0305 |
| Fargate task 0.25 vCPU / 0.5 GB | USD 0.04048/vCPU-h, USD 0.004445/GB-h | 0.0123 |
| 3 public IPv4 (2 ALB, 1 task) | USD 0.005/h each | 0.015 |
| **Running env** | | **≈ USD 0.050–0.058/h → USD 1.20–1.39/day** |
| Monitoring module: 1 dashboard + 2 alarms (4 alarm metrics: each alarm sums two), plus `ecs-service`'s deploy alarm (1 metric) | dashboard USD 3/month, prorated by the hour (first 3 free; pricing-page figure, to re-confirm); alarm metric USD 0.10/month (first 10 free; AWS price list 2026-12-15) | with free tier: 0 · without: USD 3.50/month ≈ **USD 0.12/day** |
| Green task during each blue/green deployment (2.6) | ≈ USD 0.017/h (task + its public IPv4) | ≈ USD 0.005 per deployment (≈ 15–20 min) |
| CloudWatch Logs ingestion | USD 0.50/GB (first 5 GB/month free) | lab traffic: < 10 MB/day ≈ 0 |

Phase 3 modules use **USD 0.055/h (USD 1.32/day)** as the per-env figure (the top of the range above, as headroom; Phase 2 modules use ≈ USD 0.050/h. 2.8's skip-teardown USD 1.32/day is 0.050/h plus its alarms and dashboard, not this figure) and add the monitoring line when they state "no free tier".

## 7. Reconciliation log (session 22, 2026-12-16)

**Method:** every module's reference solution (`phases/phase-1/*/solutions/aws-devops-platform/`, then `phases/phase-2/*/…`) was copied in module order onto one folder, giving the learner's repo at the end of Phase 2. Each claim above was checked against that folder. Phase 3 modules were then searched for the items that changed.

### What Phase 2 builds that the contract had wrong or missing (fixed above)

| § | Was | Now (what Phase 2 really builds) |
|---|---|---|
| 1 | `ci.yml` on pull requests only; `terraform.yml` "infra paths" | `ci.yml` also on push to `main`; `terraform.yml`'s exact paths and schedule |
| 2 | bootstrap "local or S3 state"; ECR lifecycle "last 10 images"; `gha-deploy` permissions from 2.3 only | bootstrap state is **local** (ADR 0005); ECR keeps 30 `v*`, 10 `sha-*`, untagged 7 days; `gha-deploy` as extended in 2.6/2.8, **scoped to `orders-dev`**; bootstrap tags `phase = "1"`, no `env` |
| 3 | `ORDERS_API_KEY` built in 2.6 | **not built in Phase 2**; moves to 3.2 (user decision 2026-12-16); logs: `X-Request-Id`, `/health` at DEBUG, retention 14 days |
| 4 | provider 6.73.0; `ecs-service` and `envs/dev` inputs incomplete | both lock files pin 6.75.0; `test_listener_port`, `bake_time_minutes`, `require_approval`, `approval_timeout_minutes`; dev's `region`, `env`, `desired_count`, `failure_flags`, `require_approval` |
| 5 | `init` without `-backend-config`; `apply` and done | the README's sequence: credentials, `TF_VAR_alert_email`, `init -backend-config`, `apply`, **`approve.sh continue`**, `verify_deploy.sh`, email confirmation; teardown's full behaviour |
| 6 | monitoring 4 alarm metrics | 5 (plus the deploy alarm); the green task during each deployment |

Matched as written: the repo layout and scripts, OIDC trust subjects (`gha-deploy` main only; `gha-plan` pull requests + main), state bucket settings, Dockerfile, endpoints, log keys, Python 3.12.16 in CI, Terraform 1.17.2, default tags, module outputs, `envs/dev` outputs including `image_tag`, `container_secrets` with exact-ARN `GetSecretValue`, `ECS` deployment controller with blue/green, the monitoring module.

### What Phase 3 must change (session 23, Phase 3 fix-up)

| # | Module | Problem against this contract | Fix to make |
|---|---|---|---|
| C1 | 3.2 | Relies on the app already enforcing `x-api-key` when `ORDERS_API_KEY` is set (§3); Phase 2 doesn't build it | Add the app change (`POST /orders` → `401` without a matching `x-api-key`; unchanged when unset) and its tests to 3.2, before the secret lab |
| C2 | 3.1 (plan matrix), 3.2 (`policy` job) | Pull-request jobs assume `AWS_DEPLOY_ROLE_ARN`; `gha-deploy` trusts only `main` (§2), so they fail at credentials | Use `AWS_PLAN_ROLE_ARN` (`gha-plan`), extending `plan-dev` to each new `envs/*` state key and lock, as §2 already says |
| C3 | 3.1, 3.2, 3.3, 3.5 (every `terraform -chdir=infra/envs/<env>` call) | `init` without `-backend-config`, no `TF_VAR_alert_email`, `apply` without approval (§5) | Use §5's sequence; in CI set `TF_VAR_alert_email` from `ALERT_EMAIL` and pass the bucket to `init` |
| C4 | 3.1 (staging/prod copied from dev) | `gha-deploy`/`gha-plan` statements, PassRole and state keys are scoped to `orders-dev` (§2); each env gets its own SNS subscription; approval pauses with `ROLLBACK` after 15 min | Add per-env statements in bootstrap; decide `require_approval` per env (e.g. `true` for prod, `false` for an automated staging promotion); state the extra subscription confirmations |
| C5 | 3.1 (prerequisites: AWS CLI 2.33.14) | `approve.sh` needs AWS CLI ≥ 2.34.49 (§1) | Raise the pin to 2.34.49 |
| C6 | 3.1 line "if your dev env predates the `image_tag` output" | `image_tag` is always there after 2.2 (§4) | Remove the conditional step |
| C7 | 3.3 (`gha-deploy` needs `cloudwatch:GetMetricData`) | `gha-deploy` is changed only by applying bootstrap by hand, from the usual clone (§2) | Say so, with the bootstrap file to edit and the `apply` |
| C8 | 3.1–3.5 cost lines | Per-env monitoring is now 5 alarm metrics + dashboard (§6); per-deployment green task | Update the per-env "no free tier" figure to ≈ USD 0.12/day for monitoring |
| C9 | 3.2, 3.3 (`infra/envs/dev/terraform.tfvars`) | Phase 2 has no `terraform.tfvars` in `envs/dev`, and `infra/.gitignore` doesn't ignore it | State that the module creates the file and whether it's committed (it holds no secrets; `alert_email` stays in `TF_VAR_alert_email`) |

**Status, session 23 (2026-12-16): C1–C9 done**, with one correction:

- **C7's fix was wrong.** The promotion gate runs on pull requests, so it can't use `gha-deploy` at all. 3.3 uses `gha-plan` and adds `cloudwatch:GetMetricData` to `plan-role.tf`.

The qa review found more, also fixed:

- **Dev's image tag.** 3.3, 3.4 and 3.5 read dev's tag from a `release.auto.tfvars` that dev never has. 3.3 now uses main's image; 3.4 and 3.5 use staging's release.
- **Promotion tags.** Promotions now pin a `v*` release (kept 30 deep), not a `sha-*` build (kept 10).
- **`tf_plan.sh`** plans an env's promotion file when it has one.
- **Drills and incidents under blue/green (3.3).** Each one approves its deployment and sends no traffic until the bake is over. The incident's `break.sh` approves its own hotfix.
- **3.3's OpenTelemetry pins** move to 1.46.1 / 0.67b1. FastAPI already pins `opentelemetry-api` 1.46.1, so the 1.45 line can't be installed next to it. `app/requirements.txt` now pins every transitive dependency too.
- **3.3's app change** ships before dev is brought up. Merging later would let Deploy apply `main`'s code over the branch's alarms.
- **The SLO module** is called with `env = var.env` in every env, with dev's lab windows set in `terraform.tfvars`.
- **`error_budget.py`** now uses the AWS CLI and looks up the load balancer by name.
- **The CI roles** may describe Secrets Manager secrets (3.2).
- **Tool requirement files** (`requirements-security.txt`, `ansible/requirements.txt`) are frozen with `pip freeze`.
- **3.5's ops hosts:** encrypted root disk, lock file committed, added to the validate loop.
- **Every Phase 3 module** gets the credentials-export line and the 2.34.49 / 6.75.0 pins.
- **A Phase 2 bug found by the second qa pass:** `scripts/approve.sh` (2.6, 2.7 and 2.8 reference solutions) called `continue-service-deployment` without `--service-deployment-arn`, which the ECS API requires. It now takes the waiting deployment's ARN and its hook in one query and passes both. 3.3's incident `break.sh` is fixed the same way.
