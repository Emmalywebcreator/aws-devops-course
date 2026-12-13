---
phase: "phase-2"
moduleId: "2.6"
title: "Safe releases II: blue/green, approval, automatic rollback"
goal: "Release every change to dev with ECS blue/green: the new version is tested on a separate port, a person approves it before users see it, and an alarm rolls it back automatically if users start getting errors."
timeEstimate: "8-10h"
costEstimate: "<$1"
costAssumptions: "us-east-1, on-demand, no free tier; prices from the AWS price list 2026-12-13 (as 2.1): dev env ≈ USD 0.050/h, up about 4-5 h ≈ USD 0.25; a second task + public IPv4 ≈ USD 0.017/h during each deployment (≈ 15-20 min each, ≈ 10 deployments ≈ USD 0.05); one CloudWatch alarm USD 0.10/alarm-month, prorated, only while dev exists; GitHub Free Actions minutes ≈ 120 min; if you skip teardown ≈ $1.21/day"
lastVerified: null
prerequisites: ["2.5"]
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

# Phase 2 · Module 2.6 — Safe releases II: blue/green, approval, automatic rollback

## 1. Goal

Release every change to dev with ECS blue/green: the new version is tested on a separate port, a person approves it before users see it, and an alarm rolls it back automatically if users start getting errors.

## 2. Prerequisites

- **Modules:** [2.5 Safe releases I](../05-versioned-immutable-artifacts/module.md): immutable tags, releases, rollback by digest, and the three release strategies (rolling, blue/green, canary). Also used directly:
  - [2.4 Terraform in CI + drift detection](../04-terraform-in-ci/module.md): `tf_plan.sh`, the drift check, "a person applies infrastructure changes".
  - [2.3 Continuous deployment + rollback basics](../03-continuous-deployment/module.md): `deploy.yml`, `deploy-dev`, `iam:PassRole`, the circuit breaker, `verify_deploy.sh`.
  - [2.2 Terraform for real](../02-terraform-for-real/module.md): the `ecs-service` module, the ALB, the target group and its health check.
  - [1.1 The app](../../phase-1/01-app-local/module.md) and [1.3 Continuous integration](../../phase-1/03-ci-github-actions/module.md): `app/main.py`, `pytest`, `monkeypatch`.
- **Tools installed:** Terraform 1.17.2; Python 3.12 with the repo's `requirements-dev.txt`; the AWS CLI, **upgraded to 2.34.49 in Lab 1**.
- **Access:** your AWS account (admin user) and GitHub.
- Update the course clone for the lab files: `git -C ~/aws-devops-course pull`.

> **End every sitting with the teardown** (section 9): `./scripts/teardown.sh dev`. Lab 1 doesn't need dev up.

## 3. Time estimate

**8–10 hours**, over two or three sittings. Dev is up for about 4–5 hours (Labs 2–4 and the debugging lab).

| Lab | Time |
|---|---|
| 1 — Failure flags, and a newer AWS CLI | 1–1.5 h |
| 2 — Blue/green in the service module | 2 h |
| 3 — A release with an approval step | 1–1.5 h |
| 4 — Two rollbacks: rejected, and automatic | 1.5 h |
| 5 — The release runbook | 0.5–1 h |
| Debugging lab | 1–1.5 h |
| Teardown | 0.5 h |
| Reading the concepts | 0.5 h |

## 4. Cost estimate

