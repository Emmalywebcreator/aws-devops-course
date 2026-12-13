---
phase: "phase-2"
moduleId: "2.4"
title: "Terraform in CI + drift detection"
goal: "Check every infrastructure pull request in CI (format, validate, and a read-only plan of dev), and catch drift between the code and AWS with a daily plan."
timeEstimate: "6.5-8h"
costEstimate: "<$1"
costAssumptions: "us-east-1, on-demand, no free tier; prices from the AWS price list 2026-12-13 (as 2.1): dev env ≈ USD 0.050/h, up about 3-3.5 h in this module ≈ USD 0.18; IAM free; GitHub Free Actions minutes (2,000/month private), ≈ 100 min in the module + ≈ 30 min/month for the daily drift check; if you skip teardown ≈ $1.20/day"
lastVerified: null
prerequisites: ["2.3"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "terraform": "1.17.2"
  "hashicorp/aws": "6.75.0"
  "hashicorp/setup-terraform": "v4"
  "aws-actions/configure-aws-credentials": "v6"
  "aws-actions/amazon-ecr-login": "v2"
  "actions/checkout": "v7"
  "runner": "ubuntu-24.04"
---

# Phase 2 · Module 2.4 — Terraform in CI + drift detection

## 1. Goal

Check every infrastructure pull request in CI (format, validate, and a read-only plan of dev), and catch drift between the code and AWS with a daily plan.

## 2. Prerequisites

- **Modules:** [2.3 Continuous deployment + rollback basics](../03-continuous-deployment/module.md): `deploy.yml`, the `deploy-dev` policy (CI ships code, a person changes infrastructure), `verify_deploy.sh`. Also used directly:
  - [2.2 Terraform for real](../02-terraform-for-real/module.md): remote state and its lock, `-detailed-exitcode`, `teardown.sh`.
  - [1.5 CI publishes images to ECR via OIDC](../../phase-1/05-ci-publish-ecr/module.md): the OIDC provider, trust policies and their **subject**, repository secrets.
  - [1.4 Terraform intro](../../phase-1/04-terraform-intro/module.md): `fmt`, `validate`, `plan`, drift.
  - [1.3 Continuous integration](../../phase-1/03-ci-github-actions/module.md): pull request checks, `concurrency`, "never merge a red pull request".
- **Tools installed:** Terraform 1.17.2, AWS CLI 2.33.14 with your `aws login` session.
- **Access:** your AWS account (admin user) and GitHub.
- Update the course clone for the lab files: `git -C ~/aws-devops-course pull`.

> **End every sitting with the teardown** (section 9): `./scripts/teardown.sh dev`. Labs 1 and 2 don't need dev up at all.

## 3. Time estimate

**6.5–8 hours**, over two sittings. Dev is up for about 3–3.5 hours (Labs 3, 4 and the debugging lab).

| Lab | Time |
|---|---|
| 1 — A read-only role for plans | 1–1.5 h |
| 2 — `terraform.yml`: checks and a plan on every pull request | 1.5–2 h |
| 3 — Review an infrastructure change by its plan | 1–1.5 h |
| 4 — Drift: catch a change made outside Terraform | 1 h |
| Debugging lab | 1 h |
| Teardown | 0.5 h |
| Reading the concepts | 0.5 h |

## 4. Cost estimate

**Under USD 1** (about USD 0.20) if you end every sitting with the teardown. Unit prices are 2.1's (AWS price list, `us-east-1`, checked 2026-12-13).

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| Dev environment (ALB + 1 task + 3 public IPv4) | **yes, every hour it's up** | ≈ USD 0.050/h (ALB 0.0225 + task 0.0123 for Fargate 0.25 vCPU / 0.5 GB (2.2) + 3 × 0.005; ALB capacity units negligible at lab traffic) | ≈ 3–3.5 h | ≈ USD 0.18 |
| `gha-plan` role and its policy | no | IAM has no charge | — | USD 0 |
| S3 state reads and lock writes from CI | per request | S3 Standard request prices (2.2) | a few hundred requests | ≈ USD 0 |
| ECR images from merges | per GB-month | USD 0.10/GB-month | about 3 more images of ≈ 0.1 GB each (1.6's image size), within the 10-image lifecycle cap (2.3) | ≈ USD 0.03/month |
| GitHub Actions minutes | only while running | GitHub Free: 2,000 minutes/month for private repos (1.3); each job rounded up to whole minutes | per PR push: CI `test` + `image` ≈ 3 min (1.3), `static` ≈ 2 min (one provider download) + `plan` ≈ 2–3 min ≈ 8 min; 7 pushes (Lab 2 ×3, Lab 3 ×2, debugging lab ×2) ≈ 55 min. Per merge, Deploy (2.3) ≈ 6 min; 3 merges ≈ 18 min. Manual drift runs (Lab 4 ×3, section 9 ×1) ≈ 3 min each ≈ 12 min. Total ≈ 85–100 min. Then the daily drift check: ≈ 1 min with dev down ≈ 30 min/month | USD 0 |

- **Pricing assumptions:** Region `us-east-1`; on-demand; no free tier assumed for AWS; GitHub Free for Actions.
- **Total if you follow the teardown steps:** under USD 1.
- **Ongoing after teardown:** the ECR images (≈ USD 0.10/month at the cap) and ≈ 30 Actions minutes a month for the daily drift check, which comes out of the free allowance.
- **If you skip teardown: about USD 1.20/day** (2.2's figure: ALB 0.54 + task 0.30 + 3 addresses 0.36).

## 5. Concepts

> Each concept is short and used straight away in a lab.

### Review the plan, not just the code

- **Problem it solves:** since 2.3, a person applies infrastructure changes. But a reviewer looking at a pull request sees *code*: `retention_in_days = 14`. What they need to know is what will *happen*: one log group changed in place? Or a load balancer destroyed and recreated, with a new address? Only `terraform plan` says, and in 2.2 only the person with admin credentials could run it.
- **How it works:** a new workflow, `terraform.yml`, runs on every pull request that touches `infra/`:
  - **`static`** (no AWS at all): `terraform fmt -check` (is the code formatted the standard way?) and `terraform validate` in each root folder (does it make sense: names, types, references?). These catch cheap mistakes in seconds.
  - **`plan`**: a `terraform plan` of dev, against the real state and the real AWS resources, written into the run's **summary page**. The reviewer reads the plan next to the diff.

  If dev is torn down, the plan shows everything as `+ create`. That still shows exactly what your change adds.
- **Applied in:** Labs 2 and 3.

### Pull requests run code nobody has reviewed yet

- **Problem it solves:** the `plan` job needs AWS credentials. A pull request runs the workflow file **from its own branch**. So anyone who can push a branch can edit the workflow and run any command with the job's role. If pull requests got `gha-deploy`, any branch could deploy before review.
- **How it works:** a second role, **`gha-plan`**, built for this:
  - its **trust policy** accepts two OIDC subjects (1.5): `…:pull_request` (a workflow started by a pull request) and `…:ref:refs/heads/main` (the scheduled drift check, which runs on `main`). `gha-deploy` stays `main`-only;
  - its **permissions** are read-only: the same read list as `deploy-dev` (2.3), plus *reading* dev's state, plus taking and releasing the state **lock**. It can't write the state or change any resource.

  If a branch abuses it, the worst it can do is read: list your resources and read the state. That's still sensitive (state can hold resource details and, in some setups, secrets), which is one more reason the repo stays yours and private, and state never goes in Git.
- **Applied in:** Lab 1 and the debugging lab.
- **Source:** https://docs.github.com/en/actions/reference/security/oidc (subject claims by event).

### Who applies, and when

- **Problem it solves:** the plan is reviewed, the pull request approved. Who runs `apply`? CI can't (2.3: the deploy role can't change infrastructure). If you merge first, the next **Deploy** run tries the change and fails with `AccessDenied`.
- **How it works:** in this course, **a person applies the reviewed branch, then merges straight away**:
  1. the pull request's plan shows only what you expect;
  2. you apply *that branch* locally with the image that's live (so nothing else changes);
  3. the plan job, re-run, now says **No changes**: the branch and AWS agree;
  4. you merge; Deploy's apply finds only the new image to roll out.

  If you merged first anyway: Deploy goes red at the apply; apply from `main` yourself, then **Re-run failed jobs** on the Deploy run (UI as of 2026-12-13). (Teams often automate this step with a dedicated tool that applies from the pull request; the order of operations is the same.)
- **Applied in:** Lab 3.

### Drift, and how to catch it

- **Problem it solves:** **drift** is a difference between what the code says and what exists in AWS (1.4): someone changed a setting in the console during an incident, a script "fixed" something, a teammate tested a change and forgot it. Terraform only notices when someone next runs `plan`, possibly weeks later, in the middle of an unrelated change.
- **How it works:** the `drift` job runs `terraform plan -detailed-exitcode` on dev. It runs once a day, on a `schedule:` trigger (a time written in **cron** format: `17 6 * * *` means 06:17 UTC every day). It also runs when you press **Run workflow** (the `workflow_dispatch` trigger). `-detailed-exitcode` (2.2) makes the exit code meaningful: `0` = no differences (green), `2` = drift (red, with the plan in the summary). GitHub emails a failed scheduled run to the person who last changed the schedule in the workflow file: you. When dev is down there's nothing to compare, and the job says so and stays green.

  On drift, a person decides:
  - **revert:** the code is right; `apply` puts AWS back;
  - **adopt:** the change was right; change the code to match (through a pull request), so `plan` is clean again.
- **Applied in:** Lab 4.
- **Source:** https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows (`schedule`, `workflow_dispatch`).

### One state, several pipelines: the lock

- **Problem it solves:** a pull request's plan, the drift check and a deploy can now run at the same moment against the same state.
- **How it works:** every Terraform run in CI takes the state lock (2.2). With **`-lock-timeout=10m`** it waits up to 10 minutes for the lock instead of failing at once. So a plan never reads the state halfway through an apply. `teardown.sh` now waits the same way, in case the daily drift check is running when you tear down. Both workflows use `concurrency` with `cancel-in-progress: false`, so a run that may hold the lock is never cancelled halfway (2.3).
- **Applied in:** Labs 2 and 4 (`scripts/tf_plan.sh`, `deploy.yml`).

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
> **Reference solution:** `~/aws-devops-course/phases/phase-2/04-terraform-in-ci/solutions/aws-devops-platform/` (`infra/`, `scripts/`, `.github/workflows/`).

### Lab 1 — A read-only role for plans

- **Region:** `us-east-1`.
- **Task:** add `gha-plan` to `infra/bootstrap`, prove what it can and can't do, and store its ARN as a repository secret. Dev can stay down.

```bash
git switch main && git pull && git switch -c feature/terraform-ci
```

1. **Share the read list.** In `infra/bootstrap/deploy-permissions.tf`, the `ReadForPlan` action list moves into a local, `terraform_read_actions`, so both roles use the same one. Copy the file from the reference solution and compare it with yours (`git diff`): the `locals` block gains the list, and `ReadForPlan` now says `actions = local.terraform_read_actions`. The policy itself doesn't change.
2. **The role.** Copy `infra/bootstrap/plan-role.tf` from the reference solution, and add the `plan_role_arn` output from its `outputs.tf` to yours. Read `plan-role.tf` with the concepts: the two subjects in the trust policy; `DevStateRead` (read only); `DevLock` (the `.tflock` object only).

```bash
terraform -chdir=infra/bootstrap plan        # read: 2 to add (gha-plan and its plan-dev policy), 0 to change
terraform -chdir=infra/bootstrap apply
```

**Prove the boundaries** with the policy simulator (2.3):

```bash
PLAN_ROLE="$(terraform -chdir=infra/bootstrap output -raw plan_role_arn)"
STATE="arn:aws:s3:::tfstate-${ACCOUNT_ID}-us-east-1/envs/dev/terraform.tfstate"
sim() { aws iam simulate-principal-policy --policy-source-arn "$PLAN_ROLE" "$@" \
          --query 'EvaluationResults[].[EvalActionName,EvalResourceName,EvalDecision]' --output text; }
sim --action-names s3:GetObject s3:PutObject --resource-arns "$STATE"
sim --action-names s3:PutObject --resource-arns "$STATE.tflock"
sim --action-names ecs:DescribeServices ec2:DescribeVpcs
sim --action-names ecs:UpdateService ecs:RegisterTaskDefinition logs:PutRetentionPolicy
```

**The secret** (UI as of 2026-12-13, from GitHub's docs, not click-checked): your repo → **Settings** → **Secrets and variables** → **Actions** → **New repository secret**. Name: **`AWS_PLAN_ROLE_ARN`**, value: the ARN printed by `echo "$PLAN_ROLE"` → **Add secret**.

- **Expected result:**
  - `plan` shows `+ aws_iam_role.gha_plan` and `+ aws_iam_role_policy.gha_plan_dev`, `Plan: 2 to add, 0 to change, 0 to destroy.` (no change to `deploy-dev`: moving the list didn't change the policy);
  - the simulator prints `s3:GetObject … allowed` and `s3:PutObject …terraform.tfstate implicitDeny`;
  - then `s3:PutObject ….tflock allowed`;
  - then both describes `allowed`;
  - then `ecs:UpdateService`, `ecs:RegisterTaskDefinition` and `logs:PutRetentionPolicy` all `implicitDeny`;
  - the repo's secrets list shows `AWS_DEPLOY_ROLE_ARN` and `AWS_PLAN_ROLE_ARN`.
- **Verification command:**

```bash
aws iam get-role --role-name gha-plan \
  --query 'Role.AssumeRolePolicyDocument.Statement[0].Condition.StringEquals."token.actions.githubusercontent.com:sub"' --output text | tr '\t' '\n'
# expect two lines: repo:<you>@<id>/aws-devops-platform@<id>:pull_request  and  …:ref:refs/heads/main
terraform -chdir=infra/bootstrap plan -detailed-exitcode >/dev/null; echo "plan exit: $?"     # expect: plan exit: 0
```

- **Teardown command:** none: the role is part of the long-lived `bootstrap` (free). 1.5's section 9 removes the bootstrap at the end of the course.
- **Cost note:** USD 0.

### Lab 2 — `terraform.yml`: checks and a plan on every pull request

- **Region:** `us-east-1` (GitHub runs it).
- **Task:** add the workflow and two small scripts, open the pull request, read its plan, then see `fmt` catch a formatting slip.

Copy from the reference solution into the same paths, and read each:

- **`scripts/env_is_up.sh dev`** prints `up=true` or `up=false`: 2.3's "Is dev up?" logic, moved into a script because two workflows now need it. Run it: `./scripts/env_is_up.sh dev` (expect `up=false` with dev down).
- **`scripts/tf_plan.sh dev`**: `init` with the state bucket, then `plan -detailed-exitcode -lock-timeout=10m` with the image tag dev runs now (from the state's `image_tag` output), so the plan shows what the **code** changes, not a new release.
- **`scripts/teardown.sh`**: one change, `-lock-timeout=10m` on the destroy (concepts: the lock).
- **`.github/workflows/deploy.yml`**: two small changes. "Is dev up?" now calls `env_is_up.sh`, and the apply has `-lock-timeout=10m` (a plan may hold the lock for a minute).
- **`.github/workflows/terraform.yml`**: the triggers (`pull_request` with `paths:` so only infrastructure changes run it; `schedule`; `workflow_dispatch`), the three jobs and their `if:` conditions (concepts). Note `TF_PLUGIN_CACHE_DIR` in `static`: it tells Terraform where to keep downloaded providers (the plugins it uses to talk to AWS, 1.4), so both folders can reuse one download of the 800 MB AWS provider instead of fetching it twice. (Terraform reuses the cache only when the lock file has a checksum for the runner's platform, `linux_amd64`. If you work on macOS or Windows and CI downloads twice anyway, add it once: `terraform -chdir=<folder> providers lock -platform=linux_amd64 -platform=<yours>` and commit the lock files.)

```bash
./scripts/env_is_up.sh dev
git add infra scripts .github/workflows
git status --short      # deploy-permissions.tf, plan-role.tf, outputs.tf, env_is_up.sh, tf_plan.sh, teardown.sh, deploy.yml, terraform.yml
git commit -m "Terraform in CI: fmt/validate and a read-only plan on pull requests, daily drift check"
git push -u origin feature/terraform-ci
```

Open the pull request. In its checks: **CI / test**, **CI / image**, **Terraform / static**, **Terraform / plan**. Open **Terraform / plan** → the run's **Summary**.

**Now break the formatting** (on the same branch): in `infra/modules/ecs-service/main.tf`, change `retention_in_days = 7` to `retention_in_days=7`, then:

```bash
git commit -am "Formatting slip" && git push
```

Wait for **Terraform / static** to fail, read its log, then fix and push:

```bash
terraform fmt -recursive infra      # prints the file it fixed
git commit -am "terraform fmt" && git push
```

Merge (merge commit) once everything is green, and delete the branch.

```bash
git switch main && git pull && git branch -d feature/terraform-ci && git fetch --prune
```

- **Expected result:**
  - the first push: `static` and `plan` green. The plan summary says `dev is down, so this plan shows a full build`, then `**Changes:** …` and a plan ending `Plan: 23 to add, 0 to change, 0 to destroy.`;
  - the formatting slip: **Terraform / static** red at **Format check (terraform fmt)**, its log listing `infra/modules/ecs-service/main.tf` and a diff (`-  retention_in_days=7` / `+  retention_in_days = 7`); `plan` doesn't run (it `needs: static`);
  - after `terraform fmt`: all green again;
  - after the merge, a **Deploy** run (2.3) publishes the image and, with dev down, deploys nothing.
- **Verification command:**

```bash
terraform fmt -check -recursive infra; echo "fmt exit: $?"         # expect: fmt exit: 0
git log --oneline -1 origin/main -- .github/workflows/terraform.yml  # expect: your merge's commit
```

- **Teardown command:** none (nothing in AWS).
- **Cost note:** ≈ 5 Actions minutes per push.

### Lab 3 — Review an infrastructure change by its plan

- **Region:** `us-east-1`.
- **Task:** with dev up, propose a change through a pull request, review its plan, apply the reviewed branch, merge.

**Bring dev up** (2.2):

```bash
terraform -chdir=infra/envs/dev init -backend-config="bucket=tfstate-${ACCOUNT_ID}-us-east-1"
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"
```

**The change:** keep app logs for 14 days instead of 7.

```bash
git switch -c feature/log-retention
sed -i 's/retention_in_days = 7/retention_in_days = 14/' infra/modules/ecs-service/main.tf
git diff
git commit -am "Keep app logs for 14 days" && git push -u origin feature/log-retention
```

Open the pull request and read **Terraform / plan**'s summary. Then, as the person who applies (concepts):

```bash
LIVE="$(terraform -chdir=infra/envs/dev output -raw image_tag)"; echo "$LIVE"
terraform -chdir=infra/envs/dev plan -var "image_tag=$LIVE"     # the same plan as the PR's? Then:
terraform -chdir=infra/envs/dev apply -var "image_tag=$LIVE"
```

On the pull request, re-run the plan job (UI as of 2026-12-13: the **Terraform / plan** check → **Details** → **Re-run jobs** → **Re-run failed and successful jobs**, or push an empty commit: `git commit --allow-empty -m "re-plan" && git push`). Then merge, and watch the **Deploy** run.

- **Expected result:**
  - the PR's plan: `# module.ecs_service.aws_cloudwatch_log_group.app will be updated in-place`, `~ retention_in_days = 7 -> 14`, `Plan: 0 to add, 1 to change, 0 to destroy.`: the diff and the plan say the same thing, and nothing else moves;
  - your local plan matches it; `apply` ends `Apply complete! Resources: 0 added, 1 changed, 0 destroyed.`;
  - the re-run plan says **No changes.**;
  - after the merge, **Deploy** is green: it rolls out the merge's image (a new task definition), nothing else, and `verify_deploy.sh` says `OK`.
- **Verification command:**

```bash
aws logs describe-log-groups --log-group-name-prefix /ecs/orders-dev --query 'logGroups[0].retentionInDays' --output text   # expect: 14
git switch main && git pull && git branch -d feature/log-retention
./scripts/verify_deploy.sh dev "sha-$(git rev-parse HEAD | cut -c1-12)"; echo "exit: $?"                                  # expect: verify: OK …, exit: 0
```

- **Teardown command:** continue to Lab 4; if you stop here, `./scripts/teardown.sh dev`, then section 9's **Confirm nothing is left**.
- **Cost note:** dev ≈ USD 0.05/hour while up.

### Lab 4 — Drift: catch a change made outside Terraform

- **Region:** `us-east-1`.
- **Task:** change a setting by hand (as a teammate might during an incident), let the drift check find it, and revert it.

**First, a clean check:** on GitHub (UI as of 2026-12-13): **Actions** → **Terraform** (left list) → **Run workflow** → branch `main` → **Run workflow**. Wait for it.

**Now drift** (imagine a teammate lowered log retention to one day to save money during an incident):

```bash
aws logs put-retention-policy --log-group-name /ecs/orders-dev --retention-in-days 1
```

Run the **Terraform** workflow again, the same way, and open its summary. Decide: revert or adopt? Here the code is right (you agreed on 14 days in Lab 3), so revert:

```bash
LIVE="$(terraform -chdir=infra/envs/dev output -raw image_tag)"
./scripts/tf_plan.sh dev; echo "exit: $?"            # the same plan, locally (exit 2 = changes)
terraform -chdir=infra/envs/dev apply -var "image_tag=$LIVE"
```

Run the workflow a third time.

- **Expected result:**
  - first run: job `drift` green, summary `No drift: dev matches the code on main.`;
  - after the hand change: `drift` **red**, summary `Drift: dev differs from the code on main` with `~ retention_in_days = 1 -> 14` and `Plan: 0 to add, 1 to change, 0 to destroy.`;
  - locally, `tf_plan.sh` prints the same plan and `exit: 2`; `apply` changes 1;
  - third run: green again.
- **Verification command:**

```bash
./scripts/tf_plan.sh dev >/dev/null 2>&1; echo "exit: $?"                                                                    # expect: exit: 0
aws logs describe-log-groups --log-group-name-prefix /ecs/orders-dev --query 'logGroups[0].retentionInDays' --output text   # expect: 14
```

- **Teardown command:** continue to the debugging lab, or `./scripts/teardown.sh dev`, then section 9's **Confirm nothing is left**.
- **Cost note:** dev ≈ USD 0.05/hour; each drift run ≈ 3 Actions minutes with dev up.

## 7. Debugging lab

- **Region:** `us-east-1`.
- **Scenario:** a teammate noticed that `gha-plan` and `gha-deploy` have different trust policies and changed `gha-plan`'s trust policy in the console to match. The next pull request's plan fails before Terraform even starts.
- **How to create the broken state:** with the "every new terminal" lines done (dev can be up or down):

```bash
bash ~/aws-devops-course/phases/phase-2/04-terraform-in-ci/labs/debug-plan-trust/break.sh
```

  Then open a pull request with a small change under `infra/` (for example a comment line in `infra/envs/dev/main.tf`).
- **Symptom you will see:** **Terraform / static** green; **Terraform / plan** red at **Get temporary AWS credentials (OIDC, read-only role)**, with `Could not assume role with OIDC: Not authorized to perform sts:AssumeRoleWithWebIdentity`. Meanwhile the **drift** check on `main` (Run workflow) still works.
- **Your task:**
  1. The same role works from `main` but not from a pull request. What is different about the token GitHub sends from a pull request? (1.5, and the concepts here.)
  2. Show what the trust policy accepts now, with one AWS CLI command.
  3. Which tool shows the difference between that and the code without reading JSON by eye?
  4. Fix it so that it stays fixed, and write one sentence: what was wrong, and which output proved it.
- **Done when:** the pull request's **Terraform / plan** is green after **Re-run failed jobs** (UI as of 2026-12-13: the failed check → **Details** → **Re-run jobs** → **Re-run failed jobs**), and:

```bash
terraform -chdir=infra/bootstrap plan -detailed-exitcode >/dev/null; echo "plan exit: $?"     # expect: plan exit: 0
aws iam get-role --role-name gha-plan --query 'Role.AssumeRolePolicyDocument' --output json | grep -c ':pull_request'   # expect: 1
```

  Close the pull request without merging (or merge it: it changes only a comment).
- **Teardown:** section 9.

The diagnosis and model explanation are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. What do `terraform fmt -check` and `terraform validate` catch, and why can they run without any AWS credentials?
2. Why does the `plan` job use `gha-plan` and not `gha-deploy`? What could a branch do with `gha-deploy`?
3. `gha-plan` can't write the state, but it can write `terraform.tfstate.tflock`. Why?
4. Run `./scripts/tf_plan.sh dev; echo $?` with dev up and no changes. What does it print last, and what would `2` mean in a pull request and in the drift job?
5. Why does `tf_plan.sh` plan with the image tag that's live, not with the branch's commit?
6. You merged an approved infrastructure change before anyone applied it. What happens next in the Deploy run, and how do you recover?
7. The drift check is red: someone changed the target group's health check interval by hand, from 30 to 10 seconds. Describe the two ways to resolve it, and how you'd choose.
8. Why do both `deploy.yml` and `tf_plan.sh` use `-lock-timeout=10m`? What happened in 2.2 without it?

## 9. Teardown

**At the end of every sitting:**

```bash
cd ~/aws-devops-platform
export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
eval "$(aws configure export-credentials --profile p0-admin --format env)"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
./scripts/teardown.sh dev; echo "exit: $?"            # expect: … nothing tagged env=dev left …, exit: 0
```

Don't merge to `main` or run the **Terraform** workflow while `teardown.sh` runs: wait for `exit: 0`.

**Then run the drift check once more** (UI as of 2026-12-13: Actions → **Terraform** → **Run workflow**): job `drift` green, summary `dev is down: nothing to check for drift.`, and the Terraform steps **skipped**.

**Confirm nothing is left:**

```bash
python3 scripts/check_tags.py dev; echo "exit: $?"                                                  # expect: … nothing tagged env=dev left …, exit: 0
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/dev/" | grep -c tflock                           # expect: 0 (no lock left by a plan)
# If it prints 1 and no workflow run is in progress (Actions tab), a cancelled or timed-out plan left its lock:
# run any plan to see the lock ID in the error, then: terraform -chdir=infra/envs/dev force-unlock <ID>   (2.2)
./scripts/env_is_up.sh dev                                                                          # expect: up=false
```

**Kept on purpose:**
- `gha-plan`, its `plan-dev` policy and the `AWS_PLAN_ROLE_ARN` secret (free);
- `terraform.yml`: the daily drift check runs on `main`, finds dev down, and stays green (≈ 1 Actions minute a day). To stop it: Actions → **Terraform** → **…** → **Disable workflow** (UI as of 2026-12-13);
- the 14-day log retention in the code (it costs nothing while dev is down).

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-12-13. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** `us-east-1`.
- **Versions:** Terraform 1.17.2 · `hashicorp/aws` 6.75.0 · `hashicorp/setup-terraform@v4` · `aws-actions/configure-aws-credentials@v6` · `aws-actions/amazon-ecr-login@v2` (in `deploy.yml`) · `actions/checkout@v7` · runner `ubuntu-24.04`.
- **Notes (author dry run, not a verification):** `terraform fmt -check` and `validate` passed for `bootstrap` and `envs/dev`; both workflows parse as YAML. Against a local mock of AWS (moto 5.2.7): upgrading a 2.3 `bootstrap` added `gha-plan` and `plan-dev` (2 to add; the `deploy-dev` policy came out unchanged); the trust policy listed both subjects; the debugging lab's `break.sh` removed exactly the `:pull_request` subject, `plan` showed it as drift and `apply` restored it; `env_is_up.sh` printed `up=false` for no cluster, a cluster without the service and a service scaled to 0, `up=true` at 1 task, and exited 1 when AWS couldn't be reached. **Not run against real AWS or GitHub:** both workflows, OIDC from a pull request, `tf_plan.sh` against real state, the lock waits, the policy simulator results, and a run by a human.
