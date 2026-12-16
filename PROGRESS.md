# PROGRESS.md — course rebuild tracker

Seeded from [AUDIT.md](AUDIT.md) (2026-11-17). Update at the end of every work session.
Source of truth for module rules: [CLAUDE.md](CLAUDE.md) · template: [templates/module.md](templates/module.md).

## Current position

- **Stage:** Sessions A–C approved; Phase 0 modules 0.0–0.6 all written and reviewed (0.1 `020cf2e`; 0.2–0.5 PR #6; 0.6 drafted + reviewed 2026-12-12 on `feat/module-0.6`). Phase 2 exit contract + Phase 3 modules 3.1–3.5 drafted. Nothing run against AWS by a human yet; every `lastVerified` is null.
- **Legacy content:** `index.html` (Module 0 + Months 1–6) remains published and unchanged.
- **Exact next step:** commit + PR `chore/decisions-and-trackers` (session 25). Then the human runs: 0.0 first, then each phase in order (fix list #25), setting `lastVerified` as each passes; a browser and mobile review of the deployed site (`CURRICULUM_INTEGRATION_CHECKLIST.md` open items). Still open: #116, #120, #123–#126.

## Session order (revised 2026-11-17, confirmed)

| # | Session | Status |
|---|---|---|
| A | Backfill `lastVerified` (0.0, 3.1–3.5); EKS minor-version pin; `/version` → 1.1 | 🟨 done except the backfill — **needs a human run** (see below) · `be8ff20` |
| B | Close MAPPING gaps: ADRs → 2.9, WSL → 0.1, Docker → 0.1, new 3.6 capstone | ✅ approved (`1a0e80e`) · `e439c9c` |
| C | Scope drafts for 0.1–0.6 (`phases/phase-0/*/scope.md`, not published by the site) | ✅ approved (`1a0e80e`) |
| — | **Gate: A, B, C approved** | |
| 1–6 | Phase 0 modules 0.1 → 0.6 (one session each; labs/cost/qa agents; commit) | 🟦 all written + reviewed; awaiting human run |
| 7–12 | Phase 1 modules 1.1 → 1.6 (1.4 may run before 1.3; 1.5 needs 1.3 + 1.4) | 🟨 all drafted (2026-12-13): 1.1–1.3 fully reviewed; 1.4–1.6 short qa/voice/cost (labs replays pending) |
| 13–21 | Phase 2 modules 2.1 → 2.9 (2.4 after 2.2; 2.7 after 2.3) | 🟨 2.1–2.7 written + reviewed (PR #20 merged); 2.8 written + reviewed (2026-12-15); 2.9 written + reviewed (2026-12-16) |
| 22 | Contract reconciliation (Phase 2 output vs `phases/phase-2/CONTRACT.md`) | ✅ 2026-12-16: contract corrected to what 1.1–2.9 build; Phase 3 to-do list C1–C9 in CONTRACT §7 |
| 23 | Phase 3 fix-up (dangling Phase 1/2 references, re-run qa on 3.1–3.5) | ✅ 2026-12-16: C1–C9 + two qa passes; 3.1 and 3.3 rewritten; `approve.sh` bug fixed in Phase 2 (#124) |
| 24 | 3.6 Phase 3 capstone | ✅ drafted + reviewed 2026-12-16 (user decisions: video + mock review; stateless + state-restore drill; CLI `cost_report.py` + tests; HTTPS as an optional lab) |

**Session A backfill not done:** `lastVerified` can only be set by a human who ran *every* command. 0.0 needs account creation (card, phone) and phone-based MFA in the console; 3.1–3.5 need the Phase 2 infrastructure that sessions 13–21 build. All six stay `lastVerified: null` until then (fix list #25).

## Scaffolding

- [x] `CLAUDE.md`
- [x] `AUDIT.md`
- [x] `templates/module.md` (10 required sections)
- [x] `/assessments/`, `/phases/phase-0` … `phase-3` (empty, `.gitkeep`)
- [x] Subagents: `.claude/agents/labs.md`, `cost.md`, `qa.md`, `voice.md`
- [x] `/site/` build/publish path decided: Eleventy on Vercel (`f015838`, CLAUDE.md). README and `deploy.ps1` aligned (checked 2026-12-16); the legacy page is archived at `/legacy/` with a banner.

## Open decisions

| ID | Decision | Options / notes | Status |
|---|---|---|---|
| D1 | Map legacy units to phases | Phase 0 = spec modules 0.0–0.6; Phase 1–2 per MAPPING.md (M-1…M-8) | **decided 2026-11-17** (MAPPING.md approved) |
| D2 | Where multi-env lives | Phase 3 (module 3.1); single `dev` env through Phase 2 (M-3) | **decided 2026-11-17** |
| D3 | Ansible | Phase 3 module 3.5 (EC2 hosts + systemd, dynamic inventory) | **decided 2026-11-17** |
| D4 | Region policy | One parameterized region, or drop the `eu-west-1` option (AUDIT §1.8) | **decided 2026-12-16:** `us-east-1` for every lab, no parameterization. Another region only on purpose and stated (0.0's debugging lab, 2.9's debugging lab, all-region sweeps). Recorded in CLAUDE.md |
| D5 | Domain requirement | HTTPS/domain = optional track; default HTTP on ALB DNS name (M-5) | **decided 2026-11-17** |
| D6 | Signposting forward refs | Allowed as navigation, or banned entirely? (AUDIT §4.3) | **decided 2026-12-16:** the ban stays. Only generic signposts that name no later module or its content ("later phases build on this"). Recorded in CLAUDE.md |
| D7 | Answer keys location | `/solutions/assessments/` + per-module `solutions/`, not linked from nav | **decided 2026-11-17** |
| D8 | Course length | README "28-week" vs phase-gated structure | **decided 2026-12-16:** no fixed week count. The home page shows hours per phase and in total, computed from each module's `timeEstimate` (188.5–246.5 h, 28 modules), with paces (≈ 19–25 weeks at 10 h/week, 32–42 at 6 h/week). The "28 weeks" survives only in the archived legacy page |
| D9 | Phase 3 written before Phase 2 | Phase 3 targets `phases/phase-2/CONTRACT.md`; Phase 2 rewrite must satisfy it or update both together | **decided 2026-11-17** |
| D10 | Workstation/WSL setup | First lab of 0.1 (MAPPING B-2) | **decided 2026-11-17** |
| D11 | Blue/green mechanism (2.6) | ECS-native blue/green; deployment controller `ECS` (Phase 2 contract §4) | **decided 2026-11-17** |

## Module status

Legend: ⬜ not started · 🟨 drafting · 🟦 in review · ✅ done (all Definition-of-Done boxes ticked).
DoD columns: **T** full template · **H** every command run by a human · **C** cost + teardown · **D** debugging lab · **V** last-verified date · **F** no forward refs · **Q** qa passed · **S** self-check answers in /solutions.

| Phase | Module | Legacy source | Status | T | H | C | D | V | F | Q | S |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 0 | Phase 0 diagnostic + gate rules (`/assessments/`; keys in `/solutions/assessments/`) — 0.0–0.6 spec numbering | Start-page self-assessment (self-reported only) | 🟨 | n/a | | ✅ | n/a | ✅ | ✅ | ✅ (qa A, fixed in fa25779) | ✅ |
| 0 | 0.0 Account safety & billing guardrails (`phases/phase-0/00-account-safety`) | M0 Lesson 0.7 + new (AUDIT B2) | 🟦 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅* | ✅ |
| 0 | 0.1 Linux & the shell (`01-linux-shell`) | M0 Lessons 0.1, 0.2, 0.2b, 0.6 | 🟦 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ (`020cf2e`) | ✅ |
| 0 | 0.2 Networking fundamentals (`02-networking`) | M0 Lessons 0.3, 0.3b | 🟦 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ (2026-12-12) | ✅ |
| 0 | 0.3 Git & GitHub workflows (`03-git-github`) | M0 Lesson 0.4 | 🟦 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ (2026-12-12) | ✅ |
| 0 | 0.4 Python for ops (`04-python-ops`) | M0 Lesson 0.5 | 🟦 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ (2026-12-12) | ✅ |
| 0 | 0.5 AWS core mental model + CLI (`05-aws-core-cli`) | new (AUDIT B11, B13) | 🟦 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ (2026-12-12) | ✅ |
| 0 | 0.6 Capstone mini-project + Phase 0 gate (`06-capstone`) | new (must meet gate-rules.md Gate C contract) | 🟦 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ (2026-12-12) | ✅ |
| 1 | 1.1 The app: build and test locally (`phases/phase-1/01-app-local`) | M1 W1 | 🟦 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ (2026-12-12) | ✅ |
| 1 | 1.2 Containers: Dockerfile and Compose (`phases/phase-1/02-containers`) | M1 W2 | 🟦 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ (2026-12-12) | ✅ |
| 1 | 1.3 Continuous integration with GitHub Actions (`phases/phase-1/03-ci-github-actions`) | M1 W4 (CI half) | 🟦 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ (2026-12-12) | ✅ |
| 1 | 1.4 Infrastructure as Code intro: Terraform with local state (`phases/phase-1/04-terraform-intro`) | M2 W1 concepts + new | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ short qa (2026-12-12); labs replay pending | ✅ |
| 1 | 1.5 CI publishes images to ECR via OIDC (`phases/phase-1/05-ci-publish-ecr`) | M1 W3 (ECR) + W4 (OIDC) | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ short qa (2026-12-13); labs replay pending | ✅ |
| 1 | 1.6 Phase 1 gate (`phases/phase-1/06-phase-1-gate`; rules `assessments/phase-1-gate.md`; rubric `solutions/assessments/phase-1-exit-gate-key.md`) | M1 W6 + new | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ short qa (2026-12-13); labs replay pending | ✅ |
| 2 | 2.1 ECS on Fargate by hand (`phases/phase-2/01-ecs-fargate-by-hand`) | M1 W3 | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ short qa (2026-12-13); labs replay pending | ✅ |
| 2 | 2.2 Terraform for real: remote state, modules, network + ECS (`phases/phase-2/02-terraform-for-real`) | M2 W1–W2, W4 | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ short qa + labs replay (2026-12-13) | ✅ |
| 2 | 2.3 Continuous deployment + rollback basics (`phases/phase-2/03-continuous-deployment`) | M1 W4 (CD) + W5 | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ short qa/voice/cost (2026-12-13) | ✅ |
| 2 | 2.4 Terraform in CI + drift detection (`phases/phase-2/04-terraform-in-ci`) | M2 W3 | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ short qa/voice/cost (2026-12-13) | ✅ |
| 2 | 2.5 Safe releases I: versioned, immutable artifacts (`phases/phase-2/05-versioned-immutable-artifacts`) | M3 W1–W2 | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ short qa/voice/cost (2026-12-13) | ✅ |
| 2 | 2.6 Safe releases II: blue/green, approval, automatic rollback (`phases/phase-2/06-blue-green-approval-rollback`) | M3 W3–W4 | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ short qa/voice/cost (2026-12-14) | ✅ |
| 2 | 2.7 Observability I: structured logs, metrics, SLOs (`phases/phase-2/07-logs-metrics-slos`) | M4 W1–W2 | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ short qa/voice/cost (2026-12-14) | ✅ |
| 2 | 2.8 Observability II: alarms, dashboards, incident drill (`phases/phase-2/08-alarms-dashboards-incidents`) | M4 W3–W4 | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ short qa/voice/cost (2026-12-15) | ✅ |
| 2 | 2.9 Phase 2 gate (`phases/phase-2/09-phase-2-gate`; rules `assessments/phase-2-gate.md`; rubric `solutions/assessments/phase-2-exit-gate-key.md`) | M2 W4 + M6 W1–W2 + new | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ short qa/voice/cost (2026-12-16) | ✅ |
| 2 | Phase 2 exit contract (`phases/phase-2/CONTRACT.md`) | derived from MAPPING; reconciled 2026-12-16 | 🟦 | n/a | | ✅ | n/a | n/a | ✅ | ✅ (qa B, fixed in 53ddbe7) | n/a |
| 3 | 3.1 Multi-env Terraform (`phases/phase-3/01-multi-env-terraform`) | Month 2 W2–W3 (part) | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| 3 | 3.2 DevSecOps (`02-devsecops`) | Month 5 | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| 3 | 3.3 Advanced observability / SLOs (`03-observability-slos`) | Month 4 (advanced parts) + new | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| 3 | 3.4 Kubernetes/EKS (`04-kubernetes-eks`) | Month 6 note only + new | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| 3 | 3.5 Ansible (`05-ansible`) | — new | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| 3 | 3.6 Phase 3 capstone (`phases/phase-3/06-capstone`; rules `assessments/phase-3-gate.md`; rubric `solutions/assessments/phase-3-exit-gate-key.md`) | Month 6 W1 (audit), W3, W4 + new | 🟨 | ✅ | | ✅ | ✅ | ✅ | ✅ | ✅ short qa/voice/cost (2026-12-16) | ✅ |

*Rows follow the Phase 0 spec (0.0–0.6) and MAPPING.md. \*0.0 QA: review findings applied 2026-11-17; Last-verified still pending a human run. "V" = Last-verified block present (not yet verified). Phase 3 modules: qa + cost agents run 2026-11-17, findings fixed (see Fix list).*

## Fix list — course-wide qa + cost review (2026-11-17)

Source: `qa` (part A: assessments + Phase 0; part B: Phase 3 + contract) and `cost` agents, run 2026-11-17 on commit `ca5e60f`. Priority: **P1** = wrong, unsafe, leaves money running or blocks a learner · **P2** = CLAUDE.md rule violation · **P3** = polish. Each fix group = one commit.

### P1

| # | Where | Problem | Fix | Commit |
|---|---|---|---|---|
| 1 | `assessments/*`, `solutions/assessments/*` | T3/G1/E1 require Identity Center (`AWSReservedSSO_`) + `aws sso login`; Module 0.0 teaches IAM user + `aws login` → every 0.0 graduate fails | Accept `:user/<name>` via `aws login`; fail only on `:root` / root keys | A |
| 2 | `assessments/*` | Routing uses P0-M01…M09; account safety placed last; spec skip rule (≥ 10/12 + all tasks → Phase 1) missing | Renumber to 0.0–0.6; Q11/Q12/T3 → 0.0; add spec rule; lowest failed module otherwise | A |
| 3 | `assessments/*` | Forward refs to Docker (Q10, G6, E6 — Docker is Phase 1.2 per M-6); "workstation" module doesn't exist; no item tests 0.5 | Drop Docker items; Step 0/Q1 → 0.1; replace Q10 with an IAM-evaluation item for 0.5 | A |
| 4 | `assessments/gate-rules.md` | Exit gate doesn't match spec 0.6 (capstone = VPC + EC2 + SG + S3; explanations = IAM evaluation, VPC request path, NAT cost; debugging labs 0.1–0.5) | Rewrite Part 2 to the spec; teardown checks cover EC2, VPC, S3, EIP, NAT, volumes | A |
| 5 | `phase-2/CONTRACT.md` | Deployment controller unspecified; if CodeDeploy, `update-service --task-definition` and TF task-def changes in 3.2/3.3 break | Contract: deployment controller `ECS` (ECS-native blue/green, closes D11) | C |
| 6 | `phase-2/CONTRACT.md` §6 | Daily figure wrong (1.45) and has no assumptions | List unit prices/region/date; USD 0.058/h → ≈ USD 1.20–1.39/day | C |
| 7 | `3.2` teardown | Secret force-deleted while service references it; merged `secrets.tf` recreates an empty secret in 3.3 (bills, tasks fail) | Teardown env first, then secret; secret behind `enable_api_key_secret` (default false); 3.3 confirm checks secrets | E, F |
| 8 | `3.2` Lab 2 | `bandit -ll` won't report B602 for a string literal (LOW severity) | Use a non-literal shell command (HIGH) | E |
| 9 | `3.3` Lab 3 | Error-budget gate passes silently (unset var → `allowed == 0` → exit 0); referenced deploy job doesn't exist | Exit 2 on no data; set variable via `gh variable set`; write the job | F |
| 10 | `3.4` | `kubectl apply -f k8s/` hits eksctl `cluster.yaml` and literal `IMAGE_URI` | Move cluster config to `infra/eks/cluster.yaml`; fix via sed pipeline | G |
| 11 | `3.4` teardown | LB wait loop gives up and deletes the cluster anyway → orphaned CLB ≈ USD 0.84/day; no LB check in confirm; empty `$VPC_ID` | Hard-stop if LB remains; LB check in confirm; guard `$VPC_ID` | G |
| 12 | `3.5` Lab 1 | `output "ami_id"` from sensitive `aws_ssm_parameter.value` fails at plan | `var.ami_id` pinned to a recorded ID; lookup via `insecure_value` only to discover it | H |

### P2

| # | Where | Problem | Fix | Commit |
|---|---|---|---|---|
| 13 | `gate-rules.md` | 1.6 duplicates 0.0 Labs 2/5; "check 1" should be "check 2"; Identity Center wording | Link to 0.0; correct wording | A |
| 14 | 0.0 | Free tier is "10 alarm **metrics**", not 10 alarms | Reword (0.0 cost table + Lab 4 note) | B |
| 15 | 0.0 | CloudShell CLI version unpinned (`aws login` needs ≥ 2.32.0) | Learner records `aws --version` in CloudShell; must be ≥ 2.32.0 | B |
| 16 | CONTRACT | Bootstrap cost lacks region/date/ECR size; no lifecycle on state-bucket noncurrent versions; `gha-deploy` trust/state access for PR plans unstated; dev has no `image_tag` output | State all four in contract | C |
| 17 | CONTRACT + 3.1/3.2/3.3 tables | Monitoring dashboard (USD 3/month beyond 3 free), 2 alarms/env, CloudWatch Logs ingestion not costed | Add rows / state free-tier assumption; 3.1 skip ≈ USD 2.85/day | C–F |
| 18 | 3.1 | `|| echo REPLACE_ME` fallback; `sed s/dev/ENV/` corrupts `aws-devops-platform`; `$STATE_BUCKET` unset in new terminal | Use contract `image_tag` output; quote-anchored sed; re-derive bucket | D |
| 19 | 3.2 | `requests==2.19.1` conflicts with FastAPI's `idna` → resolve error not CVE; checkov pins boto3 → shared venv conflict; `python-version: "3.12"` floats; Rego misses `ip_protocol = "-1"`; Trivy CVE uncited | `pip-audit --no-deps` on a one-line file; separate security venv; pin `3.12.12`*; Rego rule for all-protocol; cite OSV | E |
| 20 | 3.3 | `pip install` without `setup-python`; dev left at 512/1024 after merge; re-teaches SLI/error-budget basics from 2.7 | Add setup step; revert sizes; link to 2.7, keep only burn-rate material | F |
| 21 | 3.4 | AZs not pinned (IP/cost count); volume/instance confirm filters miss node volumes; stack filter misses states; NAT row has no price | `availabilityZones`; filter `tag:eks:cluster-name`; exclude `DELETE_COMPLETE`; NAT ≈ USD 0.045/h | G |
| 22 | 3.5 | AMI floats via `ami-amazon-linux-latest`; default tags don't reach root volumes (confirm can't detect leftovers) | Pinned `var.ami_id`; `volume_tags`; confirm checks `status=available` | H |
| 23 | All Phase 3 cost sections | No pricing date | "author's figures as of 2026-11-17, not yet checked" | D–H |
| 24 | MAPPING / PROGRESS | "0.5 now teaches" (not written); approval question still open; diagnostic marked "no forward refs"; superseded Phase 0 rows | "will teach (planned)"; remove question; correct rows | I |
| 25 | All modules | Unit prices not checked live; Last verified = NOT YET VERIFIED | **Needs a human run + live pricing check — not fixable in this pass** | — |

### P3

| # | Where | Fix | Commit |
|---|---|---|---|
| 26 | 0.0 | Drop resolved `TODO(verify)` on `delete-alarms` (DeleteAlarms docs); section 9 references section 7 teardown instead of repeating it | B |
| 27 | solutions key | Remove open "qa: confirm" note | A |
| 28 | 3.2 / 3.3 / 3.4 / 3.5 | Resolve answered `TODO(verify)`s (gitleaks prints `8.30.1`; requests 2.19.1 has CVEs; secret deletion is async → retry; `data.aws_region.current.region` correct; ADOT default config routes traces to X-Ray as `orders-api`; EKS default CLB confirmed; group `role_orders_host`; ansible-core 2.21 targets Python 3.9–3.14) | E–H |
| 29 | 3.4 | Stack-status and instance filters (see 21) | G |
| 30 | 3.5 | Drop unused `community.docker`; `mkdir -p ansible/inventory` | H |

\* exact patch chosen to match the Phase 1 Docker base image once 1.2 is written; until then the contract states it.

**Commit plan:** A assessments · B Module 0.0 · C Phase 2 contract · D 3.1 · E 3.2 · F 3.3 · G 3.4 · H 3.5 · I MAPPING/PROGRESS.

**Status (2026-11-17):** A `fa25779` · B `d9a6e80` · C `53ddbe7` · D `c453419` · E `956788f` · F `86aa1df` · G `169416b` · H `63d297f` · I (this commit) — all items done **except #25** (live pricing check + human run of every module), which stays open. Remaining `TODO(verify)`: 3.3 time-to-alarm; assessments `DescribeAlarms` pricing.

## Fix list — 0.2–0.5 review (2026-12-12)

Source: `qa` ×4 (one per module), `cost`, `labs` ×2, `voice`, run 2026-12-12 on `bbad1b4`. Fixes applied the same day, one pass per module, uncommitted at time of writing (will land as one commit on `feat/module-0.2-0.5`).

| # | Pri | Where | Problem | Fix |
|---|---|---|---|---|
| 31 | P1 | 0.2 `install-tools.sh` | `ca-certificates` pin superseded 2026-11-30 → apt exit 100, Labs 1/3/4 + debug lab dead | Pin dropped; documented as pin exception (Ubuntu `-updates` keeps only latest; trust store must be current) |
| 32 | P1 | 0.2 Lab 3 | By-name curl gives `(28)` not `(6)` on WSL (Docker DNS forwards, ~8 s) | `-m 20`, expected output + self-check Q6 updated |
| 33 | P1 | 0.3 `check.sh` | Correct one-line answer failed the order check | Compare character positions; also checks fresh clone exists (8 checks) |
| 34 | P1 | 0.5 Lab 2 → 5 | Lab 2 EC2 left running across labs (idle EC2 rule) | Per-lab teardowns; Lab 2 instance terminated by default end of Lab 4; debug lab own teardown |
| 35 | P1 | 0.5 Labs 2–5, debug | `$BUCKET`/`$LABS`/`$INSTANCE_ID` lost in new terminal → NAT bills while proof never appears | New `labs/p0-env.sh` re-derives by tag; `${VAR:?}` guards before NAT |
| 36 | P1 | 0.5 Lab 4 | `--policy-input-list file://… file://…` not expanded by CLI | `"$(cat …)"` form (checked via `--debug`, not against AWS) |
| 37 | P2 | 0.2, 0.3, 0.4, 0.5 | Forward references (0.2→0.5, 0.3→0.4, 0.4/0.5 "later modules") | Removed |
| 38 | P2 | 0.5 `vpc-up.sh` / `vpc-down.sh` | Errors inside `$(…)` didn't stop; DNS hostnames only set on create; IGW lookup unscoped; `DependencyViolation` aborted | `|| exit 1` + empty checks; attribute set every run; VPC-scoped lookup; retry ×6 |
| 39 | P2 | 0.5 | Wrong claims: role creds "can't leak"; stopped-instance billing; thin S3 citations; CloudShell undated | Corrected + cited; "UI as of 2026-11-19 (not yet re-checked)" |
| 40 | P2 | 0.5 cost | Lab 5 skip figure 1.10 (missing EIP/instance); table counts untraceable; pricing TODO | 1.47/day with math; counts restated; prices checked 2026-12-12 vs AWS price-list feeds (NAT rate partly — re-confirm on human run) |
| 41 | P2 | 0.4 | Transitive deps unpinned (botocore 1.44.23 installed); time 8–10h vs table 10–10.5h; 0.2 missing from prereqs; `aws login` TODO | Full lock in `requirements.txt`; 10–11h; 0.2 added; TODO closed (boto3 needs CRT + would be admin session; cited sdkref) |
| 42 | P2 | 0.3 | OpenSSH unpinned; teardown deleted local key before GitHub key; filter-repo wording stale | `openssh 9.6p1`; GitHub-first teardown + `ssh -T` confirm; `--sensitive-data-removal` per GitHub docs |
| 43 | P2 | all four | Voice: undefined jargon (`$(…)`, functions, heredocs, `HEAD`, AZ, S3, SSRF, idempotent), wall-of-text IAM/VPC concepts | Defined at first use; IAM glossary + labelled policy; packet-path worked example |
| 44 | P3 | various | subnet-calc leading zeros + non-AWS prefixes; duplicate log handler; stub tracebacks; solution file names; `dig +trace` on WSL; per-lab teardowns in 0.2/0.3; costAssumptions vs prose | Fixed |

**Open after this pass**
- macOS `sed -i ''` form in 0.4 Lab 6 / teardown — `TODO(verify)` on a Mac.
- Labs are not one-directory-per-lab in 0.2 and 0.4 (CLAUDE.md convention) — needs restructure or an agreed exception.
- Every AWS/GitHub step in 0.2–0.5 still unrun by a human (fix list #25); NAT us-east-1 rate to re-confirm then.
- README / `deploy.ps1` still describe the pre-Vercel publish path.

## Fix list — 2.2 review (2026-12-13)

Source: short `qa`, `voice`, `cost` on the 2.2 draft, plus the author's moto dry run. All applied before the first commit.

| # | Pri | Where | Problem | Fix |
|---|---|---|---|---|
| 93 | P1 | `scripts/check_tags.py` | Ignored every non-ACTIVE ECS resource, incl. a DRAINING service (tasks still running) and failed lookups (expired session) → false exit 0 | Ignores only INACTIVE / DELETE_IN_PROGRESS / confirmed gone; any lookup error → exit 2; re-tested (1 / 0 / 2); CONTRACT §5 states the exception |
| 94 | P1 | `teardown.sh` (dry run) | `destroy` only deregisters task definitions, which stay tagged forever → `check_tags` could never pass on real AWS | `teardown.sh` deletes INACTIVE revisions (exact family match, not prefix) |
| 95 | P2 | 2.2 Lab 2 | Copying the reference `outputs.tf` referenced the not-yet-added service module → plan error | Lab 2 gives a network-only `outputs.tf`; full one in Lab 3 |
| 96 | P2 | 2.2 Lab 3/4 | Reference `main.tf` already contains Lab 4's `LOG_LEVEL` → Lab 4 planned no changes | Lab 3 types the snippet; reference documented as "finished state" |
| 97 | P2 | 2.2 voice | File count, "type it in" guidance, force-unlock reassurance + wrong-ID path, `depends_on` before the idea, deployment-controller why, least-privilege back-link, plan note placement | Fixed |
| 98 | P3 | 2.2 cost/§9/misc | ECR ongoing cost in kept list; exact command to empty the versioned state bucket; `ACCOUNT_ID` set inside §9; logs storage price; Lab 4 extra address; time 8.5–11 h; `depends_on` the execution-role attachment; forward wording in module comment; `break.sh` "an hour ago" | Fixed |
| 99 | P1 | 2.3 qa | `deploy-dev` policy missed `ecr:DescribeImages` (the `aws_ecr_repository` data source lists images) and `iam:ListRoleTags` (role tag refresh) → CI apply would fail on refresh (provider v6.75.0 source) | Both added |
| 100 | P2 | 2.3 cost | Guard treated a service scaled to 0 as up (merge would restart billing) and any AWS error as "down" (silent skip) | Up = ACTIVE and desiredCount ≥ 1; only ClusterNotFoundException means down, other errors fail the step |
| 101 | P2 | 2.3 qa | Lab 4 said the FAILED deployment stays in the deployments list; the stable waiter only returns once one deployment is left. Concurrency text implied unlimited queueing (GitHub keeps one pending run) | Lab 4 reads service events; queue behaviour stated |
| 102 | P2 | 2.3 cost | No stale-lock guidance after a cancelled/timed-out CI apply; merge during teardown; failing-task cost (1-min Fargate minimum); Actions minutes per job; LCU and ongoing-cost lines | Added |
| 103 | P2 | 2.3 voice | rollout / steady state / pipefail undefined; long CD sentence; privilege escalation and resource-level jargon; Lab 4 reassurance; neutral debugging-lab teammate | Fixed |
| 104 | P2 | 2.4 design | CONTRACT planned `:pull_request` trust on `gha-deploy` (would let unreviewed branches push images) | Separate read-only `gha-plan` (pull_request + main); CONTRACT revised |
| 105 | P2 | 2.4 cost | Actions minutes counted only Terraform jobs; dev hours under-stated; no stale-lock fix in §9; teardown confirmations in Labs 3/4; task size and image size unstated; cron can lock during teardown | Full minutes table; 3–3.5 h; force-unlock line; `teardown.sh` destroy gets `-lock-timeout=10m` |
| 106 | P2 | 2.4 qa | Time table 6.5–8 h vs 6.5–8.5 h; "UI as of" missing on re-run/run-workflow steps; plugin-cache reuse needs a linux_amd64 hash; `amazon-ecr-login` not in toolsPinned; self-check 4 wording; break.sh said Lab 2 | Fixed; self-check 7 changed to a setting-level drift (adopting a hand-made resource would need import) |
| 107 | P3 | 2.4 voice | Drift paragraph overloaded, cron/plugin cache undefined, dense expected result, blaming quotes | Fixed |
| 108 | P2 | 2.5 qa | Blue/green recommendation misquoted ("for new projects", wrong page); lifecycle rule 2 counts released images too; "tag as trustworthy as a digest" ignored deletion; Release re-run after a failed git push hit ImageAlreadyExistsException | Exact quote + deployment-type-bluegreen.html; wording in module, self-check, main.tf; softened; release.yml treats ImageAlreadyExists as done |
| 109 | P2 | 2.5 cost | Actions minutes under-counted (4 PRs, 6 Deploy runs, Lab 4 with dev up); ECR ceiling ignored untagged images; no bring-up for the debugging lab in a new sitting; no fix if the repo stays MUTABLE | Recounted (65–80 min); ceiling + assumptions; bring-up block; §9 bootstrap plan check + apply |
| 110 | P3 | 2.5 voice | Blaming scenario; planned failure not announced; digest/lifecycle sentences dense; semver example; workflow permission glosses | Fixed |
| 111 | P1 | 2.6 qa | `AmazonECSInfrastructureRolePolicyForLoadBalancers` ARN had `service-role/` (apply would fail; `validate` couldn't run here and wouldn't catch it) | Fixed, checked against the AWS managed-policy reference |
| 112 | P2 | 2.6 cost | Destroy with a deployment paused for approval unverified; Actions worst case and deployment count; timeout traceability | `teardown.sh` rolls back a paused deployment first; service `force_delete = true`; §9 checks no tasks; figures itemised |
| 113 | P2 | 2.6 qa | Lab 4b traffic window vs ALB metric delay; clearing apply while alarm still ALARM; UI-as-of dates; `amazon-ecr-login` pin; break.sh order wording | 3.5 min of traffic; wait for OK; fixed |
| 114 | P3 | 2.6 voice | Dense listener/role/pause sentences; `notBreaching` why; blame wording; author-facing drift note; file list | Fixed |
| 115 | P3 | 2.4/2.5 solutions | Reference `ecs-service/main.tf` still had log retention 7 (learners set 14 in 2.4 Lab 3) | 14 in both reference trees |
| 116 | P2 | 2.6 env | `terraform validate` timed out (provider plugin start, 1.9 GB RAM) for both roots; HCL checked by hand against provider v6.75.0 docs by qa | 2026-12-15: `validate` passes on `infra/envs/dev` (incl. 2.6's ecs-service). **Open:** `infra/bootstrap` |
| 117 | P2 | 2.7 qa | Lab 2 polled Logs Insights with a fixed `sleep 5`; `filter-log-events --output text` with `--query` per page; 5xx "no zeros" and "1–2 min late" claims not in docs; time table 7–8 h vs 7–8.5 h; debugging-lab symptom/log details | Poll until `Complete`; JSON + python count; reworded to the ALB doc; 7–8 h; fixed. **Open:** CloudWatch prices not re-fetched by qa (page unreachable): confirm on the human run |
| 118 | P2 | 2.7 cost | Actions minutes and deployment counts didn't add up; front-matter vs table; Insights query count; ECR range; §9 alarm + local container checks | Recounted (7 deployments, 40–60 min); fixed |
| 119 | P3 | 2.7 voice | Statistic/percentile sentence; error-budget working; log level order; shell function; blame wording; "disaster" | Fixed |
| 120 | P1 | 2.8 qa | Lab 1 kept `envs/dev`'s `alarm_names` output before the module had it (plan fails); health-check thresholds were the ELB API's (2/5), not Terraform's (3/3); warm-up would end early (FILL fills the window), so add `only_start_evaluating_after_warm_up_period_ends`; debugging break also changed the dashboard; Lab 1's grep hid `(sensitive value)`; time 6–7 h vs table | All fixed; dashboard now uses the variables directly (only the alarm breaks). **Open (human run):** alarm timings, whether `orders-dev-5xx` fires in the drill, email subject/history text, dashboard rendering |
| 121 | P2 | 2.8 cost | Dev uptime 4–5 h vs the 5.25–6.25 h of labs; dashboard/SNS prices credited to the price list (not in the data read); Actions minutes range; exact-name teardown checks; subscription check; dashboard refresh and replaced-task notes | 5–6.5 h, ≈ USD 0.35–0.40; sources stated per price; 50–70 min; fixed. **Open:** dashboard USD 3/month and SNS email price to re-confirm |
| 122 | P3 | 2.8 voice | "step" vs "question" in the runbook; blame-leaning "who changed it"; host/target/task terms; "page" jargon; dense sentences; annotated alarm example instead of bullets; TF_VAR why-before-how | Fixed |
| 123 | P1 | 2.9 qa/cost | Fixed: T block ran with unexported `ACCOUNT_ID` (T2 lock check passed vacuously, T6 failed); `plan exit: 0` count doubled by `bash -x`; `break.sh` hint tore dev down before T1; merged branches never deleted on GitHub; debugging-lab Elastic IP left until sitting 2; pricing dates misattributed; public IPv4 named as billed under EC2. **Open (needs a real account):** actual `get-cost-and-usage` service names and where auto-assigned public IPv4 lands (tagged or `env$`); whether tag/backfill calls are billed; backfill duration | Fixed in 2.9 drafts (2026-12-16), plus voice fixes (terms before use, dense lines, alarm naming); open items need the human run |
| 124 | P1 | 2.6–2.8 (found by session 23 qa) | `scripts/approve.sh` called `aws ecs continue-service-deployment` without `--service-deployment-arn` (required by the ECS API): every approval would fail, and every blue/green deployment roll back after 15 min | Fixed 2026-12-16 in the 2.6/2.7/2.8 reference scripts: one query returns the waiting deployment's ARN and hook; stub-tested. Learners who copied the old script must copy it again: say so in the next human run's notes |
| 125 | P2 | 3.1–3.5 (session 23) | Fixed against the reconciled contract (C1–C9) and two qa passes: 3.1 promotion of `v*` releases + `tf_plan.sh` promotion files + gha-plan for all envs; 3.2 app key check (+4 tests), gha-plan policy job, CI read of secrets, Checkov guidance, frozen tool deps; 3.3 rewritten (ship tracing code first, OTel 1.46.1/0.67b1 + transitive pins, SLO module in every env, drills/incident under blue/green, CLI-only `error_budget.py`, gate on gha-plan); 3.4/3.5 image from staging's release, credentials, pins, 3.5 key as a variable (CI validate) | **Open (needs a real run):** burn-rate alarm timing; X-Ray/ADOT output and its metrics AccessDenied lines; Checkov IDs on ops-hosts and the 3.3 sidecar; which Secrets Manager actions a plan refresh needs; that the OTel/ADOT/Trivy/Checkov releases exist as pinned |
| 126 | P2 | 3.6 (session 24) | Fixed after qa/cost/voice reviews: state-drill restore filtered by exact key (the `.tflock` shares the prefix); end-of-course teardown re-ordered (zone → drift workflow → empty ECR → empty bucket → one bootstrap destroy → confirm); `cost_report.py --leftovers` also checks public IPv4 on ENIs, ECS clusters, dashboards, lists kept hosted zones, pages Cost Explorer; row 7 uses `requests==2.31.0` in `app/requirements.txt` (resolves; pip-audit flags it); HTTPS traffic via `app_url`; domain purchase warnings + auto-renew CLI check | **Open (needs a real run):** every R/F/T/K/H check; the ALB redirect's Location header; ACM issuance time; CI read actions for ACM/Route 53; Checkov on the HTTPS listener; circuit breaker under ECS-native blue/green on image-pull failure; imported ACM certificate cost |

## Fix list — 2.1 review (2026-12-13)

Source: short `qa`, `voice`, `cost` on the 2.1 draft. All applied before the first commit.

| # | Pri | Where | Problem | Fix |
|---|---|---|---|---|
| 89 | P2 | 2.1 `teardown-byhand.sh` | Printed "done" even when the ENI wait timed out or steps failed; skipped a DRAINING service on re-run (then the cluster delete fails); left INACTIVE task definitions (which stay indefinitely) | Tracks failures → `INCOMPLETE` + exit 1; waits for DRAINING; `delete-task-definitions`; re-tested on moto (deletes all, second run "done") |
| 90 | P2 | 2.1 §9 | No check for leftover security groups; "AWS deletes inactive task definitions later" was wrong | SG check added; wording corrected |
| 91 | P2 | 2.1 Concepts | "orchestrator" undefined; service replacing unhealthy tasks (needed by the debugging lab) not taught; 0.6 referenced but not a prerequisite; teardown description one 90-word sentence | Fixed; numbered list |
| 92 | P3 | 2.1 §4 / labs | Session total 0.20 vs 0.17; missing rows (ECR→Fargate pull, data out, ECR storage pointer, logs storage); scale-to-0 remainder (0.78/day) unstated; LCU/ENI undefined; citations for 2-AZ / `ip` targets / 503; misaligned worked example; "201 semantics" | Fixed |

## Fix list — 1.6 review (2026-12-13)

Source: short `qa`, `voice`, `cost` on the 1.6 draft and the new Phase 1 gate files. All applied before the first commit (`d0ebed5`).

| # | Pri | Where | Problem | Fix |
|---|---|---|---|---|
| 84 | P1 | `phase-1-gate.md` P3 | `list-access-keys` without `--user-name` fails under temporary (`aws login`) credentials | `--user-name` from `get-caller-identity` |
| 85 | P2 | gate P6 | "Account clean" missed unattached EBS volumes in other regions and untagged/other-region `p0-` buckets | Volume check in the all-region loop; `list-buckets` `p0-` check |
| 86 | P2 | 1.6 §4 | Data out counted 1 pull (learner pulls twice); price linked to EC2 page; Actions runs undercounted; skip-teardown math unexplained | 2 pulls ≈ USD 0.02, ECR pricing link; 4 runs; math + "same as following it" |
| 87 | P2 | 1.6 labs/§9 | Branch deletion confirmed locally only; §9 needed a live AWS session; Lab 3 evidence steps and failure paths unclear; `manifest unknown` path missing | `ls-remote` checks; session-free cleanup + login check; numbered steps + failure guidance |
| 88 | P3 | various | Time table 5.5–8 h vs "5-8h"; docker.io pin vs §10; `Config.Env`, tagging API undefined; gate reassurance; 24 h reason; E3 model answer missing `/version` check; kept list missing `orders-api:local`; `break.sh` removal hint | Fixed |

## Fix list — 1.5 review (2026-12-13)

Source: short `qa` (docs only), `voice`, `cost` on the 1.5 draft. Terraform `validate` + moto apply/drift/destroy run by the author once memory allowed (user paused other containers). All applied before the first commit.

| # | Pri | Where | Problem | Fix |
|---|---|---|---|---|
| 79 | P1 | 1.5 §9 | Imported-OIDC-provider warning came after `terraform destroy` → would delete another project's provider; count wrong in that case | Ordered steps: remove publish job → delete secret → `state rm` if imported → images → destroy ("5, or 4") |
| 80 | P1 | 1.5 §4 / front-matter | Skip-teardown "USD 0.003/day" didn't follow from 0.3 GB (= 0.001) | 0.001/day now, ≈ 0.003/day at the 10-image cap |
| 81 | P2 | 1.5 role policy | `ecr:BatchGetImage` (in AWS's push-permissions list) missing | Added (tf, module, self-check) |
| 82 | P2 | 1.5 Concepts/labs | token/claim/STS/federated/`AssumeRoleWithWebIdentity` undefined; immutable-subject paragraph overloaded (now a labelled example + why); `Federated` principal unexplained; job-level permissions "why"; Lab 1 edited before branching | Fixed |
| 83 | P3 | 1.5 | Teardown confirms (secret, publish job, branch), kept list (tfvars, IDs step), lifecycle "never more than 10" → "about 10", `list-images` failure path, scientific notation | Fixed |

## Fix list — 1.4 review (2026-12-12, partial)

Source: `voice` and `cost` on the 1.4 draft, 2026-12-12. **`qa` and `labs` were stopped before reporting** (run time). A short `qa` pass then confirmed the Terraform arguments, import IDs and ECR storage price (basic-scanning "no charge" unconfirmed, reworded); a `labs` replay is still to do. Scope decision (user, 2026-12-12): 1.4 = Terraform + ECR repository only; OIDC provider + role → 1.5 (MAPPING/CONTRACT updated).

| # | Pri | Where | Problem | Fix |
|---|---|---|---|---|
| 76 | P2 | 1.4 §4 / §9 | Kept repository's future cost not quantified; "still empty" unconfirmed; `costAssumptions` undated; `RepositoryNotEmptyException` path not exact; `.terraform/` and state leftovers not listed | ≈ USD 0.20/month at the 10-image cap (assumption stated); `describe-images` = 0 check; date added; exact `list-images` → `batch-delete-image` → `[]` → `destroy`; leftovers listed with an after-destroy `rm` |
| 77 | P2 | 1.4 Concepts/labs | Wrong `PATH (0.1)` back-reference; export-credentials/`eval` "why" missing; image tags vs resource tags; alarming lost-state wording; no "applied the replacement by mistake" line; drift/import packed together | Fixed; worked plan excerpt added |
| 78 | P3 | 1.4 | No data-out/API row; Inspector enhanced scanning note; `aws login` missing in §9; tagging-API lag; remote-branch `ls-remote` confirm; debug-lab restore command; `break.sh` "Labs 2-4" → "2-5"; "shared and locked", "checksums" undefined | Fixed |

## Fix list — 1.3 review (2026-12-12)

Source: `qa`, `cost`, `labs`, `voice` on the 1.3 draft, 2026-12-12. All applied before the first commit.

| # | Pri | Where | Problem | Fix |
|---|---|---|---|---|
| 71 | P1 | 1.3 Lab 2 | `sed s/"status": "ok"/…/` also changed the docstring (2 lines); verification grep expected 1, printed 2 | Anchored on `return {"status": "ok"}`; grep likewise; macOS form written out |
| 72 | P2 | 1.3 Labs nav / Lab 3 | "Start each lab on main" vs Lab 3 continuing `feature/ci` (no ci.yml on main yet) | Nav line corrected; Lab 3 opens with `git switch feature/ci` |
| 73 | P2 | 1.3 §4 | Out-of-minutes claim outdated (spending limit → budgets; blocked only without a payment method); 2,000-minute figure untraced; `costAssumptions: "none"` for metered minutes; run estimate 15 vs ~8 | Reworded + budgets link; 2,000 confirmed on github.com/pricing + billing docs; real assumptions line; per-lab run count |
| 74 | P2 | 1.3 Concepts/Lab 1 | Token / least privilege, `${{ }}` / concurrency group, base branch, required check / ruleset undefined; dense browser steps with inconsistent check names | Defined; numbered steps; "CI / test" throughout |
| 75 | P3 | 1.3 | `github.ref` for PRs is `refs/pull/N/merge`; vague "supply-chain" promise; `runner-image` key vs Phase 3's `runner`; setup-python step title; curl `(56)` text and same-line output; squash-merge breaks `branch -d`; `branch -D` exit 1; Done-when couldn't show "only the two fixes"; no `ls-remote` confirm; kept PRs/logs/cache not described; `\s` in BSD grep | All fixed |

## Fix list — 1.2 review (2026-12-12)

Source: `qa`, `cost`, `labs`, `voice` on the 1.2 draft, 2026-12-12. All applied before the first commit.

| # | Pri | Where | Problem | Fix |
|---|---|---|---|---|
| 64 | P1 | 1.2 §9 | Teardown deleted `~/adp-debug-health` without `docker compose down` there → debug container left running on :8000, unremovable via Compose | `compose down` in that folder first |
| 65 | P2 | 1.2 `.dockerignore` | `__pycache__` / `.pytest_cache` only matched the context root → `app/__pycache__` copied into the image | `**/__pycache__`, `**/.pytest_cache` (re-tested: context = 3 files) |
| 66 | P2 | 1.2 Lab 3 | Expected listing missed `.pytest_cache`, one-per-line output | Corrected |
| 67 | P2 | 1.2 `break.sh` | Comment said `down --rmi local` (leaves `orders-api:debug`) | `down; docker rmi orders-api:debug` |
| 68 | P2 | 1.2 confirms | Networks, debug container, `busybox`, `feature/container` branch not checked/declared | Confirms + kept list |
| 69 | P2 | 1.2 Concepts | Exec form, YAML/service, buildx "why", digest packed into one bullet | Explained / split |
| 70 | P3 | 1.2 | Dead/redirected doc URLs (ports, healthcheck, image, licence); `sleep 3` / `sleep 20` too short under load; BuildKit `#N CACHED` reading; fault 2's `8000/tcp`; disk "400 MB" double-counted shared layers | New URLs (checked); `curl --retry`, `compose up --wait`; notes; ≈200 MB |

## Fix list — 1.1 review (2026-12-12)

Source: `qa`, `cost`, `labs`, `voice` on the 1.1 draft, 2026-12-12. All applied before the first commit.

| # | Pri | Where | Problem | Fix |
|---|---|---|---|---|
| 56 | P1 | 1.1 Labs 1–5 | `requirements-dev.txt` never `git add`ed → Lab 5 fresh clone fails ("Could not open requirements file") | Lab 1 step 5 commits both requirements files; verification checks `git ls-files` |
| 57 | P2 | 1.1 Lab 2 | Wrong-folder error quoted as `Error loading ASGI app`; real one is `ModuleNotFoundError: No module named 'app'` | Three start-up errors, one per cause |
| 58 | P2 | 1.1 debug solution | `sort -f` is locale-dependent → "one line added" check could fail | `LC_ALL=C sort -f` |
| 59 | P2 | 1.1 prereqs | No `git -C ~/aws-devops-course pull` (0.1 clones with `--depth 1`) | Added |
| 60 | P2 | 1.1 Concepts/Labs | Python new since 0.4 unexplained: decorators, type hints, classes/inheritance, `**`, `yield`; fixture/monkeypatch had no "why"; `--host` unexplained but in self-check | Explained at first use; worked examples for `**` and monkeypatch |
| 61 | P2 | 1.1 Labs 1, 2, 4 | No confirm after stopping uvicorn; Lab 1 didn't declare key/repo kept | `ss` / `lsof` confirms; "kept on purpose" list |
| 62 | P3 | 1.1 | 422 name (RFC "Unprocessable Content" vs uvicorn "Unprocessable Entity"); `python -m pytest` reason; dead pydantic link; "every later module extends it" (2.1 doesn't); locale-dependent `ls | grep "No such file"` confirms; instruction comment inside a code block; `pip` unpinned | Fixed / cited (RFC 9110, pytest usage, FastAPI body-fields); `[ ! -e ]` confirms; pip 24.0 recorded in §10 (not in `toolsPinned`: the schema reads a two-part version as floating) |
| 63 | P3 | MAPPING, CONTRACT | MAPPING said `httpx`; CONTRACT tree lacked `requirements-dev.txt` / `README.md`; local 3.12.3 vs container 3.12.16 unstated | Updated |

## Fix list — 0.6 review (2026-12-12)

Source: `qa`, `cost`, `labs`, `voice` on the 0.6 draft, 2026-12-12. All applied before the first commit.

| # | Pri | Where | Problem | Fix |
|---|---|---|---|---|
| 45 | P1 | 0.6 §7 + `solutions/self-check.md` | `list-object-versions` query used ``\` `` inside a code span: garbled on the page, JMESPath error if copied | Fenced `bash` blocks, plain backticks |
| 46 | P2 | 0.6 §7 vs 0.5 | Re-running "doesn't count" contradicted 0.5's "wait 60 s and re-run" | Reworded: fine by hand for a one-off; a script must wait by itself |
| 47 | P2 | 0.6 §7 / new-terminal tip | `eval "$(./build.sh)"` during the debugging lab relaunches the instance and hides the bug; `$BUCKET`/VPC ID not derived | Explicit "don't run build.sh" + two derive lines |
| 48 | P2 | 0.6 Lab 5 | Expected "nothing to do", which only the reference prints | Expect exit 0 and no deletes |
| 49 | P2 | 0.6 Lab 2 | No create/`chmod +x` step before "run it twice"; contract item too dense; no worked example | Start-the-file step; contract split; labelled lookup-or-create example (security group) |
| 50 | P2 | 0.6 §4 | S3 request and data-out figures untraceable | Unit prices stated |
| 51 | P2 | 0.6 Labs 2/4, §9 | Teardown confirmations missing bucket / key checks; §9 summary diverged from G5 | Confirms added; §9 defers to G4–G6 as written |
| 52 | P2 | 0.6 Lab 5 | G7 Tag Editor: no why, no path, no UI date; G5 volume check is account-wide | Explained + dated; warning added |
| 53 | P3 | `solutions/build.sh` | Temp files left on failure; log upload could race `tee`; silent exit if `curl` fails; ENI untagged; instance lookup not VPC-scoped | `trap`; restore stderr + flush; `|| true`; `network-interface` tag spec; `vpc-id` filter |
| 54 | P3 | `gate-rules.md` G6 | `sed "s/^/$r\t/"` prints a literal `t` on macOS | Space instead of `\t` |
| 55 | P3 | various | "Phase 1" teaser; `set -e` tip overstated; undated GitHub UI; weaker citations; self-check Q1 had no capstone hook | Reworded / dated / cited (API_DeleteSecurityGroup, API_DeleteBucket, AL2023 Python) |

**Open after this pass (needs the human run):** the real `DependencyViolation` timing (the mock can't show it), `network-interface` tag on real AWS, AL2023 console output showing user-data `set -x` lines, CloudShell exit code 28, tagging-API lag after delete, `DynamicUser` on AL2023.

## Backlog from AUDIT.md (reconciled 2026-12-16)

The audit was written against the legacy single-page course. The rewrite (0.0–3.6) closed most of it. Each item now says where it was closed; **open** items need a human run.

### P1 — Learner level and hard blockers (AUDIT §5 🔴)
- [x] B1 Target the no-AWS learner, not a Solutions Architect: CLAUDE.md "Target learner"; no module assumes it (grep: 0); the legacy page is archived
- [x] B2 AWS account creation: 0.0
- [x] B7 / B8 Identity Center and `aws sso login`: **superseded**. The course uses an IAM admin user with `aws login` (fix list #1, 0.0, 1.4 credentials export)
- [x] B10 `jq`: never needed locally; used only in `release.yml` on the runner, where it's preinstalled (2.5)
- [x] B11 VPC, subnets, AZs, CIDR, public vs private before any AWS build: 0.2, 0.5
- [x] B13 IAM policy semantics and evaluation logic, cited: 0.5; the Phase 0 gate's E1
- [ ] B15 Every lab run against a real account once: **open**, fix list #25 (all 28 modules `lastVerified: null`)

### P2 — Verification
- [x] Last-verified block in every module: 28/28 have section 10 and `lastVerified` in front-matter
- [ ] Re-capture sample outputs from real runs: **open**, with B15
- [x] The 10 claims in AUDIT §6: checked in the module reviews as each topic was written (OIDC `sub` format 1.5; action versions per module; Trivy CVE 3.2; TLS policy 3.6; ECS-native blue/green 2.6; `use_lockfile` 2.2; SNS 2.8; pricing with dates per module). Re-confirm on the human run

### P3 — Cost and teardown (AUDIT §4.2)
- [x] "If you skip teardown: $X/day" with pricing assumptions and dates: 28/28 modules
- [x] Teardown and a confirmation command for every resource-creating lab: every module's section 9 (`hasTeardown: true`); reviewed by the cost agent per module
- [x] Alarms, SNS and dashboard teardown (2.8); secrets and the recovery window (3.2)
- [x] By-hand ECS teardown, ARN lookups, security-group deletion via CLI: 2.1
- [x] Final teardown: IAM roles, OIDC provider, hosted zone, versioned state bucket, in a safe order: 3.6 section 9 (with 1.5 and 2.2)
- [x] No ECS service left running by default: CLAUDE.md rule; every module ends with `teardown.sh`; `cost_report.py --leftovers` (3.6)

### P4 — Version pins (AUDIT §4.1)
- [x] `pip-audit`, `bandit`, `checkov` pinned in CI and locally: 3.2 (`requirements-security.txt` frozen)
- [x] Terraform CLI pinned (`terraform_version: 1.17.2`, `required_version = "~> 1.17.0"`): 1.4, CONTRACT §4
- [x] Tested versions for the app's Python packages: `app/requirements.txt` and `requirements-dev.txt`, every dependency pinned with `==` (1.1; 3.3 for the tracing packages)
- [x] AWS CLI installer and base image pinned (`awscli-exe-linux-*-2.33.14.zip` in 0.0; `python:3.12.16-slim` in 1.2)
- [x] Runner image: `ubuntu-24.04`, never `ubuntu-latest` (1.3 explains why)
- [x] Checkov counts: 3.2 says not to compare counts across versions; Checkov pinned to 3.4.5

### P5 — Consistency
- [x] Region: **D4 decided 2026-12-16**, `us-east-1` only, stated in every lab (CLAUDE.md; 0.5 explains why)
- [x] "UI as of <date>" on console steps, CLI-first: checked by qa per module
- [x] Forward references: none found by qa in any module; **D6 decided 2026-12-16** (ban stays, generic signposts only)
- [x] The secret-ARN example that contradicted "never type it": gone (grep `AbCdEf`: 0)
- [x] Answer keys: `solutions/self-check.md` in all 28 modules; gate keys in `solutions/assessments/`

### P6 — Friction (AUDIT §5 🟠/🟡)
- [x] B3 non-Windows path and WSL virtualization note · B4 Linux permissions · B5 SSH prompts · B6 Docker checks: 0.1; B9 ARM CLI installer: 0.0's installer table
- [x] B12 `ecsTaskExecutionRole` steps: 2.1 · B14 teardown ordering and `DependencyViolation`: 0.5, 0.6
- [x] B16 domain alternative: HTTP on the ALB's name by default (D5), HTTPS as 3.6's optional lab · B17 region: D4 · B18 HCL features explained: 1.4, 2.2, 3.6 (dynamic blocks) · B19 `TFVARS_COMMON`: **not applicable** (the rewrite has no such variable)
- [x] B20 versioned bucket deletion: 2.2 section 9 · B21 CIDR `/32`: 0.2 · B22 drill flag steps: 2.6 · B23 Trivy without a local install (pinned container image): 3.2 · B25 GitHub UI dates: per module

## Moved to Phase 3

| From (legacy) | Content | → Phase 3 home | Logged |
|---|---|---|---|
| M2 W2–W3 | Separate env dirs, staging, prod-as-plan, promotion | 3.1 Multi-env Terraform | ✅ rewritten 2026-12-16 (session 23) |
| M3 W3 | Production-environment approvals | 3.1 (`require_approval` per env) | ✅ 2026-12-16 |
| M5 W1–W4 | Threat model, secrets, scanners + gates, Checkov, fail-a-gate | 3.2 DevSecOps | ✅ updated 2026-12-16 |
| M6 W1–W4 | Audit, hardening, failure matrix, multi-env rebuild, EKS note, full `cost_report.py`, presentation | 3.6 Phase 3 capstone | ✅ written 2026-12-16 (session 24) |

## Keep (AUDIT §7)

Network drill (M1 §1.5), 0.3b error table, M5 fail-a-gate demos, M3 failure injection + probe log, troubleshooting tables, honesty rules, no-NAT design rationale, Months 1–5 answer keys.

## Session log

| Date | What was done | Verified | Next |
|---|---|---|---|
| 2026-11-17 | CLAUDE.md saved; AUDIT.md written; template, dirs, subagents, PROGRESS.md created | Files exist; no content written | Decide D1 |
| 2026-11-17 | Phase 0 entry diagnostic (12 Q + 3 tasks), gate rules (placement + exit gate), answer keys in `/solutions/assessments/`. Proposed P0-M01…M09 numbering (feeds D1). | T1 + T2 local steps dry-run on WSL 2; AWS CLI flags checked via `aws help`; no real-account run | Human run of diagnostic; qa pass on citations; confirm module order in D1 |
| 2026-11-17 | Module 0.0 written + labs/cost/qa reviews applied; MAPPING.md (Stage 4) approved; Phase 2 exit contract; Phase 3 modules 3.1–3.5 with incident labs + solutions | bash -n on all scripts; CLI flags via `aws help`; tool versions from registries; scanner binaries NOT run (download blocked) | Human run of 0.0; assessment renumbering; qa/labs/cost agents on Phase 3 |
| 2026-11-17 | Course-wide qa (×2) + cost review; prioritized fix list; fixes A–I committed module by module | All bash blocks `bash -n`; versions from registries; no AWS calls | Fix list #25 (human run + live prices) |
| 2026-11-17 → 2026-11-20 | Sessions A–C approved (`1a0e80e`); module 0.1 (`020cf2e`); integration checklist (`96631e4`); modules 0.2–0.5 (`bbad1b4`) | `bash -n`; local dry runs; no AWS | Review 0.2–0.5 |
| 2026-12-12 | qa ×4 / cost / labs ×2 / voice review of 0.2–0.5; fixes #31–#44 applied | `bash -n` all scripts; 0.2 install + subnet-calc in Docker; 0.3 check.sh 5 cases; 0.4 Labs 1–5 vs stub with locked deps; 0.5 vpc-up failure path with stub `aws`; site build: 22 warnings, same as before (all `lastVerified: null` / missing 0.6, 2.9 / no SITE_URL); no AWS or GitHub calls | PR → main; session 6 = 0.6 capstone |
| 2026-12-12 | PR #6 merged (0.1–0.5). Module 0.6 written (`orders-api` stdlib app + systemd unit, `build.sh` contract + reference, teardown draft for the debugging lab, evidence/write-up templates); qa/cost/labs/voice review, fixes #45–#55; gate-rules + exit key aligned (port 8000, `orders-api`) | App run locally; `build.sh` / draft / fixed teardown against moto 5.2.7 (idempotent, user data byte-identical, `BucketNotEmpty` reproduced, clean teardown); `bash -n`; site build 18 warnings (0.6 adds only `lastVerified: null`, and clears five Phase 3 "0.6 missing" ones); no AWS or GitHub calls | PR; human run of Phase 0 |
| 2026-12-12 | PR #7 merged (0.6). Module 1.1 written: `aws-devops-platform` repo, FastAPI `orders-api` (`/health`, `/version`, `GET`/`POST /orders`), pytest with fixtures, two-file pinned lock (`httpx2` instead of deprecated `httpx`), "works on my machine" debugging lab; qa/cost/labs/voice review, fixes #56–#63; MAPPING + CONTRACT aligned | Lab 1 lock generation reproduced; fresh pip-24.0 venv identical; 9 tests pass; all curl/422 outputs checked; debug lab end to end; labs agent ran every lab with a bare-repo origin (found #56); git flow replayed after the fix; site build: 1.1 adds only `lastVerified: null`; no GitHub calls | PR; module 1.2 |
| 2026-12-12 | Module 1.2 written on `feat/module-1.2` (stacked on 1.1): Compose/buildx apt pins, Dockerfile on `python:3.12.16-slim` (non-root uid 10001, cache-ordered), `.dockerignore` with build-context demo, `compose.yaml` with Python healthcheck, legacy network drill kept, curl-less healthcheck debugging lab; qa/cost/labs/voice review, fixes #64–#70 | Built + ran with Docker 29.1.3 (legacy builder, Compose v5.8.1; pinned compose 2.40.3 / buildx 0.30.1 not installable without sudo, download denied); every curl, drill fault and debug step observed; `.dockerignore` fix re-tested; session's dangling images removed | PR; module 1.3 |
| 2026-12-12 | PRs #8 (1.1) and #9 (1.2) merged. Module 1.3 written: `ci.yml` (test job on Python 3.12.16 with pip cache; image job `needs: test` with build + smoke test; `permissions: contents: read`, concurrency, timeouts; checkout/setup-python @v7, ubuntu-24.04), red-build lab, two-stage debugging lab (base-branch filter, missing requirements file); qa/cost/labs/voice review, fixes #71–#75 | Job commands run in `python:3.12.16-slim` and local Docker; debug-lab errors captured; action inputs checked against `action.yml` @v7; Python 3.12.16 in the runner manifest; free-plan rulesets public-only and 2,000 minutes confirmed in GitHub docs/pricing; labs agent replayed every git step with a bare origin; no real Actions run | PR; module 1.4 |
| 2026-12-12 | PR #10 merged (1.3). User decisions: 1.4/1.5 split (ECR in 1.4, OIDC in 1.5); user installed Terraform 1.17.2 for verification. Module 1.4 written: `infra/bootstrap` (ECR repo + lifecycle policy, default tags, `~> 1.17.0` / `~> 6.73`, reference lock pins aws 6.75.0), export-credentials bridge for `aws login`, plan-reading, drift, destroy/rebuild, lost-state + `import` debugging lab; voice + cost reviews applied (#76–#78); qa + labs stopped | `fmt`/`init`/`validate` on the reference; plan/apply/drift/replace/lost-state/import/destroy against moto 5.2.7; `break.sh` smoke-tested; no real AWS | Commit + PR; re-run qa + labs on 1.4; module 1.5 |
| 2026-12-13 | PR #11 merged (1.4). Module 1.5 written: OIDC provider + `gha-deploy` role (trust: this repo on main, immutable subject with IDs; ECR push-only) in `infra/bootstrap`, IDs step + `publish` job (OIDC, `sha-<12>` tags) in `ci.yml`, policy-simulator boundary lab, trust-policy drift debugging lab; CONTRACT note (main-only trust in 1.5); short qa/voice/cost, fixes #79–#83 | GitHub/AWS docs checked (immutable sub, contexts, id-token, thumbprint, ECR push actions, action inputs); `terraform validate`; moto apply (5 added), trust/policy output, `break.sh` → plan drift → apply; simulator not supported by moto; no real AWS / Actions run | PR; labs replays 1.4–1.5; module 1.6 |
| 2026-12-13 | PR #12 merged (1.5). Module 1.6 + Phase 1 gate written (`d0ebed5`): `assessments/phase-1-gate.md` (A–D; Gate C P1–P7: published image reports its own `sha-…`, no drift, no keys/state in Git, role boundaries, registry size, account clean incl. all regions), rubric `solutions/assessments/phase-1-exit-gate-key.md`, module labs (version build-arg, ECR pull, evidence, README), ARG-without-ENV debugging lab; short qa/voice/cost, fixes #84–#88 | ARG/ENV behaviour and the debugging lab run with Docker 29.1.3; ci.yml parses; P6 ARN `sed` and ECR-login grep tested on samples; no real AWS / Actions / ECR pull | PR; labs replays 1.4–1.6; human runs; Phase 2 |
| 2026-12-13 | PR #13 merged (1.6). Module 2.1 written: CLI-only ECS on Fargate in 0.5's no-NAT VPC (`vpc-up.sh --public-only`, `COURSE_PHASE=2`): SG-to-SG rule, log group, execution role, cluster, task definition, `run-task` vs service, ALB + target group + listener, self-healing and scaling, `p2-env.sh` re-entry and `teardown-byhand.sh`; SG-revoked debugging lab; Fargate/ALB prices from the AWS price list; short qa/voice/cost, fixes #89–#92 | moto dry run of every lab command except `run-task` (moto can't run Fargate tasks), debug break + fix, teardown + all confirms; rewritten teardown re-tested; no real AWS | PR; module 2.2 |
| 2026-12-13 | PR #14 merged (2.1). Module 2.2 written per CONTRACT §1/§2/§4/§5: state bucket in `bootstrap`; `modules/network`, `modules/ecs-service` (ECS controller, `container_env`/`container_secrets`), `envs/dev` with S3 backend + `use_lockfile`; `scripts/teardown.sh` + `check_tags.py`; stale-lock debugging lab; short qa/voice/cost, fixes #93–#98 | `fmt`/`init`/`validate`; moto: state bucket, S3 backend, 23-resource apply, Lab 4 plan, lock + force-unlock, destroy; found and fixed the inactive-task-definition teardown gap; strict `check_tags` re-tested (1/0/2); mock-only plan diffs noted; no real AWS | PR; module 2.3 |
| 2026-12-13 | PR #15 merged (2.2). 2.2 labs replay done by the author against moto, using code blocks extracted from `module.md` verbatim: Lab 1 bucket; Lab 2 network-only outputs (7 to add, state remote only); Lab 3 typed snippet (16 to add, contract outputs; `LOG_LEVEL` absent until Lab 4); Lab 4 revision 2 with `LOG_LEVEL`; debugging lab lock + force-unlock; Lab 5 teardown (both inactive revisions deleted, exit 0), rebuild, teardown again, git stages no state | moto only | 2.3 |
| 2026-12-15 | PR #20 merged (2.7). Module 2.8 written (user decision: incident drill = a hand-deleted security group rule, found as drift): `modules/monitoring` (SNS topic + email, `orders-dev-5xx` Target+ELB 5xx, `orders-dev-no-healthy-targets` over both target groups with warm-up, dashboard), `alert_email` via `TF_VAR_alert_email` / `ALERT_EMAIL` secret, 4 read actions, `tf_plan.sh` / `teardown.sh` updates, runbook alarm sections + blameless incident template; CONTRACT §4/§6 and 3.1's monitoring cost (4 alarm metrics) updated; qa/cost/voice reviews, fixes #120–#122 | `fmt` + `validate` (envs/dev) pass; mock-provider `terraform test` of the module (names, both target groups, widgets, email validation); both `break.sh` against moto; alarm/Logs/Insights prices from the AWS price list; no real AWS or GitHub | Commit + PR; 2.9 |
| 2026-12-16 | Module 2.9 + Phase 2 gate written (user decisions: Cost Explorer CLI cost report with tag activation + backfill, two sittings ≥ 24 h; clean-room = fresh clone + `env -i` shell, dev only, bootstrap kept; written one-page summary; debugging lab = untagged Elastic IP in us-west-2): `assessments/phase-2-gate.md` (A–D; R1–R6, T1–T6, K1–K4; E1–E3 + 5 ADRs + summary + README), rubric, templates (evidence, README section, ADR + worked example, cost, summary), `labs/cost/sum_groups.py`, `break.sh`; CONTRACT §1 docs tree + account state; MAPPING 2.9 row; qa/cost/voice reviews, all P1/P2 fixed (#123 open: real CE output/service names, whether tag/backfill calls bill, where auto-assigned public IPv4 lands in CE) | `sum_groups.py` on sample responses (multi-month, estimated, empty, bad input); `break.sh` + section 9 release loop against moto 5.1.4 (allocate with tags, refuses re-run, region loop finds it, release → 0); CE/EC2 flags vs the aws-cli 2.33.14 model; site build: 2.9 only warns `lastVerified: null`; no real AWS or GitHub | Commit + PR; session 22 |
| 2026-12-16 | Session 22, contract reconciliation: overlaid all 1.1–2.9 reference solutions into the end-of-Phase-2 repo and checked CONTRACT §1–§6 against it. Fixed: `ci.yml`/`terraform.yml` triggers; bootstrap state local, ECR lifecycle (30 `v*` / 10 `sha-*` / untagged 7 d), `gha-deploy` scope; `ORDERS_API_KEY` not in Phase 2 (**user decision: moves to 3.2**); provider lock 6.75.0; missing `ecs-service`/`envs/dev` inputs; §5 bring-up = README sequence incl. `-backend-config`, `TF_VAR_alert_email`, `approve.sh`; §6 deploy alarm + green task. New §7: reconciliation log + Phase 3 to-do C1–C9 (PR jobs on `gha-deploy` fail: must use `gha-plan`; `init` without backend; no approval → ROLLBACK; per-env IAM scope; CLI pin 2.34.49 …). MAPPING M-8a and 2.6 rows updated | File-level diff of the overlay vs §1; variables/outputs/lifecycle/trust/tags grepped from the overlay; Phase 3 searched for every changed item; no AWS | Commit + PR; session 23 |
| 2026-12-16 | Session 23, Phase 3 fix-up: qa review of 3.1–3.5 against the end-of-Phase-2 overlay, fixes, second qa pass, fixes. 3.1 rewritten (staging from dev's files via `versions.tf` key + `var.env`, committed `terraform.tfvars`, promote a `v*` release through `release.auto.tfvars`, `tf_plan.sh` plans promotion files, `gha-plan` reads all envs, plan/drift matrix); 3.2 C1 (app `x-api-key` check + tests, reference solution), gha-plan policy job, secrets in every env (off), CI may describe secrets; 3.3 rewritten (see #125); 3.4/3.5 updated; Phase 2 `approve.sh` bug fixed (#124); CONTRACT §7 status | pytest 23 passed (key check; tracing off/on); OTel set resolved + `pip check` in a fresh venv; `terraform fmt -check` + `validate` (1.17.2, aws 6.75.0) on the 3.3 dev env with slo + tracing and on 3.5 ops-hosts; `tf_plan.sh`, `error_budget.py`, `approve.sh` against stub CLIs; ContinueServiceDeployment params from the ECS API docs; site build: only `lastVerified` warnings; no real AWS or GitHub | Commit + PR; session 24 |
| 2026-12-16 | Session 24, module 3.6 + Phase 3 gate (course completion) written: `assessments/phase-3-gate.md` (A–D; R1–R6 multi-env clean room, F1 failure matrix ≥ 8 real rows, F2 state-restore drill, T1–T4, K1, optional H1–H3), rubric, 7 templates, `cost_report.py` + 8 tests, `labs/state-drill` root, `debug-missing-image/break.sh` (+ `tf_plan.sh` ECR check as the fix), HTTPS track (module `https`, `ecs-service` `certificate_arn`, redirect, alias, `app_url`, mock-provider test); MAPPING B-1b scope recorded; qa/cost/voice reviews and fixes (#126) | pytest 8 passed (cost_report); `terraform fmt`/`validate` on state-drill and the dev env with HTTPS; `terraform test` 2 passed (HTTP default, HTTPS with a domain); `tf_plan.sh` ECR check and `break.sh` against stubs/scratch repo; pip-audit on the row-7 pin; site build: only `lastVerified` warnings; no real AWS or GitHub | Commit + PR; human runs |
| 2026-12-16 | Session 25, decisions and trackers. **D4** `us-east-1` only (CLAUDE.md rule; 0.5 explains why); **D6** forward-reference ban stays, generic signposts allowed (CLAUDE.md); **D8** no week count: the home page sums `timeEstimate` (188.5–246.5 h, 28 modules; ≈ 19–25 weeks at 10 h/week, 32–42 at 6 h/week) and shows hours per phase; legacy `index.html` archived at `/legacy/` with a banner and `noindex`, unlinked from the footer. Previous/next module links added. `PROGRESS.md` AUDIT backlog reconciled (2 items open, both human runs); `CURRICULUM_INTEGRATION_CHECKLIST.md` rewritten with evidence per item; README notes updated | Local build (29 warnings: 28 × `lastVerified`, no `SITE_URL`); rendered home-page hours and pager checked in `_site`; secret/account-ID grep (placeholders only) | Commit + PR; human runs |
