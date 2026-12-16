---
phase: "phase-3"
moduleId: "3.6"
title: "Phase 3 capstone"
goal: "Prove the whole platform from the outside: rebuild it from your README, break and restore it on purpose, report its cost, and present it."
timeEstimate: "18-26h"
costEstimate: "<$3"
costAssumptions: "us-east-1, on-demand, no free tier; per env ≈ USD 0.055/h + monitoring USD 3.50/month + burn-rate alarms USD 2.20/month (Phase 2 contract §6, 3.3; author's figures 2026-11-17, not yet checked); dev ≈ 9-12 h, staging ≈ 5-6 h; green task ≈ USD 0.005 × ≈ 15 deployments; Secrets Manager USD 0.40/secret-month for ≤ 1 day; Cost Explorer USD 0.01/request × ≈ 6; SSM Standard parameter free; GitHub Free Actions minutes; optional HTTPS track (not in the total): domain USD 3-15+/year by TLD, charged at once, non-refundable + hosted zone USD 0.50 per month or part (Route 53 pricing pages, to check); if you skip teardown ≈ $3.02/day"
lastVerified: null
prerequisites: ["3.1", "3.2", "3.3", "3.4", "3.5"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "terraform": "1.17.2"
  "hashicorp/aws": "6.75.0"
  "aws-cli": "2.34.49"
  "python": "3.12.16"
  "pytest": "9.2.0"
  "runner": "ubuntu-24.04"
---

# Phase 3 · Module 3.6 — Phase 3 capstone

## 1. Goal

Prove the whole platform from the outside: rebuild it from your README, break and restore it on purpose, report its cost, and present it.

## 2. Prerequisites

- **Modules:** all of Phase 3, which means everything before it too: [3.1](../01-multi-env-terraform/module.md), [3.2](../02-devsecops/module.md), [3.3](../03-observability-slos/module.md), [3.4](../04-kubernetes-eks/module.md), [3.5](../05-ansible/module.md). Your repo has three env directories, the promotion files, `security.yml`, `promotion-gate.yml`, the `slo` module, and every Phase 2 piece; the EKS cluster and the Ansible hosts are **down**.
- **Used directly:** the 2.9 gate's clean-room rebuild, rebuild log and ADR format ([2.9](../../phase-2/09-phase-2-gate/module.md)); the drills and break scripts of 2.6, 2.8, 3.2 and 3.3.
- **Tools:** AWS CLI 2.34.49, Terraform 1.17.2, Python 3.12 with your app venv (`.venv`, 1.1), and something that records your screen with your voice (any free recorder; your phone pointed at the screen works).
- **Access:** your AWS account (admin profile `p0-admin`), GitHub, the alarm inbox. For the optional HTTPS track: a domain you control, or a few dollars to register one.

**This module is the course-completion gate.** The gate itself, all four parts (A–D) and every check, is in [`assessments/phase-3-gate.md`](../../../assessments/phase-3-gate.md). Keep it open. If one part doesn't pass, fix only that part and re-check it; parts that already passed still count. Most learners re-check at least one part, often the mock review. That's normal: it's what the study list is for.

> **Several sittings.** Nothing here needs to run overnight. End every sitting with section 9's teardown, and check `python3 scripts/cost_report.py --leftovers` (Lab 2) before you close the laptop.

## 3. Time estimate

**18–26 hours**, over 4–6 sittings, plus 2–3 hours if you do the optional HTTPS track.

| Lab | Time |
|---|---|
| 1 — Audit the platform, record Phase 3's decisions | 2–3 h |
| 2 — `cost_report.py`: what it cost, and what's left | 1–1.5 h |
| 3 — Multi-environment clean-room rebuild (R1–R6) | 3–4 h |
| Debugging lab | 1 h |
| 4 — The failure-test matrix (F1) | 4–6 h |
| 5 — Recovery drill: restore lost state (F2) | 1–1.5 h |
| 6 — Optional: HTTPS on your own domain | (2–3 h) |
| 7 — Present it: README, demo video, mock review | 6–9 h |

## 4. Cost estimate

**Under USD 3** (about USD 1.10–1.50, the sum of the table) if you end every sitting with the teardown, without the optional HTTPS track and without Gate B re-runs.

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| `dev` env (ALB + 1 task + 3 public IPv4) | **yes, every hour it's up** | ≈ USD 0.055/h (Phase 2 contract §6) | ≈ 9–12 h (Labs 3, 4, 7 and the debugging lab; +2–3 h with Lab 6) | ≈ USD 0.50–0.66 |
| `staging` env (same shape) | **yes** | ≈ USD 0.055/h | ≈ 5–6 h (Lab 3, the debugging lab, the demo recording) | ≈ USD 0.28–0.33 |
| Monitoring + burn-rate alarms per env (2.8, 3.3) | **yes**, prorated | USD 3.50 + 2.20 per env-month | ≈ 20 env-hours | ≈ USD 0.16 |
| Green task during blue/green deployments | yes, while both run | ≈ USD 0.005 per deployment | ≈ 15 (bring-ups, matrix rows, the demo) | ≈ USD 0.08 |
| Secrets Manager secret (the deleted-secret row) | **yes**, prorated | USD 0.40 per secret-month | ≤ 1 day | ≤ USD 0.02 |
| SSM Standard parameter (recovery drill) | — | free | minutes | USD 0 |
| Cost Explorer requests | per request | USD 0.01 (0.0's figure) | `cost_report.py`: 2 per run × ≈ 3 | ≈ USD 0.06 |
| CloudWatch `GetMetricData` (`sli.sh`, `error_budget.py`, the dashboard) | per metric requested | USD 0.01 per 1,000 metrics | a few thousand | < USD 0.05 |
| Gate B re-runs (only if an output is missing) | the module's own resources | that module's section 4; **EKS (3.4) ≈ USD 0.23/hour** | 30–90 min each | 3.4's: ≈ USD 0.25 each |
| GitHub Actions minutes | only while running | GitHub Free | ≈ 6–8 PRs with security, plan matrix and Deploy runs | ≈ 150–250 min, USD 0 |
| **Optional HTTPS track** (Lab 6, not in the total) | **yes** | domain: USD 3–15+ per year depending on the ending (`.click`, `.link` low; `.com` about USD 15), **charged at once and not refundable**; auto-renew is on by default and the renewal price can differ; hosted zone USD 0.50 for each month (or part of one) it exists; ACM public certificate free | 1 year; kept or deleted at the end | USD 3–15 + 0.50/month |

- **Pricing assumptions:** Region `us-east-1`; on-demand; no free tier; per-env figures from the Phase 2 contract §6 and 3.3 (author's figures as of 2026-11-17, **not yet checked**); domain and hosted-zone prices from https://aws.amazon.com/route53/pricing/ (author's figures, **to check**: domain prices change by ending).
- **Total if you follow teardown:** under USD 3.
- **If you skip teardown: ≈ USD 3.02/day** with dev and staging up (2 × (0.055 × 24 + 3.50/30 + 2.20/30) = 2 × 1.51). Add ≈ USD 0.41/day per env left in the middle of a paused deployment (its green task), USD 0.013/day for the row-6 secret, and USD 0.50/month for a hosted zone you keep.
- **Kept after the course (bootstrap):** ECR at USD 0.10/GB-month × at most 30 releases + 10 builds of ≈ 0.1 GB each ≈ USD 0.40/month at most; the state bucket ≈ USD 0; the billing alarm ≈ USD 0.10/month (0.0; free within CloudWatch's free tier).

## 5. Concepts

> Little here is new: this module is where you prove what you built. Each concept is used straight away.

### An honest audit beats a long feature list

- **Problem it solves:** a portfolio that claims everything is believed for about one interview question. "Implemented" with no evidence, or "tested" when it was tested once on a different day, falls apart under "show me".
- **How it works:** score every capability against four labels, and attach evidence to the first:
  - **implemented and tested**: you ran it, and you can point to the output, a green check or a failure-matrix row;
  - **implemented, not fully tested**: the code exists, but you never saw it work end to end;
  - **designed, not implemented**: you know how you'd do it (often an ADR);
  - **planned**: on the list.

  Every gap becomes a GitHub issue. An interviewer trusts "here's what's missing and the issue for it" far more than a page with no gaps.
- **Applied in:** Lab 1, and the README in Lab 7.

### A failure-test matrix: break it on purpose, time the recovery

- **Problem it solves:** "we have alarms and rollbacks" is a claim. Whether they fire, who they reach, and how long users suffer is only known by causing the failure.
- **How it works:** for each kind of failure, cause it on purpose and record five things:
  - how you caused it;
  - what detected it, and after how long;
  - who or what was told;
  - how it recovered, and whether that was automatic;
  - the minutes from cause to detection, and from detection to recovery.

  A row where nothing detected the failure is the most useful row in the table: it shows a gap you found before users did. Read your alarms before Lab 4, and predict which rows they'll miss.
- **Applied in:** Lab 4.
- **Source:** Google SRE book, "Testing for Reliability" — https://sre.google/sre-book/testing-reliability/

### Recovery: know what holds state, and practise the restore

- **Problem it solves:** "it's backed up" means nothing until someone has restored from it. The app keeps orders in memory, so its data is gone at every restart by design (1.1). What this platform can't lose is everything that *describes* it:
  - **Terraform state:** which real resources the code owns;
  - **images:** the exact bits of every release;
  - **secrets:** the API key;
  - **configuration:** the repo itself;
  - **DNS and certificates,** if you do the HTTPS track.
- **How it works:** for each, write down where it lives, what protects it (S3 versioning, ECR immutability and lifecycle, Secrets Manager's recovery window, Git), and the exact restore command. Then practise the scariest one: losing a state file. The state bucket is **versioned** (2.2). Deleting an object doesn't erase it: S3 puts a **delete marker** on top, a placeholder that makes the object look gone, and every earlier version stays underneath. Overwriting works the same way. Copying an old version back on top restores it.
- **Applied in:** Lab 5.
- **Source:** https://docs.aws.amazon.com/AmazonS3/latest/userguide/RestoringPreviousVersions.html

### HTTPS: a certificate, a name, and a redirect (optional track)

- **Problem it solves:** over plain HTTP, anyone between the user and your load balancer (public Wi-Fi, an ISP) can read and change every request, API key included. Browsers mark HTTP sites "Not secure".
- **How it works:** three pieces:
  - **A name you control:** `dev.<your-domain>`. Its DNS records live in a Route 53 **hosted zone**: the zone's name servers are the *authoritative* servers you met in 0.2, the ones that answer for your domain. An **alias record** is Route 53's own record type that points a name at an AWS resource. It's free to query, and it follows the load balancer when its addresses change, which a plain `A` record with a fixed IP can't do.
  - **A certificate for that name:** from AWS Certificate Manager (ACM), free. ACM must check you control the name before it issues one. It gives you a `CNAME` record with a random name and value; only someone who controls the zone can publish it, so when ACM sees it, the check passes. Terraform creates that record. While the certificate is in use (on your load balancer) and the record stays, ACM renews it by itself before it expires.
  - **A listener on 443 that holds the certificate,** with port 80 answering every request with a permanent redirect (`301`) to `https://`.

  With blue/green (2.6), users reach the app through a listener **rule**, and each release moves that rule's traffic from blue to green. With HTTPS, the rule must sit on the 443 listener instead of port 80. Terraform can't move a rule to another listener: it deletes it and creates a new one. During a deployment that would cut users off, so you switch HTTPS on while the env is down.
- **Applied in:** Lab 6.
- **Sources:** https://docs.aws.amazon.com/acm/latest/userguide/dns-validation.html · https://docs.aws.amazon.com/elasticloadbalancing/latest/application/create-https-listener.html · https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/resource-record-sets-choosing-alias-non-alias.html

### Presenting: show, don't tell

- **Problem it solves:** reviewers spend minutes, not hours. A reviewer with ten minutes reads the top of the README and maybe watches a video; they rarely open folders.
- **How it works:** three layers, each pointing to the next:
  - **the README's top half,** for anyone: what it is, a diagram, what works, and how you know;
  - **a demo video under five minutes** that shows the system doing its job, failures included;
  - **the engineering detail,** for whoever asks: ADRs, runbook, failure matrix, cost.

  A **mock review** (a 30-minute practice interview on your own project: the demo, a few minutes on it, then about 20 minutes of questions) is where you find the questions you can't answer yet, before an interviewer does.
- **Applied in:** Lab 7.

## 6. Labs

> **Region:** `us-east-1` for every lab (the leftovers sweep checks every region).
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
> **Templates:** `~/aws-devops-course/phases/phase-3/06-capstone/labs/templates/`. **Reference solution:** `…/06-capstone/solutions/aws-devops-platform/` (`scripts/cost_report.py`, `tests/scripts/`, `infra/modules/https/`, and `infra/modules/ecs-service/` with the HTTPS changes).
>
> **The rule from Phase 2 still holds:** don't merge to `main` while you're bringing an env up or tearing one down, and only merge infrastructure changes while dev is down.

### Lab 1 — Audit the platform, record Phase 3's decisions

- **Region:** none (your repo and GitHub).
- **Task:** score every capability of your platform with the four labels, open an issue for every gap, and write the four Phase 3 ADRs.

```bash
git switch main && git pull && git switch -c docs/capstone-audit
mkdir -p docs/adr
T=~/aws-devops-course/phases/phase-3/06-capstone/labs/templates
cp "$T/audit.md" docs/audit.md
for n in 0006-environments-and-promotion 0007-secrets-outside-state 0008-burn-rate-alerting 0009-ecs-over-eks; do
  cp ~/aws-devops-course/phases/phase-2/09-phase-2-gate/labs/templates/adr-template.md "docs/adr/$n.md"
done
```

**1. The audit.** `docs/audit.md` lists twelve areas: architecture, infrastructure, HTTPS, delivery, artifacts, identity, observability, releases, security, recovery, operations, presentation. For each area, write what your repo has, the label, and the evidence: a file, a green run, a module's "Done when" output. Be strict. Some honest results you'll likely see:
- **HTTPS:** "designed, not implemented", unless you do Lab 6;
- **observability, latency:** "implemented, not fully tested": there's an SLO, but no alarm;
- **recovery:** "planned" until Lab 5.

**2. Issues for every gap** (UI as of 2026-12-16, not click-checked): your repo → **Issues** → **New issue**. One per gap, titled with what's missing ("No alarm on p95 latency"), the body saying what you'd do. Put each issue number in the audit's last column.

**3. Four ADRs**, in 2.9's format: Status, Context, at least two Options, Decision, Consequences good **and** bad, 150–400 words. The decisions are in the gate file (`0006` environments and promotion, `0007` secrets outside state, `0008` burn-rate alerting, `0009` ECS over EKS, and where Ansible fits). Use your own numbers: 3.4's cost per day for EKS, 3.3's drill timings.

Commit and push, open the pull request, merge it when CI is green (merge commit, delete the branch; UI as of 2026-12-16). Dev is down, so the Deploy run only publishes.

- **Expected result:** every row of the audit has a label; every row that isn't "implemented and tested" has an issue number; four ADRs, each with good and bad consequences.
- **Verification command:**

```bash
git switch main && git pull
grep -cE '^\| [A-Z][^|]*\|[^|]*\|[^|]*\| *(implemented and tested|implemented, not fully tested|designed, not implemented|planned) *\|' docs/audit.md   # expect: 12 (every table row labelled)
ls docs/adr/ | grep -cE '^000[6-9]-'                                                    # expect: 4
grep -L '## Consequences' docs/adr/000[6-9]-*.md                                        # expect: no output
```

- **Teardown command:** `git branch -d docs/capstone-audit && git fetch --prune`.
- **Cost note:** USD 0; one PR's Actions minutes.

### Lab 2 — `cost_report.py`: what it cost, and what's left

- **Region:** `us-east-1` for costs; every region for leftovers.
- **Task:** add the script that answers the two money questions with one command each, with tests that run without AWS.

**Why a script now.** In 2.9 you answered "what did it cost?" with three hand-typed Cost Explorer queries, and "is anything left?" with a pasted region loop. Both questions come up after every sitting, and hand-typed checks drift. `cost_report.py` does both, the way `check_tags.py` does (2.2): the AWS CLI through `subprocess`, no Python packages.

```bash
git switch -c feature/cost-report
R=~/aws-devops-course/phases/phase-3/06-capstone/solutions/aws-devops-platform
cp "$R/scripts/cost_report.py" scripts/ && chmod +x scripts/cost_report.py
mkdir -p tests/scripts && cp "$R/tests/scripts/test_cost_report.py" tests/scripts/
```

Read the script with the docstring open:

- **`--leftovers`** checks two ways, because each misses things the other finds (2.9's debugging lab showed this):
  - by tag: everything tagged `course=aws-devops-platform`, except bootstrap (`phase=1`) and task definitions, which cost nothing;
  - directly, in every region: instances, Elastic IPs, any public IPv4 address in use, NAT Gateways, unattached volumes, load balancers including the Classic ones EKS creates (3.4), EKS and ECS clusters; and dashboards, which can't be tagged (2.8).

  What's kept on purpose and still bills a little, like a hosted zone from Lab 6, is listed with its price, not counted.
- **The default mode** reads cost by `env` and by `phase` (two Cost Explorer requests, about USD 0.02).

It exits `0` when all is well, `1` when something is left, and `2` when it couldn't check: never `0` because a call failed.

The tests replace the `aws()` helper with a fake that answers from a table, so they run in CI with no credentials:

```bash
source .venv/bin/activate
python -m pytest -q tests/scripts          # expect: 8 passed
python -m pytest -q                        # expect: everything passes (the app's tests too)
python3 scripts/cost_report.py --leftovers; echo "exit: $?"
python3 scripts/cost_report.py
```

- **Expected result:**
  - `8 passed`;
  - with everything down, `--leftovers` prints `nothing left that bills, in <N> regions (bootstrap kept on purpose)` and `exit: 0` (it asks a few hundred questions, so it takes a minute or two);
  - the cost mode prints two tables, `env$…` and `phase$…`, each with a `TOTAL`.

  **If `--leftovers` lists something,** that's a real finding: work out what made it, then delete it the way its module says.
- **Verification command:**

```bash
python -m pytest -q tests/scripts 2>&1 | tail -1                         # expect: 8 passed
python3 scripts/cost_report.py --leftovers >/dev/null; echo "exit: $?"   # expect: exit: 0
```

Commit (`scripts/cost_report.py`, `tests/scripts/`), push, open the pull request, and merge when CI is green: CI now runs the eight tests too.

- **Teardown command:** `git switch main && git pull && git branch -d feature/cost-report && git fetch --prune`.
- **Cost note:** about USD 0.02 per cost-mode run; the leftovers sweep's describe calls are free.

### Lab 3 — Multi-environment clean-room rebuild (R1–R6)

- **Region:** `us-east-1`.
- **Task:** update the README's **Rebuild from scratch** for everything Phase 3 added, then prove it: rebuild dev and staging from a fresh clone in a clean shell, using only the README, and run the gate's checks **R1–R6**.

**1. The README first** (on a branch, `docs/rebuild-phase-3`, merged while dev is down, then deleted). 2.9's section covers dev only. Add, in the same eight-part shape:

- staging, from its `release.auto.tfvars`, and its own confirmation email;
- prod as a plan only;
- `TF_VAR_alert_email`, and the backend `init` for each env;
- the approval for each env;
- what must already exist since Phase 3: `gha-plan`'s access to every env, `ALERT_EMAIL`, a `v*` release staging can use;
- `cost_report.py --leftovers` as the last step of the teardown.

**2. The clean room**, exactly as 2.9 Lab 3:

- a clean shell (`env -i HOME="$HOME" PATH="$PATH" TERM="${TERM:-xterm-256color}" LANG="${LANG:-C.UTF-8}" bash --noprofile --norc`);
- a fresh clone in `~/clean-room/aws-devops-platform`;
- a rebuild log at `~/clean-room/rebuild-log.md`;
- the README is the only instructions you may follow.

**3. Run R1–R6.** Copy the block from the gate file into `~/clean-room/r-checks.sh`, wait for both envs' warm-ups and both confirmation emails, and run it:

```bash
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"     # the clean shell has none: set it here
bash -x ~/clean-room/r-checks.sh 2>&1 | sed "s/$ACCOUNT_ID/<account-id>/g" | tee ~/clean-room/r-checks.txt
```

- **Expected result:**
  - R2 and R3 `verify: OK`;
  - R3's two digests identical;
  - R4: dev `0`, staging `0`, prod `2`;
  - R5: every alarm `OK` and two confirmed subscriptions;
  - R6:
    - `gha-deploy`: allowed on `orders-dev`, `implicitDeny` on `orders-staging`;
    - `gha-plan`: `GetObject` allowed, `PutObject` `implicitDeny`.

  The rebuild log has your gaps.
- **Verification command:**

```bash
grep -c 'verify: OK' ~/clean-room/r-checks.txt                       # expect: 2 or more
grep -c '^prod plan exit: 2' ~/clean-room/r-checks.txt               # expect: 1
grep -c "$ACCOUNT_ID" ~/clean-room/r-checks.txt                      # expect: 0
```

- **Teardown command:** go straight on to the debugging lab (it needs staging). If you stop here: `./scripts/teardown.sh staging` and `./scripts/teardown.sh dev`.
- **Cost note:** both envs ≈ USD 0.13/hour together, with their alarms.

### Lab 4 — The failure-test matrix (F1)

- **Region:** `us-east-1`.
- **Task:** cause each failure below on **dev**, on purpose, and fill a row of `docs/failure-matrix.md` for each: how you caused it, what detected it and when, who was told, how it recovered, and the minutes. Take staging down first: nothing here needs it.

```bash
./scripts/teardown.sh staging; echo "exit: $?"
./scripts/env_is_up.sh dev                    # up=true after Lab 3; in a new sitting, bring dev up as your README says
IMAGE_TAG="$(terraform -chdir=infra/envs/dev output -raw image_tag)"; echo "$IMAGE_TAG"   # what dev runs: every apply below uses it
ALB="$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)"
git switch main && git pull && git switch -c docs/failure-matrix
cp ~/aws-devops-course/phases/phase-3/06-capstone/labs/templates/failure-matrix.md docs/failure-matrix.md
```

For each row:

1. Write the time (`date -u +%H:%M`): the matrix is made of these times.
2. Cause the failure as the row says. If it's a Terraform apply, it's a blue/green deployment: approve it, and send no traffic until the bake is over (3.3's drills), unless the row says otherwise.
3. If the row needs users, start traffic: `./scripts/traffic.sh "http://$ALB" <seconds> &`.
4. Note when something detects it, and who is told.
5. Put dev back: a normal apply (`-var "image_tag=$IMAGE_TAG"`, no flags) and approval.
6. Wait until every alarm is `OK` before the next row.

| # | Failure | How to cause it | What you're finding out |
|---|---|---|---|
| 1 | Bad release | `terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG" -var 'failure_flags={FAIL_HEALTH="1"}'`, no approval needed | Does the circuit breaker stop it before users see it (2.3, 2.6)? |
| 2 | Task crash | `aws ecs stop-task --cluster orders-dev --task "$(aws ecs list-tasks --cluster orders-dev --service-name orders-api --query 'taskArns[0]' --output text)"`, traffic running | How long are users without a task (desired count 1)? Does `orders-dev-no-healthy-targets` fire? |
| 3 | Error spike | 3.3's drill: `failure_flags={ERROR_RATE="0.2"}`, approve, no traffic until the bake ends, then traffic | Which alarm emails first: 2.8's threshold or 3.3's burn rate? |
| 4 | High latency | `failure_flags={SLOW_MS="1500"}`, approve, then traffic | Does **anything** detect it? (Look at the dashboard's p95 and `./scripts/sli.sh dev 10`.) |
| 5 | Infrastructure drift | 2.8's incident script: `bash ~/aws-devops-course/phases/phase-2/08-alarms-dashboards-incidents/labs/incident-sg-rule/break.sh`, traffic running | Alarm, then `tf_plan.sh dev` exit 2, then `apply`: how long in all? |
| 6 | Deleted secret | dev with the API-key secret on and filled (3.2 Lab 6b–6c), then 3.2's incident script | Does `orders-dev-no-healthy-targets` find it? How long until restore? |
| 7 | Vulnerable dependency | a pull request changing `requests==2.34.2` to `requests==2.31.0` in `app/requirements.txt` (an older release with published advisories) | Does `security / python`'s `pip-audit` block the merge? (No AWS needed.) |
| 8 | Lost state | Lab 5 | How long to notice, and to restore? |

For row 6, follow 3.2 Lab 6b–6c exactly (`enable_api_key_secret = true`, `apply -target` the secret, `put-secret-value`, then the full apply and approval: a secret with no value would make the deployment roll back before the drill starts), then run 3.2's script; restore as 3.2's walkthrough says; afterwards set it back to `false` and apply again, so the secret is deleted. For row 7, close the pull request without merging, and delete its branch (locally and on GitHub).

- **Expected result:** eight rows with real times. Some rows will surprise you; write down what you actually see, with a sentence on why, and an issue for each gap. Row 2, for example, may not alarm at all if the replacement task is healthy within the alarm's 2-of-3 minutes.
- **Verification command:**

```bash
grep -E '^\| [1-8] ' docs/failure-matrix.md | grep -c '| |'   # expect: 0 (no empty cell left in rows 1-8)
./scripts/tf_plan.sh dev >/dev/null 2>&1; echo "plan exit: $?"   # expect: plan exit: 0 (dev back to its code)
aws cloudwatch describe-alarms --alarm-name-prefix orders-dev --state-value ALARM --query 'length(MetricAlarms)' --output text   # expect: 0
```

- **Teardown command:** `./scripts/teardown.sh dev` at the end of the sitting (section 9). Commit `docs/failure-matrix.md` on `docs/failure-matrix` and merge it with dev down.
- **Cost note:** dev ≈ USD 0.06/hour with its alarms; about 10 deployments ≈ USD 0.05; the secret for under a day ≈ USD 0.01.

### Lab 5 — Recovery drill: restore lost state (F2)

- **Region:** `us-east-1`.
- **Task:** lose a Terraform state file on purpose, in a throwaway root that holds nothing that matters, and restore it from the bucket's versions; then write `docs/recovery.md`.

The drill root (`labs/state-drill/` in the course) has one resource, a free SSM parameter, and its own state key, `labs/state-drill/terraform.tfstate`, nowhere near `envs/*`.

```bash
D=~/aws-devops-course/phases/phase-3/06-capstone/labs/state-drill
B="tfstate-${ACCOUNT_ID}-us-east-1"; K=labs/state-drill/terraform.tfstate
terraform -chdir="$D" init -backend-config="bucket=$B"
terraform -chdir="$D" apply -auto-approve -var note=first
terraform -chdir="$D" apply -auto-approve -var note=second         # a second state version
```

**1. The disaster.** Someone "cleans up" the bucket. Write the time down.

```bash
aws s3 rm "s3://$B/$K"
terraform -chdir="$D" plan -var note=second | grep -E '^Plan:|No changes'   # Terraform has forgotten: Plan: 1 to add
```

An `apply` now would fail (`ParameterAlreadyExists`), and in a real env it would try to build a second copy of everything. **Don't apply.**

**2. Find what's left.** In a versioned bucket, a delete adds a **delete marker** on top; every earlier version is still there:

```bash
aws s3api list-object-versions --bucket "$B" --prefix "$K" \
  --query "{versions: Versions[?Key=='$K'].[VersionId,LastModified,IsLatest], markers: DeleteMarkers[?Key=='$K'].[VersionId,LastModified,IsLatest]}"
```

**3. Restore** the newest real version by copying it back on top. A copy is a new version, so nothing is lost even if you pick the wrong one:

```bash
V="$(aws s3api list-object-versions --bucket "$B" --prefix "$K" \
  --query "sort_by(Versions[?Key=='$K'],&LastModified)[-1].VersionId" --output text)"; echo "$V"
aws s3api copy-object --bucket "$B" --key "$K" --copy-source "$B/$K?versionId=$V" >/dev/null
terraform -chdir="$D" plan -var note=second -detailed-exitcode >/dev/null; echo "plan exit: $?"
```

`Versions[?Key=='$K']` keeps only the state file's own versions: the prefix also matches `terraform.tfstate.tflock`, the lock file every plan writes and deletes. `sort_by(…)[-1]` then picks the newest; delete markers are listed apart, under `DeleteMarkers`. For an *overwritten* state (someone uploaded an old or broken file), the same copy works: pick the version from before the bad write, by its time.

**4. `docs/recovery.md`**, from the template: for each thing that holds state, where it lives, what protects it, and the exact restore command. Include this drill's commands as the Terraform-state entry, and 2.5's rollback by digest as the images entry.

- **Expected result:**
  - after the delete, the plan says `1 to add`;
  - the version list shows the state file's versions (one per apply that changed it, at least two) and one delete marker on top;
  - after the copy, `plan exit: 0`.

  Paste all four outputs into the evidence file (F2).
- **Verification command:**

```bash
terraform -chdir="$D" output -raw note; echo                     # expect: second
aws s3api head-object --bucket "$B" --key "$K" --query VersionId --output text   # expect: a new version ID (the restored copy)
ls docs/recovery.md                                              # expect: docs/recovery.md
```

- **Teardown command:**

```bash
terraform -chdir="$D" destroy -auto-approve -var note=second
aws ssm get-parameter --name /aws-devops-platform/state-drill 2>&1 | grep -c ParameterNotFound   # expect: 1
aws s3 rm "s3://$B/$K"                                          # the now-empty state file: nothing will use it again
aws s3 ls "s3://$B/labs/state-drill/"                           # expect: no output
rm -rf "$D/.terraform"
```

The drill's old versions are now noncurrent, and expire by themselves 30 days later (2.2's lifecycle rule).
- **Cost note:** USD 0 (a Standard parameter and a few S3 requests).

### Lab 6 — Optional: HTTPS on your own domain

- **Region:** `us-east-1` (ACM certificates for a load balancer must be in the load balancer's region).
- **Task:** serve dev at `https://dev.<your-domain>` with a free ACM certificate, redirect HTTP to HTTPS, and add a wrong-certificate row to the failure matrix. **Optional:** skipping it doesn't fail the gate. The audit then says "designed, not implemented", which is honest and fine.

**0. A domain and its hosted zone** (UI as of 2026-12-16, not click-checked):

- **Before you buy:** registering is charged **at once and isn't refundable**; auto-renew is **on** by default; the renewal price can be higher than the first year's. Compare endings on https://aws.amazon.com/route53/pricing/ first.
- **To register one with Route 53:** **Route 53** → **Registered domains** → **Register domains**. Pick a cheap ending. Registering takes minutes to an hour. Route 53 creates the hosted zone for you. Then switch auto-renew off unless you mean to keep the domain, and check:

  ```bash
  DOMAIN=<your-domain>       # e.g. example.click
  aws route53domains disable-domain-auto-renew --region us-east-1 --domain-name "$DOMAIN"
  aws route53domains get-domain-detail --region us-east-1 --domain-name "$DOMAIN" --query AutoRenew   # expect: false
  ```

- **If you already own a domain elsewhere:** the company you bought it from (the *registrar*) currently tells the internet which servers answer for it. Create the zone with `aws route53 create-hosted-zone --name <your-domain> --caller-reference "$(date +%s)"`. Then, in the registrar's settings, write down its current name servers, and replace them with the four Route 53 lists for the zone. From then on, Route 53 answers for your domain.

```bash
DOMAIN=<your-domain>       # e.g. example.click
aws route53 list-hosted-zones-by-name --dns-name "$DOMAIN" --query "HostedZones[?Name=='$DOMAIN.'].[Name,Id]" --output text   # expect: your domain with a dot, and an ID
dig +short NS "$DOMAIN"    # expect: four awsdns name servers (can take a while after registering)
```

The hosted zone is long-lived and **not** in Terraform: like bootstrap, it outlives every env. It costs USD 0.50 a month.

**1. The certificate module.** On a branch (`git switch main && git pull && git switch -c feature/https`), copy `infra/modules/https/` from the reference solution and read `main.tf`:

- `data "aws_route53_zone"` finds your zone;
- `aws_acm_certificate` asks for `<env>.<domain>` with DNS validation;
- `aws_route53_record.validation` creates the record ACM asks for (`for_each` over the validation options, the provider's documented pattern);
- `aws_acm_certificate_validation` waits until the certificate is issued.

**2. The load balancer.** Make these edits in your `infra/modules/ecs-service/` by hand. Don't copy the reference file over yours: you'd lose your 3.2 Checkov skips. Use the reference to compare once you're done. Two things are new to the course:

- a **`dynamic` block** writes a nested block zero or more times from a list, so `for_each = local.https ? [1] : []` means "include this block only when HTTPS is on" (https://developer.hashicorp.com/terraform/language/expressions/dynamic-blocks);
- a listener's **`ssl_policy`** is the set of TLS versions and ciphers it accepts; the one below allows TLS 1.2 and 1.3 only (https://docs.aws.amazon.com/elasticloadbalancing/latest/application/describe-ssl-policies.html).

The edits:

- In `variables.tf`: `variable "certificate_arn" { type = string, default = "" }` (with a description).
- In `outputs.tf`: `output "alb_zone_id" { value = aws_lb.this.zone_id }` (an alias record needs it).
- In `main.tf`:
  - add `https = var.certificate_arn != ""` to `locals`;
  - add a security-group rule for 443 with `count = local.https ? 1 : 0`;
  - give the `:80` listener two `dynamic "default_action"` blocks, a `redirect` to port `443`/`HTTPS`/`HTTP_301` when `local.https`, the old 404 otherwise;
  - add `aws_lb_listener.https` (`count = local.https ? 1 : 0`, port 443, `ssl_policy = "ELBSecurityPolicy-TLS13-1-2-2021-06"`, the certificate, a 404 default);
  - point the production rule at it: `listener_arn = local.https ? aws_lb_listener.https[0].arn : aws_lb_listener.http.arn`.

**3. Every env** (identical code): add `variable "domain_name" { type = string, default = "" }` to each env's `variables.tf`; in each `main.tf`, pass `certificate_arn = var.domain_name == "" ? "" : module.https[0].certificate_arn` to `module "ecs_service"`, and add:

```hcl
module "https" {
  count       = var.domain_name == "" ? 0 : 1
  source      = "../../modules/https"
  env         = var.env
  domain_name = var.domain_name
}

# ...and the name itself, pointing at the load balancer (an alias record: free, follows the ALB's addresses).
resource "aws_route53_record" "app" {
  count   = var.domain_name == "" ? 0 : 1
  zone_id = module.https[0].zone_id
  name    = module.https[0].fqdn
  type    = "A"

  alias {
    name                   = module.ecs_service.alb_dns_name
    zone_id                = module.ecs_service.alb_zone_id
    evaluate_target_health = false
  }
}
```

and an output `app_url`: `var.domain_name == "" ? "http://${module.ecs_service.alb_dns_name}" : "https://${module.https[0].fqdn}"`. The reference solution's `infra/envs/dev/tests/https.tftest.hcl` checks both cases with a mocked provider: copy it into each env's `tests/` and run `terraform -chdir=infra/envs/dev test` (no AWS needed; expect `2 passed`).

**4. CI may read the new resources.** Plans refresh the certificate and the records. Add to the shared `terraform_read_actions` in `infra/bootstrap/deploy-permissions.tf`: `acm:DescribeCertificate`, `acm:ListTagsForCertificate`, `route53:ListHostedZones`, `route53:ListHostedZonesByName`, `route53:GetHostedZone`, `route53:ListResourceRecordSets`, `route53:GetChange`, `route53:ListTagsForResource`. Then apply bootstrap by hand. (The exact list the provider needs is unverified: if a plan job fails with `AccessDenied`, the message names the missing action.)

**5. Switch it on, with dev down** (why: section 5, "HTTPS").

```bash
./scripts/env_is_up.sh dev                                       # expect: up=false
IMAGE_TAG="sha-$(git rev-parse main | cut -c1-12)"               # main's latest image
echo "domain_name = \"$DOMAIN\"" >> infra/envs/dev/terraform.tfvars
terraform fmt -recursive infra
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"  # 1-5 minutes waiting for the certificate
./scripts/approve.sh dev continue && ./scripts/verify_deploy.sh dev "$IMAGE_TAG"
```

Then run the gate's **H1–H3**.

**From now on, use `app_url` for traffic.** Port 80 now only answers `301` redirects, so `traffic.sh "http://$ALB"` would send no requests to the app: in Lab 4's rows and the demo, use `./scripts/traffic.sh "$(terraform -chdir=infra/envs/dev output -raw app_url)" <seconds>`.

Commit (`infra/`, `.github/` if you touched it), push `feature/https`, open the pull request, and let CI run: the plan matrix, `security` (Checkov may flag the new listener: suppress with a reason, as in 3.2 Lab 4) and `policy`. Merge it later, with dev down.

**6. The failure-matrix row: a wrong certificate.** Make a **self-signed** certificate (one you sign yourself, so no browser trusts it) for a name that isn't yours: `openssl req -x509` does it in one line. Then import it into ACM (the pricing page lists no charge for imported certificates; unverified on a bill) and put it on the listener by hand, the way a rushed console change might:

```bash
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj "/CN=wrong.example.invalid" -keyout /tmp/wrong.key -out /tmp/wrong.crt 2>/dev/null
WRONG="$(aws acm import-certificate --certificate fileb:///tmp/wrong.crt --private-key fileb:///tmp/wrong.key --query CertificateArn --output text)"
LB="$(aws elbv2 describe-load-balancers --names orders-dev-alb --query 'LoadBalancers[0].LoadBalancerArn' --output text)"
L443="$(aws elbv2 describe-listeners --load-balancer-arn "$LB" --query 'Listeners[?Port==`443`].ListenerArn' --output text)"
aws elbv2 modify-listener --listener-arn "$L443" --certificates CertificateArn="$WRONG" >/dev/null
curl -sS "$(terraform -chdir=infra/envs/dev output -raw app_url)/health"; echo    # a TLS error: untrusted (self-signed), and the wrong name
```

Detect it (`curl`, the drift check: `./scripts/tf_plan.sh dev` → exit 2), fix it the Terraform way (`apply`, approve if a deployment starts), time it, and fill row 9. Then clean up, and check:

```bash
aws acm delete-certificate --certificate-arn "$WRONG"
rm -f /tmp/wrong.key /tmp/wrong.crt
aws acm list-certificates --query "CertificateSummaryList[?DomainName=='wrong.example.invalid']" --output text   # expect: no output
```

- **Expected result:** H1 `{"status":"ok"}` over a trusted certificate; H2 `301` to `https://`; H3 the subject `CN = dev.<domain>` and an end date months away; row 9 filled.
- **Verification command:** the gate's H1–H3, and `./scripts/tf_plan.sh dev >/dev/null 2>&1; echo "plan exit: $?"` → `plan exit: 0`.
- **Teardown command:** `./scripts/teardown.sh dev` removes the certificate, its records and the alias with dev. Then merge `feature/https` (dev down; merge commit, delete the branch; UI as of 2026-12-16) and `git branch -d feature/https`. Keep `domain_name` in the tfvars while you keep the zone; the zone stays (USD 0.50/month) until you remove it (section 9, which also removes `domain_name` first: without the zone, every dev plan fails).
- **Cost note:** the domain (once a year) and the zone (USD 0.50/month); the certificate and Route 53 alias queries to AWS resources are free.

### Lab 7 — Present it: README, demo video, mock review

- **Region:** `us-east-1` while you record (dev and staging up); none otherwise.
- **Task:** rewrite the README for reviewers, record the demo, hold the mock review, and finish the evidence.

**1. The README, in 11 parts** (template: `labs/templates/README-structure.md`). The top half (parts 1–4) is for anyone:

1. one paragraph on what it is;
2. the demo video link;
3. the architecture diagram;
4. the feature list with the audit's four labels.

The bottom half is for engineers:

5. technology choices with links to the ADRs;
6. quick start (your Rebuild section);
7. CI/CD, releases and rollback;
8. observability (SLOs, alarms, dashboard, burn rate, tracing);
9. security (identity, secrets, scanning, policy, HTTPS or why not);
10. failure testing (the matrix) and recovery;
11. cost and teardown; limitations and next steps.

**2. The demo video, under five minutes,** following `labs/templates/demo-script.md`. Bring dev and staging up first (Lab 3's commands); rehearse once; record in one take if you can.

| Segment | Time | What you show |
|---|---|---|
| The architecture | 30 s | The diagram; the request path and the release path |
| A change, checked | 60 s | A pull request with CI, security and the plan matrix |
| A release | 60 s | The merge's Deploy run, the test listener, `approve.sh`, the traffic shift |
| A failure | 90 s | A failure flag, the alarm email, the rollback or the runbook fix |
| The bill and the teardown | 30 s | `cost_report.py`, the plan, `teardown.sh`, `--leftovers` |

Upload it unlisted (or anywhere a link works) and put the link at the top of the README.

**3. The mock review, 30 minutes.** A peer, a mentor or your camera. Play or present the demo (5 minutes), take a few minutes of follow-up on it, then about 20 minutes of questions: the reviewer picks about 8 from `labs/templates/mock-review-questions.md`, at least one per group, or picks at random. Answer **without notes**. Every question you answer badly goes in the evidence file with what you'll study.

**4. The evidence and the explanations.** Fill `docs/phase-3-evidence.md` (template):

- Gates A–C;
- E1–E3;
- the ADRs, audit, README, video and mock-review links.

Grade Gate D with `/solutions/assessments/phase-3-exit-gate-key.md` in the course repo (not linked from the course pages), quoting the sentence or the video timestamp that earns each point.

**5. Teardown and K1.** Tear everything down (section 9), run T1–T4, then **at least 24 hours later** K1 and the Phase 3 section of `docs/cost.md`. Merge it all (dev down).

- **Expected result:** a README whose parts 1–4 fit on one screen and use the audit's labels; a video under 5:00; a mock review with a study list; every evidence section filled; the gate's Result table filled.
- **Verification command:**

```bash
git switch main && git pull
grep -cE '^## ' README.md                                                    # expect: 11 or more
grep -ciE 'youtu|vimeo|loom|drive\.google|\.mp4' README.md                   # expect: 1 or more (the video link)
ls docs/phase-3-evidence.md docs/audit.md docs/failure-matrix.md docs/recovery.md docs/cost.md   # expect: all five
grep -c "$ACCOUNT_ID" docs/*.md                                              # expect: 0 for every file
```

- **Teardown command:** section 9.
- **Cost note:** dev and staging up for the recording (≈ 1 h ≈ USD 0.13) and K1's two Cost Explorer requests.

## 7. Debugging lab

- **Region:** `us-east-1`.
- **Scenario:** a teammate opened a promotion PR: *"Promote the hotfix build to staging, please apply"*. Its CI plan was green, the diff is one line, and the reviewer approved. You apply it to staging, approve the deployment... and staging never moves to the new version.
- **How to create the broken state:** right after Lab 3, with staging up and running its release, from your usual clone:

```bash
git switch main && git pull
bash ~/aws-devops-course/phases/phase-3/06-capstone/labs/debug-missing-image/break.sh
./scripts/tf_plan.sh staging | grep -E '^Plan:|No changes'   # a normal-looking plan: the task definition changes
terraform -chdir=infra/envs/staging apply        # "apply the PR": release.auto.tfvars is read automatically
./scripts/approve.sh staging continue; ./scripts/verify_deploy.sh staging "$(sed -E 's/.*"(.*)".*/\1/' infra/envs/staging/release.auto.tfvars)"
```

- **Symptom you will see:** `approve.sh` keeps saying the deployment isn't waiting for approval, then `verify_deploy.sh` ends in `verify: FAILED`. Staging is still up, on the old release.
- **Your task:**
  1. Find out why the new tasks never started. Use the service's events and a stopped task's `stoppedReason`, not the plan.
  2. Prove where the problem is, with one ECR command.
  3. Explain why the plan, the reviewer and CI all missed it.
  4. Fix staging, and put it back on a real release.
  5. Make sure the next promotion PR with this mistake **fails its plan job**: change `tf_plan.sh` so that, for an env with a `release.auto.tfvars`, it checks the image exists in ECR and exits `1` with a clear message if it doesn't. The `gha-plan` role can already describe images.
  6. Write one sentence: what was wrong, and which output proved it.
- **Done when:**

```bash
./scripts/verify_deploy.sh staging "$(sed -E 's/.*"(.*)".*/\1/' infra/envs/staging/release.auto.tfvars)"; echo "exit: $?"   # expect: verify: OK, exit: 0
echo 'image_tag = "sha-000000000000"' > /tmp/bad.tfvars && cp infra/envs/staging/release.auto.tfvars /tmp/good.tfvars
cp /tmp/bad.tfvars infra/envs/staging/release.auto.tfvars && ./scripts/tf_plan.sh staging >/dev/null 2>&1; echo "bad file exit: $?"   # expect: 1
cp /tmp/good.tfvars infra/envs/staging/release.auto.tfvars && ./scripts/tf_plan.sh staging >/dev/null 2>&1; echo "good file exit: $?" # expect: 0
```

- **Teardown:** `git switch main && git branch -D promote/hotfix-candidate && rm -f /tmp/bad.tfvars /tmp/good.tfvars`; keep your `tf_plan.sh` change and merge it through a PR (dev down; delete its branch). Then `./scripts/teardown.sh staging` before Lab 4.

The diagnosis and model explanation are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`. Questions 1–3 are the gate's E1–E3: answer them in your own words in your evidence file too.

1. **From a merged change to production.** How the envs stay identical, how state is kept apart, how a release is promoted, what a reviewer sees, and what can block it.
2. **Security in the pipeline.** What each scanner catches, what policy-as-code adds, how the API key reaches the app without being in state, and what's still not caught.
3. **ECS, Kubernetes and Ansible.** Three mappings, one ECS feature plain Kubernetes lacks, when you'd choose EKS, and where Ansible fits.
4. Why does `cost_report.py --leftovers` check both by tag **and** directly in every region? Give a resource each one would miss on its own.
5. Your state file was deleted from a versioned bucket. What's actually in the bucket now, and which command restores it? Why must you not `apply` first?
6. Which row of your failure matrix had no detection? What would you add, and what would it cost?
7. Why is HTTPS switched on while the env is down? What does the redirect do, and why does ACM renew the certificate by itself?
8. In your mock review, which question did you answer worst, and what's the better answer now?

## 9. Teardown

At the end of **every** sitting, take both envs down, whatever state they're in (a destroy of an env that's already gone is a quick no-op), then sweep:

```bash
cd ~/aws-devops-platform
./scripts/teardown.sh staging; echo "staging exit: $?"            # expect: … nothing tagged env=staging left …, exit: 0
./scripts/teardown.sh dev; echo "dev exit: $?"                    # expect: … nothing tagged env=dev left …, exit: 0
python3 scripts/cost_report.py --leftovers; echo "exit: $?"      # expect: … nothing left that bills …, exit: 0
```

At the end of the module, also:

```bash
git branch -D promote/hotfix-candidate 2>/dev/null || true       # the debugging lab's branch
rm -rf ~/clean-room
```

(Lab 5's teardown already destroyed the drill; the confirmation below checks it.)

**Confirm nothing is left** (the gate's T1–T4 are the full version):

```bash
python3 scripts/cost_report.py --leftovers; echo "exit: $?"                                       # expect: exit: 0
aws ssm get-parameter --name /aws-devops-platform/state-drill 2>&1 | grep -c ParameterNotFound     # expect: 1
aws secretsmanager list-secrets --include-planned-deletion --query "SecretList[?starts_with(Name,'orders/')].[Name,DeletedDate]" --output text   # expect: no output
for e in dev staging prod; do ./scripts/env_is_up.sh "$e"; done                                    # expect: up=false three times
[ ! -e ~/clean-room ] && echo removed                                                              # expect: removed
git branch -a | grep -vE '(^\*? *main$|origin/main$|origin/HEAD)'                                 # expect: no output (every lab branch deleted)
```

If the secret line shows a `DeletedDate` (row 6's incident was left scheduled for deletion), restore it and delete it at once, as in 3.2: `aws secretsmanager restore-secret --secret-id orders/dev/api-key`, then `aws secretsmanager delete-secret --secret-id orders/dev/api-key --force-delete-without-recovery`.

**Kept on purpose:**

- bootstrap (the state bucket, ECR and its releases, the OIDC provider, `gha-deploy` and `gha-plan`): at most ≈ USD 0.40/month (section 4);
- the active cost allocation tags;
- GitHub and its secrets;
- your hosted zone, if you did the HTTPS track (USD 0.50/month).

### If you're finished with the course and want the bill near zero

Do these **in this order**: each step needs the ones before it. Dev and staging must already be down.

**1. The domain and its hosted zone** (only if you did the HTTPS track):

1. Remove `domain_name` from `infra/envs/dev/terraform.tfvars` through a PR, with dev down. Without the zone, every plan of an env that still names the domain fails, including CI's.
2. If your domain is registered elsewhere, put the registrar's original name servers back first.
3. Delete the zone's records except `NS` and `SOA`, then the zone:

   ```bash
   ZONE="$(aws route53 list-hosted-zones-by-name --dns-name "$DOMAIN" --query "HostedZones[?Name=='$DOMAIN.'].Id" --output text)"
   aws route53 list-resource-record-sets --hosted-zone-id "$ZONE" \
     --query "ResourceRecordSets[?Type!='NS' && Type!='SOA']" --output json > /tmp/records.json
   python3 -c 'import json; r=json.load(open("/tmp/records.json")); print(json.dumps({"Changes":[{"Action":"DELETE","ResourceRecordSet":x} for x in r]}))' > /tmp/delete.json
   [ "$(python3 -c 'import json; print(len(json.load(open("/tmp/records.json"))))')" = 0 ] || \
     aws route53 change-resource-record-sets --hosted-zone-id "$ZONE" --change-batch file:///tmp/delete.json
   aws route53 delete-hosted-zone --id "$ZONE" && rm -f /tmp/records.json /tmp/delete.json
   ```

4. A Route 53 domain: make sure auto-renew is off (Lab 6 step 0) and let it lapse. A registration can't be refunded.

**2. Stop the scheduled drift check,** which would fail every day once the CI roles are gone (UI as of 2026-12-16): **Actions** → **Terraform** → **⋯** → **Disable workflow**.

**3. Empty ECR:** delete every image, as 1.5's section 9 does, so the repository can be deleted.

**4. Empty the state bucket:** every object version and delete marker, as 2.2's section 9 does. Bootstrap's own state is the local file in your clone, so emptying the bucket doesn't lose it.

**5. Destroy bootstrap, once:** `terraform -chdir=infra/bootstrap destroy`. With the repository and the bucket empty, it removes everything: the roles, the OIDC provider, the repository, the bucket. Read the plan first: nothing outside bootstrap.

**6. Confirm:**

```bash
B="tfstate-${ACCOUNT_ID}-us-east-1"
aws s3api head-bucket --bucket "$B" 2>&1 | grep -c 404                                               # expect: 1
aws ecr describe-repositories --repository-names aws-devops-platform 2>&1 | grep -c RepositoryNotFoundException   # expect: 1
for r in gha-deploy gha-plan; do aws iam get-role --role-name "$r" 2>&1 | grep -c NoSuchEntity; done   # expect: 1, 1
aws iam list-open-id-connect-providers --query 'OpenIDConnectProviderList[].Arn' --output text | grep -c token.actions   # expect: 0
aws route53 list-hosted-zones --query 'length(HostedZones)' --output text                            # expect: 0 (if you had one)
```

**7. A day later:** Cost Explorer for that day should show only cents (taxes, the last partial hours). Your 0.0 budget and billing alarm stay as your safety net (≈ USD 0.10/month for the alarm, or free within CloudWatch's free tier).

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-12-16. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** `us-east-1`.
- **Versions:** Terraform 1.17.2 · `hashicorp/aws` 6.75.0 · AWS CLI 2.34.49 · Python 3.12.16 · pytest 9.2.0 · runner `ubuntu-24.04`. Lab 6 also uses `openssl` and `dig` from Ubuntu 24.04's packages; their exact versions don't affect the commands used.
- **Notes (author checks, not a verification):**
  - **`cost_report.py`:** 8 pytest tests pass against a faked AWS CLI. Row 7's `requests==2.31.0` resolves with the 3.3 app pins, and `pip-audit 2.10.1 --strict` flags it (exit 1). Its CLI calls and the Cost Explorer grouping follow 2.9's checked shapes.
  - **The recovery drill root:** passes `terraform fmt -check` and `validate`.
  - **The HTTPS module and the `ecs-service` and env changes:** pass `fmt` and `validate`, and a mock-provider `terraform test` (HTTP only by default; with a domain, one certificate for `dev.<domain>` and an alias record).
  - **The debugging lab's `break.sh`:** ran in a scratch repo (it commits once, and refuses a second run).
  - **Not run against AWS:** the rebuild, every failure-matrix row, the drill's S3 version commands, the certificate issuance and redirect, the CI read actions for ACM and Route 53, and the leftovers sweep's real output.
