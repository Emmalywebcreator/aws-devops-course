# MAPPING.md — legacy weeks → Phase 1 / Phase 2 (Stage 4, step 1)

**Status:** **approved 2026-11-17** (decisions M-1…M-8). No Phase 1–2 content has been rewritten yet. Phase 3 is written against `phases/phase-2/CONTRACT.md`.
**Source:** `index.html` (Module 0 + Months 1–6, 28 weeks), section structure per AUDIT.md §3.
**Rules applied:** CLAUDE.md phase scope:
- Phase 1 = Docker, Git-based CI, IaC intro.
- Phase 2 = Terraform, ECS, blue/green + rollback, observability.
- Phase 3 = EKS, Ansible, DevSecOps, multi-env.

Phase 0 scope follows the 0.0–0.6 spec.

## Phase boundary decisions this table depends on

| # | Decision | Proposed | Why |
|---|---|---|---|
| M-1 | Where ECS first appears | **Phase 2** (moved out of Month 1 Week 3) | CLAUDE.md puts ECS in Phase 2. Phase 1 deploys stop at "image pushed to ECR". |
| M-2 | What "IaC intro" in Phase 1 is | **Terraform basics on small, cheap resources**: ECR repo + GitHub OIDC role, local state (ECR in 1.4, OIDC role in 1.5: revised 2026-12-12) | Phase 2 then adds remote state, modules and the ECS stack. One tool, two depths, no throwaway CloudFormation. |
| M-3 | Multi-env (dev/staging/prod, prod-as-plan) | **Phase 3** | CLAUDE.md. Phase 1–2 use **one environment** (`dev`) throughout. |
| M-4 | Approval gates (Month 3) | **Keep in Phase 2** as a manual approval before blue/green traffic shift in the single env. Prod-environment approvals → Phase 3. | Approval-before-shift is part of safe releases. Environment promotion is multi-env. |
| M-5 | HTTPS + custom domain (Month 2 Week 3) | **Phase 2, optional track.** The default path is HTTP on the ALB DNS name, with no domain purchase. | Resolves AUDIT B16 / D5. A domain is a money and card blocker. |
| M-6 | Docker install (legacy Lesson 0.6) | ~~Phase 1, module 1.2~~ → **Phase 0, module 0.1** (revised 2026-11-17, Session B — see B-3) | The Phase 0 spec uses containers in 0.1 (SSH lab) **and** 0.2 (network isolation labs, debugging lab, `docker network rm` teardown), so Docker must be installed before 0.2. |
| M-7 | AWS fundamentals duplicated in Month 1 §1.1–1.2 (IAM, VPC, regions) | **Strip from Phase 1–2.** Link back to Phase 0 module 0.5. | Phase 0.5 will teach IAM evaluation, VPC and CLI (planned — not yet written). |
| M-8 | Phase gates | New **1.6** and **2.9** gate modules, each with teardown verification + written explanations, mirroring the 0.6 gate | CLAUDE.md requires hard gates between phases. The legacy course has none. |
| M-8a | `GET /version` + `APP_VERSION` (decided 2026-11-17, Session A) | Built in **1.1** (was 2.6). 2.6 still adds `ERROR_RATE`; `ORDERS_API_KEY` moved to 3.2 (session 22, 2026-12-16). | Trivial to build with the app; every later phase uses it to prove which build is running (gates 1.6/2.9, Phase 3.4/3.5). `CONTRACT.md` §3 updated. |

## Week-by-week mapping

Legend: **→** where it goes · ⤴ moved to Phase 3 (to be logged in PROGRESS.md "moved to Phase 3" when the module is rewritten) · ✂ stripped from this module (a forward reference, or a duplicate of earlier material).

