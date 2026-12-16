---
phase: "phase-2"
moduleId: "2.9"
title: "Phase 2 gate"
goal: "Rebuild the platform from your README alone, prove that teardown leaves nothing billing, report what Phase 2 really cost, record the decisions behind it, and pass the Phase 2 exit gate."
timeEstimate: "8.5-12h"
costEstimate: "<$1"
costAssumptions: "us-east-1 (debugging lab: us-west-2), on-demand, no free tier; dev ≈ USD 0.050/h (CONTRACT §6, author's figures 2026-11-17, unchecked) up ≈ 2-3 h ≈ USD 0.10-0.15; green task for 1 blue/green deployment ≈ USD 0.01; dashboard (USD 3/month, pricing page, unconfirmed) + 5 alarm metrics (USD 0.10/month each, AWS price list 2026-12-15) ≈ USD 0.01; Elastic IP (public IPv4) USD 0.005/h (CONTRACT §6) for ≤ 1 h; Cost Explorer API USD 0.01 per request (0.0's figure, 2026-11-17; tag and backfill calls assumed billed the same, worst case) × ≈ 11-16 ≈ USD 0.11-0.16; Logs/SNS < USD 0.01; ECR 1-2 more images ≈ USD 0.015/month each (CONTRACT §2); GitHub Free Actions minutes; if you skip teardown ≈ $1.44/day"
lastVerified: null
prerequisites: ["2.8"]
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
  "actions/setup-python": "v7"
  "runner": "ubuntu-24.04"
---

# Phase 2 · Module 2.9 — Phase 2 gate

## 1. Goal

Rebuild the platform from your README alone, prove that teardown leaves nothing billing, report what Phase 2 really cost, record the decisions behind it, and pass the Phase 2 exit gate.

## 2. Prerequisites

- **Modules:** all of Phase 2: [2.1](../01-ecs-fargate-by-hand/module.md), [2.2](../02-terraform-for-real/module.md), [2.3](../03-continuous-deployment/module.md), [2.4](../04-terraform-in-ci/module.md), [2.5](../05-versioned-immutable-artifacts/module.md), [2.6](../06-blue-green-approval-rollback/module.md), [2.7](../07-logs-metrics-slos/module.md) and [2.8](../08-alarms-dashboards-incidents/module.md). Your `aws-devops-platform` repo has everything 2.8 ends with, merged to `main`, and dev is **down**.
- Also used directly: [0.0 Account safety](../../phase-0/00-account-safety/module.md), where you turned on Cost Explorer and IAM access to billing, and set up the budget and billing alarm that T6 checks.
- **Tools installed:** AWS CLI 2.34.49 (2.6), Terraform 1.17.2, Python 3.12 (the one from 0.4; CI and the image use 3.12.16), Git with your SSH key for GitHub (0.3).
- **Access:** your AWS account (admin user), GitHub, and the email inbox your alarms go to (2.8).
- Update the course clone for the lab files: `git -C ~/aws-devops-course pull`.

**This module is the Phase 2 exit gate.** The gate itself, all four parts (A–D) and every check, is in [`assessments/phase-2-gate.md`](../../../assessments/phase-2-gate.md). Keep it open: the labs tell you when to run each block of checks, and the gate file holds the exact commands. If one part doesn't pass, you fix only that part and re-check it; parts that already passed still count. Most learners re-check at least one part. That's normal.

> **Two sittings, at least 24 hours apart.** Cost Explorer needs up to a day after Lab 1 before it can group costs by your tags. Do Labs 1–4 and the debugging lab in the first sitting, and Labs 5–6 in the second.

## 3. Time estimate

**8.5–12 hours**, over two sittings at least 24 hours apart. Dev is up for about 2–3 hours, all of it in the first sitting (more if you re-run debugging labs for Gate B).

| Lab | Sitting | Time |
|---|---|---|
| 1 — Turn on cost by tag | 1 | 0.5 h |
| 2 — A README someone else could rebuild from | 1 | 1–1.5 h |
| 3 — The clean-room rebuild (R1–R6) | 1 | 1.5–2 h |
| Debugging lab (do it before Lab 4) | 1 | 0.5 h |
| 4 — Tear down, and prove the account is clean (T1–T6) | 1 | 0.5–1 h |
| 5 — What Phase 2 really cost (K1–K4) | 2 | 1 h |
| 6 — Decisions, summary, explanations; merge the evidence | 2 | 3–5 h |
| Reading the concepts | 1 | 0.5 h |

Not included: re-running a 2.1–2.8 debugging lab whose output you didn't keep (about 30–60 minutes each).

## 4. Cost estimate

**Under USD 1** (about USD 0.25–0.40) if you follow the teardown steps. Unit prices (`us-east-1` unless noted), by source:

- the environment, public IPv4 and ECR: CONTRACT §6 and §2, author's figures as of 2026-11-17, not yet checked;
- alarms: the AWS price list, read 2026-12-15 (2.8);
- the dashboard: the pricing page, not yet confirmed (2.8);
- Cost Explorer: 0.0's figure (2026-11-17).

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| Dev environment (ALB + 1 task (Fargate 0.25 vCPU / 0.5 GB) + 3 public IPv4) | **yes, every hour it's up** | ≈ USD 0.050/h (2.2's breakdown) | ≈ 2–3 h (Lab 3, the debugging lab, Lab 4's teardown) | ≈ USD 0.10–0.15 |
| Green task during the bring-up deployment (2.6) | yes, while both run | ≈ USD 0.017/h | 1 deployment × ≈ 20 min | ≈ USD 0.01 |
| Dashboard and the three alarms (2.6, 2.8) | **yes**, prorated by the hour | dashboard USD 3/month; USD 0.10 per alarm metric per month (5 alarm metrics) | ≈ 3 h | ≈ USD 0.01 |
| Elastic IP left by the debugging lab (`us-west-2`) | **yes, every hour** (an idle public IPv4 address) | USD 0.005/h (same as the public IPv4 line in 2.2's breakdown) | ≤ 1 h | ≈ USD 0.005 |
| Cost Explorer API requests | per request | USD 0.01 per request (0.0's figure, from https://docs.aws.amazon.com/cost-management/latest/userguide/ce-what-is.html); assumed the same for the tag and backfill calls (worst case: not confirmed) | Lab 1: 5; Lab 5: 6; a few repeats | ≈ USD 0.11–0.16 |
| ECR storage: 1–2 more images (the Lab 2 and Lab 6 merges) | **yes, per GB-month** | USD 0.10/GB-month | ≈ 0.15 GB each (CONTRACT §2); none extra once the lifecycle cap is reached | ≤ USD 0.03/month |
| Gate B re-runs (only if you didn't keep an output) | dev, while up | ≈ USD 0.050/h | 30–60 min each | ≈ USD 0.03–0.05 each |
| CloudWatch Logs, metric API calls, SNS email | per GB / per request | as 2.7 and 2.8 | ≈ 1 MB of logs; a few emails | < USD 0.01 |
| GitHub Actions minutes | only while running | GitHub Free: 2,000 minutes/month for private repos (1.3) | 2 PRs × ≈ 5–8 min, and their 2 Deploy runs (publish only: dev is down) ≈ 5 min each; 2.4's daily drift check ≈ 1 min/day | ≈ 25–35 min, USD 0 |

- **Pricing assumptions:** Region `us-east-1` (the debugging lab's address is in `us-west-2`, at the same public IPv4 price); on-demand; no AWS free tier assumed; GitHub Free for Actions.
- **Total if you follow the teardown steps:** under USD 1. A repeat clean-room rebuild (if a gate check fails) costs about USD 0.10–0.15 more.
- **If you skip teardown: about USD 1.44/day.** That's dev with its monitoring (2.8's USD 1.32) plus the debugging lab's Elastic IP (USD 0.005 × 24 = USD 0.12).
- **Ongoing after teardown:** as 2.8: the ECR images, the state bucket (cents a month), the daily drift check. Cost allocation tags are free to keep active.

## 5. Concepts

> Each concept is short and used straight away in a lab.

### What this gate proves

- **Problem it solves:** you've built a working platform over eight modules, but always in the same terminal, the same folder, with the same things in your head. "It worked for me last Tuesday" is not the same as "anyone can rebuild it, tear it down, and say what it cost".
- **How it works:** the gate asks you to prove three things with evidence, the way a team would before trusting a system:
  - **reproducible:** someone else could rebuild it from what's written down (Lab 3);
  - **disposable:** it comes down completely, and you can show nothing is left billing (Lab 4, the debugging lab);
  - **accountable:** you know what it really cost (Lab 5), and why it's built the way it is (Lab 6).
- **Applied in:** every lab.

### A clean-room rebuild: removing the hidden state

- **Problem it solves:** after weeks of work, your setup depends on things that aren't in the repo, and you've stopped noticing them. Three kinds hide in different places:
  - **your shell:** variables you exported weeks ago (`TF_VAR_alert_email`, `IMAGE_TAG`, `ACCOUNT_ID`);
  - **your folder:** `.terraform/` with its backend settings, files you never committed, bootstrap's local state;
  - **your head:** "oh, you have to click the confirmation email first".

  A README that silently relies on any of these fails the first person who follows it, including you in six months.
- **How it works:** a *clean room* means starting with nothing brought in from your usual setup. Remove each kind of hidden state on purpose:
  - a **clean shell**: a new bash that starts with almost no variables and skips your startup files, so none of your old exports come back (Lab 3 shows the command);
  - a **fresh clone** in a new folder has only what's on GitHub;
  - **the README is the only instructions you're allowed to follow.** Every time you need something it doesn't say, you write it in a **rebuild log** and add it to the README afterwards.

  A rebuild that finds nothing is rare. One that finds two or three gaps is a success: they're fixed now, not during an outage.
- **What it doesn't test:** bootstrap. The state bucket, ECR, the OIDC provider and the two CI roles are long-lived, and you don't rebuild them here. Their Terraform state is still a local file in your usual clone (`~/aws-devops-platform/infra/bootstrap/terraform.tfstate`), so that clone, on your computer, is the only place bootstrap can be changed from. That's a real risk. You'll record it in Lab 6, in a short decision record (see "Architecture decision records" below).
- **Applied in:** Labs 2 and 3.

### Cost allocation tags: from tags on resources to tags on the bill

- **Problem it solves:** every Phase 2 resource is tagged `course`, `phase` and `env` (2.2's `default_tags`). But the bill doesn't use your tags until you say so. Without that, Cost Explorer can tell you "Elastic Load Balancing cost USD 1.80", not "dev cost USD 3.40".
- **How it works:** a tag key used on your resources shows up in **Billing and Cost Management → Cost allocation tags** (UI as of 2026-12-16, from AWS's docs, not click-checked; Lab 1 uses the CLI instead), up to 24 hours after it was first used. You **activate** the keys you want; activating is free. From then on, Cost Explorer can **group** and **filter** costs by them. A few details matter:
  - **The delay:** Cost Explorer shows the change after its next data refresh, which can take up to 24 hours. That's why this module has two sittings.
  - **Backfill:** activation only counts from today. A **backfill** applies it to past costs too. Example: you started 2.1 on 3 November and activate the tags on 16 December. Without a backfill, Cost Explorer can group by tag only from 16 December; a backfill from `2026-11-01` regroups November and early December too. The rules: it starts on the 1st of a month, within the last 12 months, and you can ask once every 24 hours. It can't tag the past: it only counts resources that already had the tag at the time.
  - **Untagged costs:** some costs belong to no tagged resource, such as Cost Explorer's own API requests or tax. Grouped by a tag, they appear as **`phase$`**: the key, a `$`, and an empty value (`sum_groups.py`, which you'll use in Lab 5, prints it as `phase$ (untagged)` to make it easy to spot). A tagged cost appears as `phase$2`.
  - **Who can activate:** if you created your AWS account yourself in 0.0, it's *standalone*, and this works. If the account belongs to an employer or school, it's probably a *member* of an AWS Organization (a group of accounts managed together), and only the group's main account, the *management account*, can activate tags: your calls fail with `AccessDeniedException`.
  - **Exact names:** tag keys are case-sensitive: `env` and `Env` are different keys.
- **Applied in:** Labs 1 and 5.
- **Sources:** https://docs.aws.amazon.com/awsaccountbilling/latest/aboutv2/activating-tags.html · https://docs.aws.amazon.com/awsaccountbilling/latest/aboutv2/cost-allocation-backfill.html · https://docs.aws.amazon.com/aws-cost-management/latest/APIReference/API_GetCostAndUsage.html

### Tags find only what's tagged, in one region

- **Problem it solves:** `teardown.sh` ends with `check_tags.py`, which asks "is anything tagged `env=dev` left in `us-east-1`?". That's the right question for everything Terraform made. It can't see a resource someone made by hand without those tags, or one in another region. Both keep billing.
- **How it works:** for the things that bill while idle, also ask AWS **directly, in every region**:
  - instances;
  - Elastic IPs (a public IPv4 address reserved for your account, billed every hour whether or not it's attached to anything);
  - NAT Gateways;
  - unattached volumes;
  - load balancers.

  You did the same at the 0.6 and 1.6 gates; Gate C's T4 adds load balancers. When a tag check and a direct check disagree, the **direct check decides**.
- **Applied in:** Lab 4 and the debugging lab.

### Architecture decision records

- **Problem it solves:** six months from now someone asks "why are the tasks in *public* subnets? Isn't that insecure?". If the answer lives only in your memory, they'll either undo a good decision or keep a bad one out of fear.
- **How it works:** an **architecture decision record** (ADR) is a short file per decision, numbered, kept in the repo next to the code (`docs/adr/0001-…md`). The format comes from a 2011 blog post by Michael Nygard and is the most widely used one. The course adds one section to it:
  - **Status:** proposed, accepted, or superseded by ADR N.
  - **Context:** the situation, and what you had to balance (cost, risk, time, what you knew then).
  - **Options considered:** the course's addition; at least two.
  - **Decision:** what you chose, in one or two sentences.
  - **Consequences:** what becomes easier **and** what becomes harder.

  An ADR is never edited to change its decision. If the decision changes, a new ADR **supersedes** the old one, so the history stays readable.

  The consequences are where most ADRs are weak. "It's cheaper" alone isn't a consequence section. "Tasks get public IPs, so the security group is the only thing between them and the internet: a mistake in it exposes them directly" is.
- **Applied in:** Lab 6.
- **Source:** https://cognitect.com/blog/2011/11/15/documenting-architecture-decisions (Michael Nygard, "Documenting Architecture Decisions")

## 6. Labs

> **Region:** `us-east-1` for every lab, except the debugging lab's address (`us-west-2`).
>
> **Where:** `~/aws-devops-platform`, except Labs 3 and 4, which run in `~/clean-room/aws-devops-platform`.
>
> **Every new terminal:** 2.8's lines:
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
> **Templates:** `~/aws-devops-course/phases/phase-2/09-phase-2-gate/labs/templates/`. **Reference README:** `…/09-phase-2-gate/solutions/aws-devops-platform/README.md`: read it **after** your clean-room rebuild, not before.

### Lab 1 — Turn on cost by tag

- **Region:** `us-east-1` (Cost Explorer is served from there).
- **Task:** activate the course's three tag keys as cost allocation tags, and backfill them to the month Phase 2 started, so Lab 5 can report real costs. Do this **first**: Cost Explorer needs up to 24 hours before it uses them.

**1. See what the bill knows about your tags:**

```bash
aws ce list-cost-allocation-tags --tag-keys course phase env \
  --query 'CostAllocationTags[].[TagKey,Status,LastUsedDate]' --output text
```

Each line is a tag key, whether it's active, and the last month it was used on a resource.

**2. Activate all three.** One call, up to 20 keys:

```bash
aws ce update-cost-allocation-tags-status --cost-allocation-tags-status \
  TagKey=course,Status=Active TagKey=phase,Status=Active TagKey=env,Status=Active
```

**3. Backfill** to the first day of the month you started module 2.1. Dev's resources have carried `env=dev` since 2.2, so the backfill lets Lab 5 count all of Phase 2, not just from today. Write `FROM` in your notes: Lab 5 needs it.

```bash
FROM=2026-12-01        # yours: the first day of the month you started 2.1 (YYYY-MM-01, within the last 12 months)
aws ce start-cost-allocation-tag-backfill --backfill-from "${FROM}T00:00:00Z" \
  --query 'BackfillRequest.[BackfillFrom,BackfillStatus]' --output text
```

- **Expected result:**
  - step 1: three lines, `course`, `phase` and `env`, each `Inactive` (or `Active` if you've done this before) with a recent month as the last-used date;
  - step 2: an empty `Errors` list. Activating a key that's already active isn't an error; it changes nothing;
  - step 3: your `FROM` date and `PROCESSING`. (If you repeat it later and nothing has changed since the last successful backfill, AWS doesn't start a new one.)

- **If something goes wrong:**
  - **A key is missing from step 1:** it hasn't been seen on a resource yet (up to 24 hours after first use). All three have been on your resources since 2.2, so check the spelling: keys are case-sensitive.
  - **`AccessDeniedException`:** your account is a member of an AWS Organization (Concepts). Only the management account can activate tags. Note it in your evidence: K1–K4 can't pass without it, so ask whoever owns the organization, or a mentor, how they want you to show your costs instead. Then carry on with Lab 2.
  - **The backfill is refused:** check three things: `FROM` is the 1st of a month; it's within the last 12 months; you haven't asked in the last 24 hours.
- **Verification command:**

```bash
aws ce list-cost-allocation-tags --tag-keys course phase env --query 'CostAllocationTags[].Status' --output text   # expect: Active Active Active
aws ce list-cost-allocation-tag-backfill-history --query 'sort_by(BackfillRequests,&RequestedAt)[-1].BackfillStatus' --output text   # expect: PROCESSING (later: SUCCEEDED)
```

- **Teardown command:** none. Keep them active: it's free, and every later cost report uses them. (To undo: the same `update` call with `Status=Inactive`.)
- **Cost note:** 5 Cost Explorer requests ≈ USD 0.05 (if the tag calls are billed like other Cost Explorer requests).

### Lab 2 — A README someone else could rebuild from

- **Region:** none (local and GitHub). The merge publishes an image to ECR in `us-east-1`.
- **Task:** write the **Rebuild from scratch** section of `README.md`, from your own experience of bringing dev up, then merge it. Lab 3 is the test, so write it for a stranger: someone with the tools installed and access to the account and repo, who has never seen your terminal.

**1. Dev must be down,** so that the merge only publishes an image and doesn't deploy it:

```bash
./scripts/env_is_up.sh dev        # expect: up=false (if not: ./scripts/teardown.sh dev)
git switch main && git pull && git switch -c docs/rebuild-readme
```

**2. Write the section.** Copy the skeleton into your README and fill in every heading, with the exact commands:

```bash
cat ~/aws-devops-course/phases/phase-2/09-phase-2-gate/labs/templates/README-rebuild-section.md >> README.md
```

The skeleton has eight headings:

1. What must already exist: bootstrap, and the three GitHub secrets `AWS_DEPLOY_ROLE_ARN`, `AWS_PLAN_ROLE_ARN` and `ALERT_EMAIL`.
2. Tools and versions.
3. A new terminal's lines.
4. Which image to deploy.
5. Bring-up.
6. The first deployment's approval and the confirmation email.
7. How to check it works.
8. Teardown.

Gather your commands from 2.2 (`init` with `-backend-config`), 2.6 (`approve.sh`), 2.8 (`TF_VAR_alert_email`), and from your own notes. Write down what *you* actually type, not what you think a README should say.

**3. Merge it.**

```bash
git add README.md && git commit -m "README: rebuild from scratch" && git push -u origin docs/rebuild-readme
```

Open the pull request, let CI go green, merge it with **Create a merge commit**, and delete the branch (UI as of 2026-12-16). Its **Deploy** run publishes the merge's image; `Is dev up?` says `false`, so nothing is rolled out. Then tidy up:

```bash
git switch main && git pull && git branch -d docs/rebuild-readme && git fetch --prune
git ls-remote --heads origin docs/rebuild-readme        # expect: no output (if not: git push origin --delete docs/rebuild-readme)
```

- **Expected result:** the README has a **Rebuild from scratch** section with all eight parts filled in, and no `TODO` left; the Deploy run is green, with the rollout steps skipped.
- **Verification command:**

```bash
grep -c '^## Rebuild from scratch' README.md                                     # expect: 1
grep -c 'TODO' README.md                                                         # expect: 0
TAG="sha-$(git rev-parse HEAD | cut -c1-12)"
aws ecr describe-images --repository-name aws-devops-platform --image-ids imageTag="$TAG" \
  --query 'imageDetails[0].imageTags' --output text                              # expect: your sha-… tag
```

- **Teardown command:** done above (the branch). Nothing runs in AWS.
- **Cost note:** one more image in ECR (≈ USD 0.01/month); one PR and one Deploy run of Actions minutes.

### Lab 3 — The clean-room rebuild (R1–R6)

- **Region:** `us-east-1`.
- **Task:** in a clean shell and a fresh clone, bring dev up **using only your README**, log every gap you find, and run the gate's checks **R1–R6**.

**1. A clean shell.** `env -i` starts the next command with no environment variables except the ones you list. `--noprofile --norc` stops bash from loading your startup files, which would put your exports back.

```bash
env -i HOME="$HOME" PATH="$PATH" TERM="${TERM:-xterm-256color}" LANG="${LANG:-C.UTF-8}" bash --noprofile --norc
env | grep -cE '^(AWS_|TF_VAR_|IMAGE_TAG|ACCOUNT_ID)'       # expect: 0
date -u +%H:%M                                             # the start time: write it down
```

`HOME` and `PATH` are kept so your tools and your AWS profile are still found; `TERM` and `LANG` so the terminal displays properly. The prompt looks plain (something like `bash-5.2$`): that's the clean shell. If you close it, open it again with the same `env -i …` line and `cd ~/clean-room/aws-devops-platform`; nothing else is needed. Your SSH agent isn't passed in, so `git clone` may ask for your key's passphrase.

**2. A fresh clone, and the rebuild log.** Keep the log *outside* the repo, so the clone stays untouched for R1:

```bash
mkdir -p ~/clean-room && cd ~/clean-room
git clone git@github.com:<your-github-user>/aws-devops-platform.git
cd aws-devops-platform
printf '# Rebuild log\n\n| Time | What the README was missing or got wrong | What I did |\n|---|---|---|\n' > ~/clean-room/rebuild-log.md
```

**3. Follow the README, and only the README.** Open it in an editor or in GitHub, and go through **Rebuild from scratch** top to bottom, typing exactly what it says. The rule: **if the README doesn't say it, you can't do it**, until you've written a row in `~/clean-room/rebuild-log.md` saying what you needed and where you found it. Then do it and carry on. Don't fix the README yet: the log is the evidence, and Lab 6 fixes the README from it.

It's done when dev answers `/version` with main's latest commit (R2). Write down that time too.

**4. Run R1–R6.** Wait for two things: the `orders-dev-no-healthy-targets` alarm finishing its 10-minute warm-up, and the new confirmation email (the topic was recreated, so AWS sent a new link: click it). Then copy the **R1–R6** block from the gate file into `~/clean-room/r-checks.sh` and run it, keeping the commands and their output, with your account ID hidden:

```bash
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
bash -x ~/clean-room/r-checks.sh 2>&1 | sed "s/$ACCOUNT_ID/<account-id>/g" | tee ~/clean-room/r-checks.txt
```

`bash -x` prints each command (with a `+` in front) before its output, so the file shows both.

**5. Gate B re-runs (only if you need them).** Dev is up now, so this is the cheapest time to re-run a 2.2–2.8 debugging lab whose output you didn't keep (about USD 0.03–0.05 each). Use a **normal terminal** and your usual clone, `~/aws-devops-platform`, follow that module's debugging lab, and save its "Done when" output. Finish with its teardown step, except the final `teardown.sh`: Lab 4 does that. 2.1's debugging lab needs 2.1's own by-hand service, not dev: follow 2.1's labs, debugging lab and section 9 teardown, before Lab 4 (T5 checks it's gone).

- **Expected result:**
  - the rebuild takes 30–60 minutes, the first time;
  - the log has a few rows: a missing `export`, a flag, a step you did from memory;
  - every R check matches its `expect` line: R2 `verify: OK`; R3 the same digest twice; R4 `plan exit: 0`; R5 three alarms `OK`, one subscription ARN and the dashboard; R6 `allowed`, then three `implicitDeny`.

  **If you're stuck** because the README is missing something you can't work out: look it up in the module that taught it, log it, and carry on.
- **Verification command:**

```bash
grep -c 'implicitDeny' ~/clean-room/r-checks.txt             # expect: 3
grep -c '^plan exit: 0' ~/clean-room/r-checks.txt            # expect: 1 (the ^ skips the traced command line)
grep -c "$ACCOUNT_ID" ~/clean-room/r-checks.txt              # expect: 0 (no account ID left)
```

- **Teardown command:** go on to the debugging lab and Lab 4, the same day. If you must stop here, run `./scripts/teardown.sh dev`, and repeat this lab next time: R1–R6 and T1–T6 must come from the same day.
- **Cost note:** dev ≈ USD 0.05/hour while it's up, plus ≈ USD 0.01 for the bring-up's green task.

### Lab 4 — Tear down, and prove the account is clean (T1–T6)

- **Region:** `us-east-1` (T4 checks every region).
- **Task:** do the **debugging lab first** (section 7), so this lab's checks also cover it. Then take dev down with one command and run the gate's checks **T1–T6**, in the clean shell from Lab 3.

**1. Teardown and checks.** Copy the **T1–T6** block from the gate file into `~/clean-room/t-checks.sh`. T1 *is* the teardown, so this one command takes dev down and proves it:

```bash
cd ~/clean-room/aws-devops-platform
bash -x ~/clean-room/t-checks.sh 2>&1 | sed "s/$ACCOUNT_ID/<account-id>/g" | tee ~/clean-room/t-checks.txt
```

T4 asks every region in turn, so it takes a few minutes. T3 runs bootstrap's `plan` from your usual clone, because that's where its state is.

**2. Read every line** against its `expect` line. Anything unexpected is a finding, not a failure: T4 prints the region and the type, which is usually enough to work out where it came from. Then follow the gate's "If T1 or T2 fails / If T4 prints a line" steps under the T1–T6 block, and re-run only what failed.

- **Expected result:**
  - first: `12 digits` (your account ID is set);
  - T1: ends with `check_tags: nothing tagged env=dev left in us-east-1`, then `exit: 0`;
  - T2: `up=false`, three `0`s, the state listing with `terraform.tfstate` only, then `0`;
  - T3: `bucket` and `repository` (maybe also `oidc-provider` and `role`), then `gha-deploy gha-plan`, then `plan exit: 0`;
  - T4: no output at all;
  - T5: `[]`, `[]`, then no output;
  - T6: `1 0` (root has MFA, no root access keys), `[]`, a budget name, a billing alarm name.
- **Verification command:**

```bash
grep -c 'nothing tagged env=dev left' ~/clean-room/t-checks.txt                              # expect: 1 or more
grep -E ' (instance|elastic-ip|nat|unattached-volume|load-balancer) ' ~/clean-room/t-checks.txt | grep -v '^+' | wc -l   # expect: 0 (T4 found nothing)
grep -c "$ACCOUNT_ID" ~/clean-room/t-checks.txt                                              # expect: 0
```

- **Teardown command:** this lab *is* the teardown. Keep `~/clean-room` until Lab 6 has copied the outputs into your evidence file; section 9 removes it.
- **Cost note:** USD 0 after the teardown; the region loop's API calls are free.

### Lab 5 — What Phase 2 really cost (K1–K4)

- **Region:** `us-east-1`.
- **Task:** in the second sitting, at least 24 hours after Lab 1 **and** Lab 4, run the gate's checks **K1–K4**, look at what the untagged costs are, and write `docs/cost.md`.

**How to read the Cost Explorer command.** `get-cost-and-usage` is the CLI version of the Cost Explorer page you used in 0.0:

- `--time-period` is the date range; the `End` day itself isn't counted;
- `--granularity MONTHLY` gives one total per month (`DAILY`: one per day);
- `--metrics UnblendedCost` is the cost as billed for each use: for a single account, what you were charged;
- `--group-by Type=TAG,Key=phase` splits the total by the value of the `phase` tag; `Type=DIMENSION,Key=SERVICE` splits it by AWS service;
- `--filter` keeps only the costs that match, written as JSON.

**1. K1–K4.** From your usual clone, in a normal terminal with the usual lines: set `FROM` (your Lab 1 date), copy the **K1–K4** block from the gate file into `~/clean-room/k-checks.sh` and run it:

```bash
bash -x ~/clean-room/k-checks.sh 2>&1 | sed "s/$ACCOUNT_ID/<account-id>/g" | tee ~/clean-room/k-checks.txt
```

`sum_groups.py` (in the course's lab files) adds up Cost Explorer's JSON answer group by group. It reads only what you pipe into it.

**2. What's untagged?** `phase$` is everything without a `phase` tag. Ask which services it comes from (the `ABSENT` match option means "costs whose resources have no `phase` tag"):

```bash
SUM=~/aws-devops-course/phases/phase-2/09-phase-2-gate/labs/cost/sum_groups.py
aws ce get-cost-and-usage --time-period "Start=$FROM,End=$(date -u +%F)" --granularity MONTHLY --metrics UnblendedCost \
  --filter '{"Tags":{"Key":"phase","MatchOptions":["ABSENT"]}}' --group-by Type=DIMENSION,Key=SERVICE --output json \
  | python3 "$SUM"
```

**3. The rebuild day.** One day's dev cost, by service, against the estimate:

```bash
DAY=2026-12-16                               # yours: the day of your clean-room rebuild (Lab 3)
NEXT="$(date -u -d "$DAY + 1 day" +%F)"
aws ce get-cost-and-usage --time-period "Start=$DAY,End=$NEXT" --granularity DAILY --metrics UnblendedCost \
  --filter '{"Tags":{"Key":"env","Values":["dev"]}}' --group-by Type=DIMENSION,Key=SERVICE --output json \
  | python3 "$SUM" --each
```

Compare it with the estimate: hours dev was up that day × USD 0.050, plus the dashboard and alarms. (On macOS, `date -d` doesn't exist: type `NEXT` by hand.)

**4. Write `docs/cost.md`** from the template (`labs/templates/cost.md`), using the numbers above: Phase 2's real cost by phase; dev's by service; what's untagged and why; the rebuild day against the estimate; and the two numbers a teammate will ask for, **dev per day while up** and **the account per month while dev is down**.

- **Expected result:**
  - K1 three `Active`;
  - K2 your `FROM` date and `SUCCEEDED`;
  - K3 a few dollars in total, most of it `phase$2` (dev), a little `phase$1` (ECR, the state bucket) and some `phase$ (untagged)`;
  - K4 a few services, such as Elastic Load Balancing, Elastic Container Service and CloudWatch, with the load balancer usually the largest;
  - the untagged list shows services with no tagged resource behind them, such as Cost Explorer's own requests, or tax. The public IPv4 addresses of the load balancer and the task may also appear here (often under Amazon Virtual Private Cloud): AWS assigns them automatically, and they may not carry dev's tags. Write down what you find in `docs/cost.md`;
  - the rebuild day close to your estimate, minus whatever went to the untagged group. Service names may be worded differently from these.

  **If K3 shows only `phase$ (untagged)`, or K4 prints `no cost groups`:** Cost Explorer isn't grouping by your tags yet: less than 24 hours since activation, or the backfill is still `PROCESSING` (it can take longer than a day). Wait, and re-run. **If the rebuild day shows USD 0.00:** that day's data isn't in yet; Cost Explorer refreshes at least once a day.
- **Verification command:**

```bash
grep -c 'Active' ~/clean-room/k-checks.txt          # expect: 3 or more
grep -c 'TOTAL' ~/clean-room/k-checks.txt           # expect: 2
ls docs/cost.md                                     # expect: docs/cost.md
```

- **Teardown command:** none: nothing was created.
- **Cost note:** 6 Cost Explorer requests (more if an answer is split into pages, or you re-run) ≈ USD 0.06.

### Lab 6 — Decisions, summary, explanations; merge the evidence

- **Region:** none, unless you re-run a debugging lab for Gate B.
- **Task:** write the five ADRs, the summary, and E1–E3; fix the README from your rebuild log; fill in `docs/phase-2-evidence.md`; grade it; merge it. The summary is the page you'd hand an interviewer; the evidence file is what the gate is graded on.

```bash
git switch main && git pull && git switch -c docs/phase-2-gate
mkdir -p docs/adr
T=~/aws-devops-course/phases/phase-2/09-phase-2-gate/labs/templates
cp "$T/phase-2-evidence.md" docs/phase-2-evidence.md
cp "$T/phase-2-summary.md" docs/phase-2-summary.md
for n in 0001-public-subnets-no-nat 0002-single-dev-environment 0003-ecs-native-blue-green \
         0004-oidc-not-access-keys 0005-remote-state-s3-lockfile; do cp "$T/adr-template.md" "docs/adr/$n.md"; done
```

1. **ADRs.** Read the worked example first, `$T/adr-example-one-repository.md`: it records a decision you lived with but that isn't one of the five. Then write the five. You lived through each decision, so use what actually happened: the cost you measured in Lab 5, the stuck lock in 2.2, the approval in 2.6, bootstrap's local state from this module.
2. **README.** Fix every row of `~/clean-room/rebuild-log.md` in the README, and paste the log into the evidence file.
3. **Summary.** Fill in `docs/phase-2-summary.md`: one page, for a reader who has never seen the repo.
4. **Evidence.** Fill in every section:
   - **Gate A:** your self-check dates.
   - **Gate B:** each debugging lab's "Done when" output, plus one sentence per cause.
   - **Gate C:** `r-checks.txt`, `t-checks.txt`, `k-checks.txt`, your start time, your R2 time and your rebuild log.
   - **Gate D:** E1–E3, within the word counts.
5. **Grade it** with the rubric at `solutions/assessments/phase-2-exit-gate-key.md` in the course repo (deliberately not linked from the course pages). Quote the sentence that earns each point. Then fill in the Result table.

```bash
grep -c "$ACCOUNT_ID" docs/*.md docs/adr/*.md           # expect: 0 for every file
git add README.md docs && git commit -m "Phase 2 exit evidence, ADRs, summary, cost report" && git push -u origin docs/phase-2-gate
```

**If you brought dev up for a Gate B re-run in this sitting,** take it down before you merge: `./scripts/teardown.sh dev`, then `./scripts/env_is_up.sh dev` (expect `up=false`).

Open a pull request, let CI go green, merge it with a merge commit, and delete the branch (UI as of 2026-12-16). Dev is down, so its Deploy run only publishes.

- **Expected result:** five ADRs, each with Status, Context, at least two options, a Decision and good **and** bad consequences; a one-page summary; no empty section in the evidence file; the README now covers every row of the rebuild log; CI green.
- **Verification command:**

```bash
git switch main && git pull
ls docs/adr/ | grep -c '^000[1-5]-'                                                       # expect: 5
grep -L '## Consequences' docs/adr/000*.md                                                 # expect: no output (every ADR has the section)
ls docs/phase-2-evidence.md docs/phase-2-summary.md docs/cost.md                           # expect: all three, no error
grep -c "$ACCOUNT_ID" docs/phase-2-evidence.md                                             # expect: 0
[ "$(git rev-parse main)" = "$(git ls-remote origin refs/heads/main | cut -f1)" ] && echo "main matches GitHub"   # expect: main matches GitHub
```

- **Teardown command:** `git branch -d docs/phase-2-gate && git fetch --prune`; then `git branch -a --list '*phase-2-gate'` and `git ls-remote --heads origin docs/phase-2-gate` (expect no output from either). Then section 9.
- **Cost note:** one more image in ECR (≈ USD 0.015/month); one PR and one Deploy run. A Gate B re-run here adds dev time (≈ USD 0.05/hour).

## 7. Debugging lab

- **Region:** `us-east-1` for your checks; the problem is in `us-west-2`.
- **Scenario:** last week, during the incident drill, a teammate "tried something quickly" in the console, then said they'd cleaned up. Every check you have agrees: `teardown.sh` exits 0, and `check_tags.py` finds nothing. But a few days later, the bill grows by about 12 cents a day, on days when dev was never up.
- **How to create the broken state:** with the "every new terminal" lines done (dev up or down):

```bash
bash ~/aws-devops-course/phases/phase-2/09-phase-2-gate/labs/debug-hidden-leftover/break.sh
```

  Don't read the script first. It leaves **one** thing billing in your account, about USD 0.005 an hour, until you remove it.
- **Symptom you will see:**

```bash
python3 scripts/check_tags.py dev; echo "exit: $?"     # check_tags: nothing tagged env=dev left in us-east-1, exit: 0
```

  (Or, if dev is up: only dev's own resources.) Your tools say clean. Tomorrow, Cost Explorer grouped by `env` would show the new cost under `env$`, untagged, with no name attached.
- **Your task:**
  1. Explain why `check_tags.py` can't see it. There are two separate reasons.
  2. Find it, using only read-only AWS CLI commands. Which kind of resource bills while doing nothing? (Concepts: "Tags find only what's tagged".)
  3. Remove it, and prove it's gone.
  4. Which Gate C check would have caught it, even if you'd never heard of this lab?
  5. Write one sentence: what was left, why your tools missed it, and which output found it.
- **Done when:**

```bash
for r in $(aws ec2 describe-regions --query 'Regions[].RegionName' --output text); do
  aws ec2 describe-addresses --region "$r" --query 'Addresses[].PublicIp' --output text | sed "s/^/$r elastic-ip /"
done
# expect: no output
```

- **Teardown:** right away, before Lab 4, even if you haven't found it yet: it bills every hour.

```bash
for a in $(aws ec2 describe-addresses --region us-west-2 --filters Name=tag:lab,Values=debug-2-9 \
    --query 'Addresses[].AllocationId' --output text); do
  aws ec2 release-address --region us-west-2 --allocation-id "$a" && echo "released $a"
done
aws ec2 describe-addresses --region us-west-2 --filters Name=tag:lab,Values=debug-2-9 \
  --query 'length(Addresses)' --output text          # expect: 0
```

The diagnosis and model explanation are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`. Questions 1–3 are the gate's E1–E3: answer them in your own words in your evidence file too.

1. **A release, end to end.** From a merged pull request to users on the new version: what happens, where a person decides, and how a bad release is rolled back without anyone typing a rollback command.
2. **Terraform with more than one pair of hands.** Why S3 state with a lock file, what to do about a stale lock, why two CI roles, and how drift is found and fixed.
3. **Knowing users are hurting.** Your two SLOs and the error budget; what each of the two alarms that email you watches (2.6's deploy alarm rolls back instead of emailing); the order you answer an incident in.
4. Why does the clean-room rebuild need **both** a clean shell **and** a fresh clone? Name one kind of hidden state each one removes, and one thing the rebuild still doesn't test.
5. You activate the `env` cost allocation tag today. What does activation change, what does a backfill change, and what can neither of them fix?
6. `check_tags.py dev` exits 0, but the bill keeps growing. Give two reasons a tag-based check can miss a resource, and the command that finds it anyway.
7. What belongs in an ADR's Consequences section? Give one consequence of ADR 0001 (public subnets, no NAT) that makes something **harder**.
8. K3 shows some cost under `phase$`. What does that group mean, and name one thing in your account that ends up there.

## 9. Teardown

At the end of the first sitting, dev should already be down (Lab 4) and the debugging lab's address released (T4 showed nothing). At the end of the module:

```bash
cd ~/aws-devops-platform
export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
eval "$(aws configure export-credentials --profile p0-admin --format env)"

# 1. Dev, if it's up for any reason (safe to run when it's already down)
./scripts/teardown.sh dev; echo "exit: $?"                       # expect: … nothing tagged env=dev left …, exit: 0

# 2. The debugging lab's address, found by the tag only that lab uses (nothing else of yours carries it)
for a in $(aws ec2 describe-addresses --region us-west-2 --filters Name=tag:lab,Values=debug-2-9 \
    --query 'Addresses[].AllocationId' --output text); do
  aws ec2 release-address --region us-west-2 --allocation-id "$a" && echo "released $a"
done

# 3. The clean-room folder (copy anything you still need into docs/ first)
rm -rf ~/clean-room
```

**Confirm nothing is left:**

```bash
aws ec2 describe-addresses --region us-west-2 --filters Name=tag:lab,Values=debug-2-9 \
  --query 'length(Addresses)' --output text                                          # expect: 0
python3 scripts/check_tags.py dev; echo "exit: $?"                                   # expect: … nothing tagged env=dev left …, exit: 0
./scripts/env_is_up.sh dev                                                           # expect: up=false
aws cloudwatch list-dashboards --dashboard-name-prefix orders-dev --query 'length(DashboardEntries)' --output text   # expect: 0
aws cloudwatch describe-alarms --alarm-name-prefix orders-dev --query 'length(MetricAlarms)' --output text           # expect: 0
aws sns list-topics --query "length(Topics[?ends_with(TopicArn, ':orders-dev-alerts')])" --output text               # expect: 0
[ ! -e ~/clean-room ] && echo removed                                                # expect: removed
git branch -a --list '*rebuild-readme' '*phase-2-gate'                               # expect: no output
git ls-remote --heads origin docs/rebuild-readme docs/phase-2-gate                   # expect: no output
```

Then, once more, the all-region check for the kinds of idle-billing leftover this course has created (Gate C's T4):

```bash
for r in $(aws ec2 describe-regions --query 'Regions[].RegionName' --output text); do
  aws ec2 describe-instances --region "$r" --filters Name=instance-state-name,Values=pending,running,stopping,stopped \
    --query 'Reservations[].Instances[].InstanceId' --output text | sed "s/^/$r instance /"
  aws ec2 describe-addresses --region "$r" --query 'Addresses[].PublicIp' --output text | sed "s/^/$r elastic-ip /"
  aws ec2 describe-nat-gateways --region "$r" --filter Name=state,Values=pending,available \
    --query 'NatGateways[].NatGatewayId' --output text | sed "s/^/$r nat /"
  aws ec2 describe-volumes --region "$r" --filters Name=status,Values=available \
    --query 'Volumes[].VolumeId' --output text | sed "s/^/$r unattached-volume /"
  aws elbv2 describe-load-balancers --region "$r" \
    --query 'LoadBalancers[].LoadBalancerName' --output text | sed "s/^/$r load-balancer /"
done
# expect: no output
```

**Kept on purpose:**

- the three active cost allocation tags (free; every later cost report uses them);
- bootstrap (the state bucket, ECR and its images, the OIDC provider, `gha-deploy`, `gha-plan`): cents a month;
- the GitHub secrets;
- everything in `docs/`, and the README.

Phase 3 builds on all of it.

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-12-16. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** `us-east-1` (debugging lab: `us-west-2`).
- **Versions:** AWS CLI 2.34.49 · Terraform 1.17.2 · `hashicorp/aws` 6.75.0 · Python 3.12.16 · `hashicorp/setup-terraform@v4` · `aws-actions/configure-aws-credentials@v6` · `aws-actions/amazon-ecr-login@v2` · `actions/checkout@v7` · `actions/setup-python@v7` · runner `ubuntu-24.04`.
- **Notes (author dry run, not a verification):**
  - **Checked against the AWS CLI 2.33.14 service model:** the Cost Explorer operations and parameters (`list-cost-allocation-tags --tag-keys`, `update-cost-allocation-tags-status`, which returns `Errors`, at most 20 keys; `start-cost-allocation-tag-backfill --backfill-from`, first of a month within 12 months, once per 24 hours; `list-cost-allocation-tag-backfill-history`; the `get-cost-and-usage` `Tags` filter, including `ABSENT`).
  - **Checked against AWS's documentation:** the activation and backfill rules, and the `key$value` group names.
  - **Tested locally:** `sum_groups.py` against sample responses in the documented shape (several months, an estimated month, no groups, bad input); `break.sh` with `bash -n`.
  - **Not run:** anything against real AWS or GitHub, including:
    - the activation, the backfill and its timing;
    - the real `get-cost-and-usage` output and service names;
    - whether tag and backfill calls are billed;
    - the clean shell on macOS;
    - the Elastic IP allocation with tags;
    - every R, T and K check.