**Under USD 1** (about USD 0.30) if you end every sitting with the teardown. Unit prices are 2.1's (AWS price list, `us-east-1`, checked 2026-12-13).

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| Dev environment (ALB + 1 task (Fargate 0.25 vCPU / 0.5 GB) + 3 public IPv4) | **yes, every hour it's up** | ≈ USD 0.050/h (ALB 0.0225 + task 0.0123 + 3 × 0.005; ALB capacity units negligible at lab traffic) | ≈ 4–5 h | ≈ USD 0.25 |
| The second ("green") task during each deployment | yes, while both run | task 0.0123/h + its public IPv4 0.005/h ≈ USD 0.017/h | ≈ 15–20 min per deployment (start, test, approval, 5-min bake) × ≈ 10 deployments (Lab 2: 1, Lab 3: 1, Lab 4: 3, Lab 5: 1, debugging lab: 2, plus 1 per extra sitting's bring-up) ≈ 3 h | ≈ USD 0.05 |
| Test listener (port 8080), second target group, listener rules | no | no extra charge: the ALB bills per hour and per capacity unit, not per listener or rule | — | USD 0 |
| CloudWatch alarm `orders-dev-deploy-5xx` | per alarm-month, prorated | USD 0.10 per standard alarm metric per month (CloudWatch pricing page, checked 2026-12-13; the free tier's 10 alarms not assumed) | exists only while dev is up: ≈ 5 h | < USD 0.01 |
| GitHub Actions minutes | only while running | GitHub Free: 2,000 minutes/month for private repos (1.3) | 3 PRs × ≈ 8 min; ≈ 4 Deploy runs × ≈ 15–25 min with dev up (a deploy now waits for approval and bake; worst case ≈ 50 min if nobody approves: 15-min timeout + verify) ≈ 100–120 min, plus 2.4's daily drift check ≈ 1 min/day | USD 0 |

- **Pricing assumptions:** Region `us-east-1`; on-demand; no free tier assumed for AWS; GitHub Free for Actions.
- **Total if you follow the teardown steps:** under USD 1.
- **If you skip teardown: about USD 1.21/day** (2.2's USD 1.20 + the alarm, ≈ USD 0.003/day). A deployment that's left waiting for approval rolls itself back after 15 minutes (`approval_timeout_minutes`, default 15, in the service module), so it can't leave two tasks running.
- **Ongoing after teardown:** as 2.5 (ECR images ≈ USD 0.10/month, the daily drift check's Actions minutes).

## 5. Concepts

> Each concept is short and used straight away in a lab.

### Failure flags: rehearse a bad release on purpose

- **Problem it solves:** the safety nets in this module (and the circuit breaker from 2.3) only matter on a bad day. If the first time they run is a real incident, you find out then whether they work. You need a way to make a release fail **on purpose**, in a controlled way, and watch them catch it.
- **How it works:** three environment variables in the app, all off unless set:
  - `FAIL_HEALTH=1`: `/health` answers 503, so the load balancer treats that copy as unhealthy;
  - `SLOW_MS=800`: `/orders` waits 800 ms before answering;
  - `ERROR_RATE=0.5`: half the `/orders` requests answer 500 (health stays green: only users notice, which is exactly the hard case).

  Terraform passes them to a release through a new `failure_flags` variable on `envs/dev`, empty by default. A drill is then one command: `terraform apply -var 'failure_flags={ERROR_RATE="0.5"}' …`. The next normal deploy (with no flags) clears them.
- **Applied in:** Labs 1, 4 and the debugging lab.

### Blue/green on ECS

- **Problem it solves:** with a rolling update (2.2), users reach the new version as soon as its first task is healthy, and "healthy" only means `/health` answers. If `/orders` is broken, users find out first. And going back means a whole new rollout.
- **How it works:** ECS's own deployment controller can do **blue/green** (2.5's concept), with the load balancer doing the switching:
  - **two target groups**, `orders-dev-tg` and `orders-dev-tg-alt`. The live version ("blue") is registered in one; the new version ("green") starts in the other;
  - **two listeners**. A listener is a port the load balancer answers on (2.2). Port 80 is for users; port **8080 is for tests**. Each listener has one **listener rule**, which sends traffic to both target groups by **weight**: 100 to blue, 0 to green. To move traffic, ECS changes the weights to move traffic: first the test rule (green gets test traffic), later the production rule (users move to green);
  - **bake time** (5 minutes here): after users move, blue keeps running. If anything goes wrong during the bake, ECS flips the production rule back to blue: an instant rollback, no new tasks needed. After the bake, blue stops;
  - an **infrastructure role** (`orders-dev-ecs-infra`). ECS uses this role to change the rules and target groups. As with the task roles (2.3), the deploy role must be allowed to hand it over (`iam:PassRole`), and only to ECS (`ecs.amazonaws.com`);

  Because ECS changes the rules' weights during every deployment, Terraform is told to **ignore** the rules' `action` (`lifecycle { ignore_changes = [action] }`); otherwise every plan would try to set them back.
- **Applied in:** Labs 2 and 3.
- **Source:** https://docs.aws.amazon.com/AmazonECS/latest/developerguide/blue-green-deployment-how-it-works.html · https://docs.aws.amazon.com/AmazonECS/latest/developerguide/alb-resources-for-blue-green.html

### An approval step: the pause hook

- **Problem it solves:** blue/green gives you a moment where the new version is running and reachable on the test port, but users don't see it yet. That's the moment for a person to look and decide. Something has to *hold* the deployment there.
- **How it works:** a **lifecycle hook** of type `PAUSE` at the stage `POST_TEST_TRAFFIC_SHIFT`: ECS pauses right after test traffic reaches green, and waits.

  A person tests on port 8080, then calls ECS's **ContinueServiceDeployment** API with `CONTINUE` (move users to green) or `ROLLBACK` (stop green, users never see it). `scripts/approve.sh dev continue|rollback` finds the waiting hook and calls it for you. Nobody decides within the **timeout** (15 minutes here)? ECS rolls back by itself: an unattended release never goes live.

  **Who approves:** you, with your own credentials. CI can't: `gha-deploy` has no permission to continue its own deployment, so the pipeline can't approve itself. (GitHub can also hold a workflow for a reviewer's approval through *environments*, but on GitHub Free that only works for public repositories.)
- **Applied in:** Labs 3 and 4.
- **Source:** https://docs.aws.amazon.com/AmazonECS/latest/developerguide/pause-lifecycle-hooks.html

### Automatic rollback on errors: a deployment alarm

- **Problem it solves:** a person approving on the test port can miss a problem: 50% errors look fine if your two test requests were lucky. And the circuit breaker (2.3) only catches tasks that never become healthy, not a healthy app that answers 500.
- **How it works:** a **CloudWatch alarm** (like the billing alarm in [0.0](../../phase-0/00-account-safety/module.md)) watches the load balancer's `HTTPCode_Target_5XX_Count` (responses with a 5xx code from the app), per minute. It goes into the **ALARM** state when a minute has 5 or more. The ECS service lists the alarm under `alarms { … rollback = true }`: if it fires while a deployment is in progress (including the bake time), ECS marks the deployment failed and flips users back to blue.

  `treat_missing_data = "notBreaching"`: no traffic in a minute means no data, which counts as fine, not as failing. Why it matters: dev often gets no traffic for minutes. If quiet minutes counted as failing, the alarm would roll back healthy releases.
- **Applied in:** Lab 4 and the debugging lab.
- **Source:** https://docs.aws.amazon.com/AmazonECS/latest/developerguide/deployment-alarm-failure.html

### A runbook

- **Problem it solves:** at 2 a.m., or in your first week on a team, nobody remembers which script approves, how to tell a rollback from a release, or where the test port is.
- **How it works:** a **runbook** is a short, tested page of steps for one job: here, "release, approve, roll back". Commands, not essays. It lives in the repo (`docs/runbook.md`), changes with the code, and someone who has never done it can follow it.
- **Applied in:** Lab 5.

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
> **Reference solution:** `~/aws-devops-course/phases/phase-2/06-blue-green-approval-rollback/solutions/aws-devops-platform/` (`app/`, `tests/`, `infra/`, `scripts/`, `.github/workflows/deploy.yml`, `docs/runbook.md`).

### Lab 1 — Failure flags, and a newer AWS CLI

- **Region:** `us-east-1`.
- **Task:** add the three failure flags to the app with tests, merge them, and upgrade the AWS CLI to a version that can approve deployments. Dev can stay down.

**1. The AWS CLI.** The approval command (`continue-service-deployment`) arrived in AWS CLI 2.34.49 (its changelog: "Amazon ECS now supports Pause lifecycle hooks … the new ContinueServiceDeployment API"). Your install from [0.0](../../phase-0/00-account-safety/module.md) is 2.33.14. Upgrade to the pinned 2.34.49 the same way you installed it:

| OS | Upgrade |
|---|---|
| **Windows** | Download and run `https://awscli.amazonaws.com/AWSCLIV2-2.34.49.msi`. |
| **macOS** | Download and open `https://awscli.amazonaws.com/AWSCLIV2-2.34.49.pkg`. |
| **Linux x86_64** | `curl -fsSLo awscliv2.zip https://awscli.amazonaws.com/awscli-exe-linux-x86_64-2.34.49.zip && unzip -q awscliv2.zip && sudo ./aws/install --update && rm -rf aws awscliv2.zip` |
| **Linux ARM** | Same as above with `awscli-exe-linux-aarch64-2.34.49.zip` |

Source for versioned installers and `--update`: https://docs.aws.amazon.com/cli/latest/userguide/getting-started-version.html. Your profile and sign-in stay as they are.

**2. The flags.** On a branch, replace `app/main.py` with the reference solution's and add `tests/test_failure_flags.py`. Read `_misbehave_if_asked()` and `health()`: each flag is read on every request (like `APP_VERSION` in 1.1), and a value that isn't a number counts as "off".

```bash
git switch main && git pull && git switch -c feature/failure-flags
# copy app/main.py and tests/test_failure_flags.py from the reference solution, then:
python -m pytest -q
FAIL_HEALTH=1 python -m uvicorn app.main:app --port 8000 &   # 1.1's way to run it
sleep 2; curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8000/health; kill %1
git add app tests && git commit -m "Failure flags: FAIL_HEALTH, SLOW_MS, ERROR_RATE (off by default)" && git push -u origin feature/failure-flags
```

Open the pull request, merge it when **CI** is green, and delete the branch (UI as of 2026-12-14). With dev down, its **Deploy** run publishes the image and deploys nothing (2.3).

- **Expected result:** `aws --version` starts with `aws-cli/2.34.49`. `pytest` reports `14 passed` (9 from before, 5 new). The `curl` prints `503`. CI's `test` job runs the same 14 tests.
- **Verification command:**

```bash
aws ecs continue-service-deployment help > /dev/null && echo "CLI can approve"        # expect: CLI can approve
git switch main && git pull && git branch -d feature/failure-flags && git fetch --prune
grep -c 'ERROR_RATE' app/main.py                                                        # expect: a number above 0
```

- **Teardown command:** `kill %1` if the local app is still running. Nothing in AWS.
- **Cost note:** USD 0.

### Lab 2 — Blue/green in the service module

- **Region:** `us-east-1`.
- **Task:** give the deploy role the new permissions, switch `ecs-service` to blue/green with an approval hook and a deployment alarm, and bring dev up.

**1. Permissions first** (`infra/bootstrap`, a person applies it, 2.4). Copy `deploy-permissions.tf` from the reference solution and diff it (`git diff`): two read actions for the alarm (`cloudwatch:DescribeAlarms`, `cloudwatch:ListTagsForResource`), and a new statement `PassDevInfraRoleToEcs`.

```bash
git switch -c feature/blue-green
terraform -chdir=infra/bootstrap plan       # read it: deploy-dev changes in place; gha-plan's plan-dev too (the shared read list)
terraform -chdir=infra/bootstrap apply
```

**2. The module.** Copy these from the reference solution, then read them with the concepts open:
- `infra/modules/ecs-service/main.tf`, in reading order:
  1. the test security group rule (port 8080);
  2. the second target group;
  3. both listeners answering 404 by default, and one weighted **rule** each, with `ignore_changes = [action]`;
  4. the infrastructure role;
  5. the alarm;
  6. in the service: `deployment_configuration` (strategy, bake time, the `PAUSE` hook), `alarms`, and `advanced_configuration` inside `load_balancer`;
- `infra/modules/ecs-service/variables.tf` and `outputs.tf` (four new variables with defaults; `test_url`);
- `infra/envs/dev/main.tf`, `variables.tf`, `outputs.tf` (`failure_flags`, `require_approval`, `test_url`);
- `scripts/approve.sh` (`chmod +x`), `scripts/verify_deploy.sh` (now waits up to 30 minutes), `scripts/teardown.sh` (rolls back a paused deployment before the destroy), `.github/workflows/deploy.yml` (a 50-minute timeout and a **Waiting for approval** step).

**3. Bring dev up** on the newest build:

```bash
terraform -chdir=infra/envs/dev init -backend-config="bucket=tfstate-${ACCOUNT_ID}-us-east-1"
terraform -chdir=infra/envs/dev plan -var "image_tag=$IMAGE_TAG" | tail -3
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"
./scripts/approve.sh dev continue      # if it says "isn't waiting for approval", wait a minute and run it again
./scripts/verify_deploy.sh dev "$IMAGE_TAG"; echo "exit: $?"
```

The service's very first deployment goes through the same stages as every later one, so it pauses for approval too (if `approve.sh` says there's no deployment in progress, the first one didn't pause, and there's nothing to approve).

- **Expected result:**
  - bootstrap: `Plan: 0 to add, 2 to change, 0 to destroy.`;
  - dev: `Plan: 31 to add, 0 to change, 0 to destroy.` (2.2's 23, plus the second target group, the test listener, two listener rules, the infrastructure role and its policy attachment, the alarm, the test security group rule);
  - `approve.sh` prints `approve: CONTINUE sent for orders-dev/orders-api (hook ecs-pause-…)`;
  - after the 5-minute bake, `verify: OK, sha-… is live`.
- **Verification command:**

```bash
aws ecs describe-services --cluster orders-dev --services orders-api \
  --query 'services[0].deploymentConfiguration.[strategy,bakeTimeInMinutes]' --output text          # expect: BLUE_GREEN	5
ALB="$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)"; curl -s "http://$ALB/version"; echo   # expect: {"version":"sha-…"}
./scripts/tf_plan.sh dev >/dev/null 2>&1; echo "plan exit: $?"                                       # expect: plan exit: 0 (no drift after a deployment)
```

If the last line prints `plan exit: 2`, don't worry: run `./scripts/tf_plan.sh dev`, read which attribute ECS changed, write it down, and continue. (It's one way ECS's blue/green and Terraform can disagree; your note tells you whether it happens every time.)

```bash
git add infra scripts .github && git commit -m "Blue/green with an approval pause and a deployment alarm" && git push -u origin feature/blue-green
```

- **Teardown command:** continue to Lab 3, or `./scripts/teardown.sh dev`, then section 9's **Confirm nothing is left**.
- **Cost note:** dev ≈ USD 0.05/hour, plus ≈ USD 0.017/hour while the green task runs.

### Lab 3 — A release with an approval step

- **Region:** `us-east-1`.
- **Task:** merge Lab 2's pull request, follow its release through the test port and the approval, and watch users move.

Merge the pull request (dev is up). On GitHub (UI as of 2026-12-14): **Actions** → the **Deploy** run for the merge: after `apply`, the summary shows **`sha-…` is on the test port, waiting for a person**. In two terminals:

```bash
# terminal 2: watch both ports (Ctrl+C to stop)
ALB="$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)"
while true; do echo "$(date +%T) users: $(curl -s -m 3 "http://$ALB/version")  test: $(curl -s -m 3 "http://$ALB:8080/version")"; sleep 5; done

# terminal 1: when terminal 2 shows the NEW sha on "test", check it yourself, then approve
curl -s "http://$ALB:8080/orders"; echo
./scripts/approve.sh dev continue
```

- **Expected result:**
  - before approval: `users:` shows the old `sha-…`, `test:` the new one. That's blue/green: both versions up, only testers on the new one;
  - after `approve.sh`: within a minute `users:` shows the new `sha-…`;
  - the Deploy run's **Check the new image is really live** finishes about 5 minutes later (the bake) with `verify: OK`, and the run is green;
  - after the bake, the old task stops (`aws ecs describe-services … --query 'services[0].runningCount'` back to `1`).
- **Verification command:**

```bash
git switch main && git pull && git branch -d feature/blue-green && git fetch --prune
./scripts/verify_deploy.sh dev "sha-$(git rev-parse HEAD | cut -c1-12)"; echo "exit: $?"    # expect: verify: OK …, exit: 0
aws ecs describe-services --cluster orders-dev --services orders-api \
  --query 'services[0].events[0:6].message' --output text | tr '\t' '\n'                       # read the deployment's story, newest first
```

- **Teardown command:** continue to Lab 4, or `./scripts/teardown.sh dev`, then section 9's **Confirm nothing is left**.
- **Cost note:** ≈ 20 Actions minutes for this Deploy run (it waits for you and for the bake).

### Lab 4 — Two rollbacks: rejected, and automatic

- **Region:** `us-east-1`.
- **Task:** reject a release at the approval step; then approve a broken one and watch the alarm roll it back during the bake.

**These failures are the point of the lab.** Users keep the good version the whole time. Keep terminal 2 from Lab 3 running.

```bash
LIVE="$(terraform -chdir=infra/envs/dev output -raw image_tag)"; echo "$LIVE"
```

**4a. Rejected.** A release with a visible problem: every `/orders` answer takes 1.5 seconds.

```bash
terraform -chdir=infra/envs/dev apply -var "image_tag=$LIVE" -var 'failure_flags={SLOW_MS="1500"}'
# when terminal 2's "test:" answers slowly (green), check:
time curl -s "http://$ALB:8080/orders" > /dev/null          # ~1.5 s: not acceptable
./scripts/approve.sh dev rollback
```

**4b. Automatic.** A release whose problem a quick test can miss: half of `/orders` fails.

```bash
terraform -chdir=infra/envs/dev apply -var "image_tag=$LIVE" -var 'failure_flags={ERROR_RATE="0.5"}'
# when it's waiting: one quick test, which may well pass
curl -s -o /dev/null -w '%{http_code}\n' "http://$ALB:8080/orders"
./scripts/approve.sh dev continue
# now real "users" arrive: 210 requests over ~3.5 minutes (CloudWatch's load balancer metrics arrive a minute or two late)
for i in $(seq 210); do curl -s -o /dev/null -w '%{http_code} ' "http://$ALB/orders"; sleep 1; done; echo
aws cloudwatch describe-alarms --alarm-names orders-dev-deploy-5xx --query 'MetricAlarms[0].StateValue' --output text
./scripts/verify_deploy.sh dev "$LIVE"; echo "exit: $?"
```

**Then clear the flags** (a normal release of the same image, as the pipeline would do). Wait until the alarm is back to `OK` first, or this release could be rolled back too:

```bash
until [ "$(aws cloudwatch describe-alarms --alarm-names orders-dev-deploy-5xx --query 'MetricAlarms[0].StateValue' --output text)" = OK ]; do sleep 20; done
terraform -chdir=infra/envs/dev apply -var "image_tag=$LIVE"
./scripts/approve.sh dev continue
```

- **Expected result:**
  - **4a:** `users:` never changes; `approve.sh` prints `ROLLBACK sent`; green stops; the service events mention the rollback;
  - **4b:** the request loop prints a mix of `200` and `500` for a minute or two, then only `200`; the alarm reads `ALARM` (later `OK` again); the service events say the deployment failed because of the alarm and rolled back; `verify_deploy.sh` (comparing tags) says `OK` for `$LIVE`, because the **task definition** went back too;
  - afterwards `./scripts/tf_plan.sh dev` (exit 2) shows the `failure_flags` difference: Terraform's state has the flagged revision, ECS runs the old one (2.3's lesson); the clearing apply fixes that.
- **Verification command:**

```bash
for i in $(seq 20); do curl -s -o /dev/null -w '%{http_code} ' "http://$ALB/orders"; done; echo   # expect: twenty 200s
./scripts/tf_plan.sh dev >/dev/null 2>&1; echo "plan exit: $?"                                   # expect: plan exit: 0
```

- **Teardown command:** continue, or `./scripts/teardown.sh dev`, then section 9's **Confirm nothing is left**.
- **Cost note:** three deployments ≈ 1 hour of a second task (≈ USD 0.02).

### Lab 5 — The release runbook

- **Region:** none (a document).
- **Task:** write `docs/runbook.md` for "release, approve, roll back", and test it by following it once.

Start from the reference solution's `docs/runbook.md` and change anything that doesn't match what you actually did. It has five short sections: **Release** (merge → Deploy run → test port), **Approve or reject**, **Automatic rollbacks** (what you'll see), **Roll back a release that already finished** (2.5's `apply -var image_tag=vX.Y.Z`, then approve), **When something's stuck** (no hook found, a run waiting longer than 15 minutes, a stale lock).

Commit it through a pull request (no infrastructure change: **Terraform** doesn't run, **Deploy** does).

- **Expected result:** someone who has never released this app could follow `docs/runbook.md` without asking you. Test it: do the next merge's approval by reading only the runbook.
- **Verification command:**

```bash
grep -c '^## ' docs/runbook.md          # expect: 5 (or more)
grep -c 'approve.sh' docs/runbook.md    # expect: a number above 0
```

- **Teardown command:** none.
- **Cost note:** one more Deploy run (≈ 20 minutes with dev up; ≈ 5 with dev down).

## 7. Debugging lab

- **Region:** `us-east-1`.
- **Scenario:** someone changed the `orders-dev-deploy-5xx` alarm in the console last week. Today's release had a bug that made half the `/orders` requests fail, it went live after approval, and it's still live: nothing rolled it back.
- **How to create the broken state:** with dev up and the "every new terminal" lines done:

```bash
bash ~/aws-devops-course/phases/phase-2/06-blue-green-approval-rollback/labs/debug-blind-alarm/break.sh
```

  It releases the live image with `ERROR_RATE=0.5`, changes the alarm, and approves the release for you. That's realistic: a quick test on port 8080 can pass. Then send traffic, as in Lab 4b, and watch for 10 minutes.
- **Symptom you will see:** the deployment completes; `users:` keeps answering about half `500`s; the alarm sits in `OK` or `INSUFFICIENT_DATA`; no rollback in the service events.
- **Your task:**
  1. First, protect users: what's the fastest safe way to put the good version back? (2.5 and Lab 4.)
  2. Show that the load balancer *did* count the errors. (Which metric, which dimension?)
  3. Show what the alarm watches instead, and how it differs from the code. Which tool shows that without reading JSON by eye?
  4. Fix it so it stays fixed, then prove the safety net works by repeating Lab 4b.
  5. Write one sentence: what was wrong, and which output proved it.
- **Done when:**

```bash
terraform -chdir=infra/envs/dev plan -detailed-exitcode -var "image_tag=$LIVE" >/dev/null; echo "plan exit: $?"   # expect: plan exit: 0
for i in $(seq 20); do curl -s -o /dev/null -w '%{http_code} ' "http://$ALB/orders"; done; echo                    # expect: twenty 200s
```

  and a repeat of Lab 4b rolls back by itself.
- **Teardown:** section 9, even if you haven't solved it: the destroy deletes the edited alarm too.

The diagnosis and model explanation are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. Walk through one blue/green release in this module, from `terraform apply` to the old task stopping. Where is each version reachable at each step?
2. Why do the listeners answer 404 by default, with a **rule** forwarding traffic? And why `ignore_changes = [action]` on the rules?
3. Why does `gha-deploy` need `iam:PassRole` on `orders-dev-ecs-infra`, and why only to `ecs.amazonaws.com`?
4. Why can't the CI pipeline approve its own release, and what happens if nobody approves?
5. In Lab 4b the release was approved. What rolled it back, when exactly, and why didn't the circuit breaker?
6. Why is the alarm's `treat_missing_data` set to `notBreaching`? What would `breaching` do to a quiet dev environment?
7. A blue/green release costs more than a rolling one while it runs. Roughly how much more here, and for how long?
8. Your runbook says "roll back a release that already finished". Why isn't that the same as the bake-time rollback, and what's the command?

## 9. Teardown

**At the end of every sitting:**

```bash
cd ~/aws-devops-platform
export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
eval "$(aws configure export-credentials --profile p0-admin --format env)"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
./scripts/teardown.sh dev; echo "exit: $?"            # expect: … nothing tagged env=dev left …, exit: 0
```

`teardown.sh` now starts by rolling back any deployment that's waiting for approval (`approve.sh dev rollback`, ignored if there's none), and the service has `force_delete = true`, so a paused release can't keep a task running. Don't merge to `main` while `teardown.sh` runs: wait for `exit: 0`.

**Confirm nothing is left:**

```bash
python3 scripts/check_tags.py dev; echo "exit: $?"                                                  # expect: … nothing tagged env=dev left …, exit: 0
./scripts/env_is_up.sh dev                                                                          # expect: up=false
aws cloudwatch describe-alarms --alarm-names orders-dev-deploy-5xx --query 'length(MetricAlarms)' --output text   # expect: 0
aws ecs list-tasks --cluster orders-dev 2>&1 | grep -c ClusterNotFoundException                     # expect: 1 (cluster gone, so no tasks)
aws iam get-role --role-name orders-dev-ecs-infra 2>&1 | grep -c NoSuchEntity                       # expect: 1
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/dev/" | grep -c tflock                           # expect: 0
```

**Kept on purpose:** the app's failure flags (off by default), `approve.sh`, `docs/runbook.md`, the new `deploy-dev` statements (free), the AWS CLI 2.34.49.

**From now on, bringing dev up** includes one approval: after `terraform apply`, run `./scripts/approve.sh dev continue` (Lab 2's note).

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-12-13. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** `us-east-1`.
- **Versions:** AWS CLI 2.34.49 · Terraform 1.17.2 · `hashicorp/aws` 6.75.0 (arguments `deployment_configuration.strategy`, `bake_time_in_minutes`, `lifecycle_hook` with `PAUSE` and `timeout_configuration`, `load_balancer.advanced_configuration`, `alarms` checked in the provider's v6.75.0 documentation) · Python 3.12.16 · `hashicorp/setup-terraform@v4` · `aws-actions/configure-aws-credentials@v6` · `aws-actions/amazon-ecr-login@v2` · `actions/checkout@v7` · runner `ubuntu-24.04`.
- **Notes (author dry run, not a verification):** the app's 14 tests (9 existing, 5 for the failure flags) passed in `python:3.12.16-slim` with the pinned `requirements-dev.txt`. `terraform fmt -check` passed. `terraform validate` could **not** run (the provider timed out on the author's 1.9 GB machine); the new blocks were checked by hand against the provider's v6.75.0 documentation. Run `validate` first on the human run. `deploy.yml` parses as YAML. The pause-hook commands and fields were checked against AWS's documentation and the AWS CLI changelog (2.34.49), **not run**: the CLI installed on the author's machine is 2.33.14, which doesn't have them. **Not run against real AWS or GitHub:** everything else, including the first deployment's pause, whether ECS changes anything Terraform tracks after a blue/green deployment (Lab 2's drift check is there to catch it), the alarm-triggered rollback and its timing, and the debugging lab.