| Legacy week | Legacy content (§) | → New home | ⤴ Moved to Phase 3 | ✂ Stripped / changed |
|---|---|---|---|---|
| M0 W0–2 | Lessons 0.1–0.7 | Phase 0 (0.0–0.5), already re-specced. Lesson 0.1 WSL → **0.1** (B-2). Lesson 0.6 Docker install → **0.1** (B-3) | — | — |
| M1 W1 | §1.4 Design + build the FastAPI app locally, pytest | **1.1 The app: build and test locally** | — | ✂ "Month 2/3" mentions. Pin `fastapi`, `uvicorn`, `pytest`, `httpx2` to tested versions (written 2026-12-12: `httpx2` replaces `httpx`, which Starlette 1.x deprecates for `TestClient`). |
| M1 W2 | §1.5 Dockerfile, Compose, network drill | **1.2 Containers: Dockerfile and Compose** (install is in 0.1 — B-3) | — | ✂ `FAIL_HEALTH`, `SLOW_MS`, `ENABLE_ERROR_ENDPOINT` in `compose.yaml` and the "Month 3" healthcheck comment → introduced in **2.5** instead. `python:3.12-slim` → patch-pinned tag. |
| M1 W3 | §1.6 ECR + ECS + ALB + IAM by hand | **ECR part → 1.5.** **ECS/ALB by hand → 2.1** | — | Remove the "service keeps running through W4–5" pattern. Every lab tears down the same session. |
| M1 W4 | §1.7 GitHub Actions + OIDC | **CI (lint/test/build on PR) → 1.3.** **OIDC + push to ECR → 1.5.** **Deploy to ECS → 2.3** | — | `ubuntu-latest` → pinned runner image. Actions stay `@vN`. |
| M1 W5 | §1.8 Failure testing, rollback, teardown, `ecs_status.py` | **2.3 Continuous deployment + rollback basics** | — | ✂ `ecs_status.py` docstring's `orders-dev`, a Month 2 name. Add ARN lookups instead of `<ALB_ARN>` placeholders. CLI teardown for security groups. |
| M1 W6 | §1.9 Docs, evidence, review | **1.6 Phase 1 gate** (evidence + review) | — | Review answers → `/solutions/`, out of nav. |
| M2 W1 | §2.1–2.5 Why IaC, concepts, install, domain + remote state bucket | **Concepts + install → 1.4 IaC intro.** **Remote state bucket → 2.2** | — | Pin the Terraform CLI version (apt + `setup-terraform` `terraform_version`). Domain → optional track (M-5). |
| M2 W2 | §2.6 Global layer, modules, dev env | **2.2 Terraform for real: remote state, modules, network + ECS stack** | Separate env directories / `TFVARS_COMMON` → ⤴ multi-env | Single env only. ✂ "Month 3 sets ECR IMMUTABLE" / "see Month 4" comments. |
| M2 W3 | §2.7 HTTPS, staging, prod-as-plan, CI, drift | **Terraform CI (fmt/validate/plan on PR) + drift exercise → 2.4.** **HTTPS → deferred (2026-12-13, placement TBD)** | Staging, prod-as-plan, promotion → ⤴ multi-env | — |
| M2 W4 | §2.8 Cost, teardown, docs | Folded into **2.2** (teardown) and **2.9** (cost report, docs) | — | Replace prose teardown with commands + a `check_tags.py` confirmation. Activate cost-allocation tags here, not in Month 6. |
| M3 W1 | §3.1–3.3 Release flow design, blue/green choice | **2.5 Safe releases I: versioned, immutable artifacts** | — | Cite the AWS doc for "ECS-native blue/green recommended for new projects" (AUDIT §6). |
| M3 W2 | §3.4 Versioned artifacts, better tests | **2.5** | — | ECR `IMMUTABLE` is introduced here, in its own module. |
| M3 W3 | §3.5–3.6 Blue/green, approval gate, rollback, failure injection | **2.6 Safe releases II: blue/green, approval, automatic rollback** | Prod-environment approvals → ⤴ multi-env | Failure flags (`FAIL_HEALTH`…) are first introduced here (moved from 1.2). Cost note: doubled tasks during the shift. |
| M3 W4 | §3.7 Runbook, trade-offs, presentation | **Runbook → 2.6.** **Presentation → 2.9 gate** | — | ✂ "stretch goal after Month 6". |
| M4 W1 | §4.1–4.3 Concepts, reliability maths, what to watch | **2.7 Observability I: logs, metrics, SLOs** | — | — |
| M4 W2 | §4.4 Structured logs + metrics | **2.7** | — | — |
| M4 W3 | §4.5–4.6 Dashboards, alarms, SNS in Terraform; incident drill | **2.8 Observability II: alarms, dashboards, incident drill** | — | Add teardown (dashboards bill about USD 3/month each, even idle). Replace the Console flag-flip with a CLI/Terraform step. |
| M4 W4 | §4.7 Incident write-up, runbooks | **2.8** (write-up) + **2.9** gate (evidence) | — | — |
| M5 W1–W4 | §5.1–5.9 Threat model, identity/secrets, scanners + gates, Checkov, fail-a-gate demo | — | **All of Month 5 → ⤴ Phase 3 DevSecOps** | Not needed by Phase 1–2. OIDC (Phase 1) and least-privilege task roles (Phase 2) stay where they are. |
| M6 W1 | §6.2 Audit, decide (ADRs), design | **ADRs → 2.9 gate** (B-1) | Repo audit → ⤴ **3.6 Phase 3 capstone** | — |
| M6 W2 | §6.3 Clean-room rebuild | **Clean-room rebuild + teardown script → 2.9 gate** (single env) | Multi-env clean-room rebuild → ⤴ 3.6 | — |
| M6 W3 | §6.4 Harden, failure matrix, costs | — | **All → ⤴ 3.6** (hardening, failure matrix, full `cost_report.py`, EKS note) | — |
| M6 W4 | §6.5–6.6 Present, final review | — | **All → ⤴ 3.6** | — |

## Resulting Phase 1–2 module list (provisional)

| # | Module | Built from | Adds to the one repo |
|---|---|---|---|
| 1.1 | The app: build and test locally — **`orders-api`**, the same app first deployed in 0.6 | M1 W1 | `app/` (incl. `GET /health`, `GET /version`, `APP_VERSION` — M-8a), `tests/`, `requirements.txt` (pinned) |
| 1.2 | Containers: Dockerfile and Compose | M1 W2 (Docker already installed in 0.1 — B-3) | `Dockerfile`, `compose.yaml` |
| 1.3 | Continuous integration with GitHub Actions | M1 W4 (CI half) | `.github/workflows/ci.yml` |
| 1.4 | Infrastructure as Code intro (Terraform, local state) | M2 W1 concepts + **new** | `infra/bootstrap/` (ECR repo + lifecycle policy). *Revised 2026-12-12 (user decision): the OIDC provider + role move to 1.5, next to the workflow that uses them.* |
| 1.5 | CI publishes images to ECR via OIDC | M1 W3 (ECR) + M1 W4 (OIDC) | `infra/bootstrap/` OIDC provider + `gha-deploy` role (Terraform), `ci.yml` push job |
| 1.6 | Phase 1 gate | M1 W6 + **new** gate | `docs/phase-1-evidence.md` |
| 2.1 | ECS on Fargate by hand (CLI): task vs service, ALB | M1 W3 | `scripts/vpc-up.sh` / `vpc-down.sh` (from 0.5, no-NAT mode); ECS resources torn down same session |
| 2.2 | Terraform for real: remote state, modules, network + ECS | M2 W1–W2, W4 | `infra/` modules + `envs/dev` |
| 2.3 | Continuous deployment to ECS + rollback basics | M1 W4 (CD) + M1 W5 | `deploy.yml` (guarded `terraform apply` on dev), `infra/bootstrap/deploy-permissions.tf`, ECS circuit breaker, `scripts/verify_deploy.sh`. *Revised 2026-12-13 (user decisions): CI deploys through Terraform only when dev is up; rollback = circuit breaker only; `ecs_status.py` dropped.* |
| 2.4 | Terraform in CI + drift | M2 W3 | `terraform.yml` (fmt/validate + plan on PRs, daily drift), `infra/bootstrap/plan-role.tf` (`gha-plan`), `scripts/tf_plan.sh`, `scripts/env_is_up.sh`. *Revised 2026-12-13 (user decisions): HTTPS optional track deferred out of 2.4 (placement TBD); plan shown in the run summary, not a PR comment.* |
| 2.5 | Safe releases I: versioned, immutable artifacts | M3 W1–W2 | ECR `IMMUTABLE` + release-safe lifecycle, idempotent `publish` (digest recorded), `release.yml` (retag main's image as `vX.Y.Z`, no rebuild), rollback to a release by digest. *2026-12-13 (user decision): releases via Run workflow on main, not git-tag pushes (trust stays main-only). Rolling vs blue/green vs canary covered as concepts.* |
| 2.6 | Safe releases II: blue/green, approval, auto-rollback | M3 W3–W4 | ECS-native blue/green (two target groups, test listener :8080, listener rules with `ignore_changes`, infrastructure role), PAUSE lifecycle hook + `scripts/approve.sh` (user decision 2026-12-13: approval by a person via CLI, CI can't approve), deployment alarm with rollback, failure flags `FAIL_HEALTH`/`SLOW_MS`/`ERROR_RATE`, `docs/runbook.md`. AWS CLI pin raised to 2.34.49 (pause hooks). `ORDERS_API_KEY` not added here (no problem it solves yet): **moved to 3.2** (user decision 2026-12-16, session 22). |
| 2.7 | Observability I: structured logs, metrics, SLOs | M4 W1–W2 | JSON request-logging middleware (contract fields, `X-Request-Id`, `/health` at DEBUG, `--no-access-log`), ALB metrics via `get-metric-statistics`, Logs Insights, `docs/slo.md` (availability 99.5%, latency 95% ≤ 300 ms, error budget), `scripts/sli.sh`, `scripts/traffic.sh`. *User decision 2026-12-14: SLIs from ALB metrics + Logs Insights, no custom metrics.* |
| 2.8 | Observability II: alarms, dashboards, incident drill | M4 W3–W4 | `infra/modules/monitoring`: SNS topic `orders-dev-alerts` + email subscription (address from `TF_VAR_alert_email` / the `ALERT_EMAIL` secret, sensitive), alarms `orders-dev-5xx` (Target + ELB 5xx, metric math) and `orders-dev-no-healthy-targets` (`HealthyHostCount` over **both** target groups, missing data breaching, warm-up), dashboard `orders-dev` (teardown checks it by name: no tags), `docs/runbook.md` alarm sections + `docs/incidents/TEMPLATE.md` (blameless). Incident drill: a hand-deleted security group rule, found as drift with `tf_plan.sh`, fixed with `apply` (*user decision 2026-12-15*), replacing the legacy console flag-flip. Debugging lab: an alarm watching only one target group. |
| 2.9 | Phase 2 gate: ADRs, clean-room rebuild, teardown, cost report | M2 W4 + M6 W1 (ADRs) + M6 W2 + **new** gate | `docs/adr/0001–0005`, README **Rebuild from scratch**, `docs/cost.md`, `docs/phase-2-summary.md`, `docs/phase-2-evidence.md`; cost allocation tags `course`/`phase`/`env` activated + backfilled. `scripts/teardown.sh` is proven, not changed. *User decisions 2026-12-16: cost report = Cost Explorer CLI (`get-cost-and-usage` by tag, two sittings ≥ 24 h apart; no script, `cost_report.py` stays in 3.6); clean-room = fresh clone + clean shell, dev only, bootstrap kept; presentation = written one-page summary (no recording); debugging lab = untagged Elastic IP in another region.* |

**Repo continuity:** every module extends the same `aws-devops-platform` repo that 1.1 creates. Nothing forks into a separate project. Module 2.1 is the only exception: its by-hand ECS resources are created with the CLI and destroyed in the same session, so it adds nothing to the repo.

## Gap decisions (Session B, 2026-11-17)

| # | Gap | Decision | Why |
|---|---|---|---|
| B-1 | M6 W1 ADR material had no home | **ADRs → 2.9 (Phase 2 gate).** Learners write short ADRs (context, decision, consequences) for the Phase 1–2 decisions they lived through: no NAT Gateway / public subnets, single `dev` env, ECS-native blue/green, OIDC instead of keys, Terraform remote state with S3 locking. The M6 W1 *repo audit* → **3.6**. | ADRs are cheap, interview-relevant and only make sense once there are real decisions to record — Phase 2 is the first point with enough of them. The audit needs the full Phase 3 system. |
| B-1b | M6 W3–W4 (and the M6 audit) target a Phase 3 capstone that wasn't planned | **New module 3.6 — Phase 3 capstone** (`phases/phase-3/06-capstone`, planned): audit, multi-env clean-room rebuild, hardening, failure matrix, full `cost_report.py`, presentation. | Gives every legacy week a named home; written after the Phase 3 fix-up session. *Scope decided 2026-12-16 (user, session 24):* gate = course completion, with a demo video under 5 min **and** a mock review; recovery = stay stateless, drill a Terraform state-version restore (no DynamoDB); `scripts/cost_report.py` = AWS-CLI-only (cost by tag + `--leftovers` all-region sweep) with pytest tests; **HTTPS track written in 3.6 as an optional lab** (closes the open placement question: domain + ACM + redirect, wrong-certificate failure). |
| B-2 | Legacy Lesson 0.1 (WSL) had no home (D10) | **0.1 Linux & the shell, as its first lab** ("Get a Linux shell": WSL 2 Ubuntu 24.04 on Windows, Terminal on macOS/Linux). | 0.0 needs no Linux (browser + CloudShell by design); 0.1 is the first module that needs a local shell, and the entry diagnostic's Q3 / T2 already route terminal problems to 0.1. |
| B-3 | Docker installation (0.1 SSH lab uses a container; M-6 had put install in 1.2) | **Move Docker installation to Phase 0, module 0.1** (a lab, not a separate "0.1b" — `0.1b` is not a valid `moduleId`). 1.2 keeps Dockerfile + Compose. | The alternative (0.1 SSH into free-tier EC2) wouldn't remove the dependency: **0.2's spec labs, debugging lab and teardown all use Docker containers**. Docker locally keeps 0.1 and 0.2 at USD 0 and needs no AWS knowledge before 0.5. Justified under CLAUDE.md's tool rule: it's needed by two Phase 0 modules and used throughout Phases 1–3. |

## Open questions

1. ~~Phase 0.5 vs Phase 2.1 overlap~~ — **decided 2026-11-17:** 2.1 does not rebuild a VPC by hand; it consumes the 0.5 VPC or recreates it with 0.5's `scripts/vpc-up.sh` in no-NAT mode (`phases/phase-2/01-ecs-fargate-by-hand/scope.md`).
4. **App name (decided 2026-11-17):** the app is **`orders-api`** from its first appearance in 0.6 through Phases 1–3.
2. ~~Blue/green mechanism~~ — decided: ECS-native blue/green (CONTRACT §4).
3. ~~WSL / workstation setup~~ — decided B-2. ~~Docker install~~ — decided B-3. ~~ADRs~~ — decided B-1.
