---
phase: "phase-2"
moduleId: "2.3"
title: "Continuous deployment + rollback basics"
goal: "Make every merge to main publish an image and roll it out to dev through Terraform, with a deploy role that can ship code but not rebuild infrastructure, and an automatic rollback when a release fails."
timeEstimate: "7-9h"
costEstimate: "<$1"
costAssumptions: "us-east-1, on-demand, no free tier; prices from the AWS price list 2026-12-13 (as 2.1): dev env ≈ USD 0.050/h; about 3-4 h up in this module ≈ USD 0.20; ECR images ≈ USD 0.01/month each; GitHub Free Actions minutes (2,000/month private), about 10 deploy runs × ≈ 6–8 min (more when a verify waits on a rollback); if you skip teardown ≈ $1.20/day"
lastVerified: null
prerequisites: ["2.2"]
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

# Phase 2 · Module 2.3 — Continuous deployment + rollback basics

## 1. Goal

Make every merge to main publish an image and roll it out to dev through Terraform, with a deploy role that can ship code but not rebuild infrastructure, and an automatic rollback when a release fails.

## 2. Prerequisites

- **Modules:** [2.2 Terraform for real](../02-terraform-for-real/module.md): `infra/envs/dev` with remote state in the bucket, `scripts/teardown.sh` and `check_tags.py`. Also used directly:
  - [1.5 CI publishes images to ECR via OIDC](../../phase-1/05-ci-publish-ecr/module.md): the `gha-deploy` role, its trust policy, the `publish` job and the `AWS_DEPLOY_ROLE_ARN` secret.
  - [1.6 Phase 1 gate](../../phase-1/06-phase-1-gate/module.md): images report their own `sha-…` at `/version`.
  - [1.3 Continuous integration](../../phase-1/03-ci-github-actions/module.md): workflows, jobs, `needs`, `if:`, `concurrency`.
  - [0.5 AWS core mental model + CLI](../../phase-0/05-aws-core-cli/module.md): IAM permissions policies, `simulate-principal-policy`.
- **Tools installed:** Terraform 1.17.2, AWS CLI 2.33.14 with your `aws login` session.
- **Access:** your AWS account (admin user) and GitHub.
- Update the course clone for the lab files: `git -C ~/aws-devops-course pull`.

> **End every sitting with the teardown** (section 9): `./scripts/teardown.sh dev`. With dev torn down, merges still publish images but deploy nothing (that's by design), so nothing bills by the hour.

## 3. Time estimate

**7–9 hours**, over two sittings. Dev is up for about 3–4 hours.

| Lab | Time |
|---|---|
| 1 — The circuit breaker and a deploy check | 1–1.5 h |
| 2 — What CI may do: the deploy permissions | 1.5–2 h |
| 3 — `deploy.yml`: merge, publish, roll out | 1.5–2 h |
| 4 — A bad release, rolled back by itself | 1 h |
| Debugging lab | 1 h |
| Teardown, and a merge while dev is down | 0.5 h |
| Reading the concepts | 0.5 h |

## 4. Cost estimate

**Under USD 1** (about USD 0.20) if you end every sitting with the teardown. Unit prices are 2.1's (AWS price list, `us-east-1`, checked 2026-12-13).

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| Dev environment (ALB + 1 task + 3 public IPv4) | **yes, every hour it's up** | ≈ USD 0.050/h (ALB 0.0225 + task 0.0123 + 3 × 0.005; ALB capacity units negligible at lab traffic) | ≈ 3–4 h, plus short second tasks during rollouts | ≈ USD 0.20 |
| ECR images (one per merge to main) | per GB-month | USD 0.10/GB-month (AWS price list, 2026-12-13) | about 5 more images × ≈ 0.1 GB; the 10-image lifecycle policy caps it | ≈ USD 0.05/month |
| S3 state reads/writes from CI | per request | S3 Standard request prices (2.2) | a few hundred requests | ≈ USD 0 |
| GitHub Actions minutes | only while running | GitHub Free: 2,000 minutes/month for private repos (1.3); each job rounded up to whole minutes | ≈ 10 runs. Per run: `publish` ≈ 2 min (build + push); `deploy` ≈ 4–6 min (provider download ≈ 1, apply ≈ 1–2, verify ≈ 2–3), up to ≈ 20 more when verify waits on a rollback (Lab 4, debugging lab) ≈ 80–120 min | USD 0 |
| IAM policy changes | no | no charge | — | USD 0 |

- **Pricing assumptions:** Region `us-east-1`; on-demand; no free tier assumed for AWS; GitHub Free for Actions.
- **Total if you follow the teardown steps:** under USD 1 (the table adds to about USD 0.25 including a month of the new images).
- **Ongoing after teardown:** the ECR images (at most about 10 under the lifecycle policy ≈ USD 0.10/month) and a few KB of state versions; Actions minutes on future merges come from the free allowance.
- **If you skip teardown: about USD 1.20/day** (2.2's figure: ALB 0.54 + task 0.30 + 3 addresses 0.36). Merges don't change that: they replace the task, they don't add any.

## 5. Concepts

> Each concept is short and used straight away in a lab.

### Continuous deployment, with a guard

- **Problem it solves:** in 2.2 you deployed a new image by running `terraform apply` yourself. Every merged change waits for someone to remember to do it, from their laptop, with their admin credentials.
- **How it works:** **continuous deployment (CD)** means every change that reaches `main` is released automatically, by the pipeline, the same way every time. Here, a new workflow, `deploy.yml`, runs on every push to `main`. It has two jobs. `publish` builds and pushes `sha-<commit>` (moved from 1.5's `ci.yml`). `deploy` then runs the same `terraform apply -var image_tag=sha-<commit>` you ran in 2.2, as the `gha-deploy` role through OIDC.

  **The guard:** you tear dev down at the end of every sitting (it bills by the hour). A pipeline that ran `apply` regardless would quietly rebuild the whole environment on the next merge. So `deploy` first asks "is the dev service up, and does it want at least one task?" and, if not, deploys nothing and says so in the run summary (the image is still published). Bringing an environment *up*, or back from 0 tasks, stays a deliberate, human step. If the question itself fails (a missing permission, throttling), the step fails rather than guessing "down".
- **Applied in:** Lab 3 and section 9.

### A deploy role that ships code, not infrastructure

- **Problem it solves:** a pipeline that can change anything in your account is the most valuable credential you own. If a bad workflow change, or a compromised action, runs as that role, everything is at risk.
- **How it works:** look at what a deploy actually changes (Lab 4 of 2.2): **one new task definition revision**, and **the service pointed at it**. Everything else Terraform only *reads* (to check it still matches). So `gha-deploy` gets exactly that:
  - read: `Describe*`/`List*`/`Get*` on the services the environment uses, so `plan` can refresh;
  - write: `ecs:RegisterTaskDefinition` / `DeregisterTaskDefinition` (and tagging them), `ecs:UpdateService` on **one** service ARN;
  - `iam:PassRole` for the two `orders-dev` task roles, **only to ECS** (next concept);
  - its state file and lock in the bucket.

  The consequence is deliberate: if someone merges a change to the load balancer or the network, the deploy job fails with `AccessDenied`. **Infrastructure changes are applied by a person** (who reads the plan first); CI ships code. That's least privilege (1.3, 1.5) for a pipeline.
- **Applied in:** Lab 2 and the debugging lab.
- **Source:** https://docs.aws.amazon.com/AmazonECS/latest/developerguide/security_iam_id-based-policy-examples.html

### `iam:PassRole`: handing a role to a service

- **Problem it solves:** a task definition names two roles (execution and task, 2.1). If anyone who could register a task definition could name *any* role, they could start a task with an admin role and borrow its permissions. Gaining more access than you were given is called **privilege escalation**.
- **How it works:** to give a role to a service (here, to ECS by naming it in a task definition), the caller needs **`iam:PassRole`** on that role's ARN. The deploy policy allows it for exactly `orders-dev-task-exec` and `orders-dev-task`, and only when the receiving service is ECS (`iam:PassedToService = ecs-tasks.amazonaws.com`). Without it, `RegisterTaskDefinition` fails with "… is not authorized to perform: iam:PassRole …".
- **Applied in:** Lab 2 and the debugging lab.
- **Source:** https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles_use_passrole.html

### The circuit breaker: automatic rollback

- **Problem it solves:** a release can be broken in ways tests don't catch: an image that fails to start in AWS, a wrong setting, a tag that doesn't exist. In 2.2, ECS would keep trying to start the new task forever, while the old one kept serving.
- **How it works:** the ECS **deployment circuit breaker** watches each **rollout** (the switch from the old tasks to the new ones). If the new tasks keep failing to start or never pass health checks, it marks the deployment **FAILED** and, with `rollback = true`, rolls the service back to the last deployment that completed successfully. The old tasks keep serving throughout, so users see no outage.

  Two consequences to know:
  - `terraform apply` returns as soon as it has *asked* for the new revision; it doesn't wait to see whether it worked. So the pipeline runs **`scripts/verify_deploy.sh dev <tag>`** after the apply: it waits for the service to reach a **steady state** (ECS's term: the running task count matches the desired count, and only one deployment is left) and then compares the image **actually running** with the one just deployed. A rolled-back release turns the job **red**, not green.
  - after a rollback, Terraform's state says the service uses the new revision, while ECS runs the old one. The next `apply` with a good tag puts them back in line.
- **Applied in:** Labs 1 and 4.
- **Source:** https://docs.aws.amazon.com/AmazonECS/latest/developerguide/deployment-circuit-breaker.html

## 6. Labs

> **Region:** `us-east-1` for every lab.
>
> **Where:** `~/aws-devops-platform`, on a branch: `git switch main && git pull && git switch -c feature/cd` (Lab 1).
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
> **Reference solution:** `~/aws-devops-course/phases/phase-2/03-continuous-deployment/solutions/aws-devops-platform/` (`infra/`, `scripts/verify_deploy.sh`, `.github/workflows/`).

### Lab 1 — The circuit breaker and a deploy check

- **Region:** `us-east-1`.
- **Task:** turn on the circuit breaker in the service module, add `scripts/verify_deploy.sh`, bring dev up, and check the running release.

```bash
cd ~/aws-devops-platform && git switch main && git pull
git switch -c feature/cd
```

**1. The circuit breaker.** In `infra/modules/ecs-service/main.tf`, inside `resource "aws_ecs_service" "app"`, just after the `deployment_controller` block, add:

```hcl
  # If a new deployment's tasks never become healthy, stop it and go back to the last deployment that worked.
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }
```

**2. The deploy check.** Copy `scripts/verify_deploy.sh` from the reference solution into `scripts/`, `chmod +x` it, and read it. It waits for the service to be **stable** (2.1's `services-stable` waiter), reads the task definition the service is **running**, and compares that task definition's image tag with the one you expected: exit **0** if they match, **1** if not (rolled back), **2** if it couldn't check.

**3. Bring dev up and check it:**

```bash
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"      # 2.2's environment, now with the circuit breaker
./scripts/verify_deploy.sh dev "$IMAGE_TAG"; echo "exit: $?"
./scripts/verify_deploy.sh dev sha-000000000000; echo "exit: $?"         # a tag that isn't running
```

(If dev is already up from 2.2, the plan shows just `~ update in-place` on the service, adding the circuit breaker.)

- **Expected result:** the first check prints the running revision and image, the service's last few events, `verify: OK, sha-… is live`, and `exit: 0`. The second prints `verify: FAILED, expected sha-000000000000 but the service runs sha-…` and `exit: 1`.
- **Verification command:**

```bash
aws ecs describe-services --cluster orders-dev --services orders-api \
  --query 'services[0].deploymentConfiguration.deploymentCircuitBreaker' --output json        # expect: {"enable": true, "rollback": true}
```

- **Teardown command:** if you stop the sitting here, `./scripts/teardown.sh dev` (section 9).
- **Cost note:** dev bills ≈ USD 0.05/hour while up.

### Lab 2 — What CI may do: the deploy permissions

- **Region:** `us-east-1`.
- **Task:** give `gha-deploy` exactly the permissions a deploy needs, in `infra/bootstrap`, and prove with the policy simulator what it can and can't do.

Create `infra/bootstrap/deploy-permissions.tf` from the reference solution and read it statement by statement against the concepts:

| Statement (`sid`) | Allows | Why |
|---|---|---|
| `StateBucketList`, `DevStateAndLock` | list the state bucket; read/write `envs/dev/terraform.tfstate`; create/delete its `.tflock` | `init`, `plan`, `apply` and locking (2.2) |
| `ReadForPlan` | `Describe*`/`List*`/`Get*` on EC2, ELB, ECS, Logs, IAM roles, ECR | Terraform refreshes every resource in the environment before planning |
| `TaskDefinitions` | register/deregister task definitions, and tag them | a deploy is a new revision (2.2 Lab 4) |
| `UpdateDevService` | `ecs:UpdateService` on `service/orders-dev/orders-api` only | point the service at the new revision |
| `PassDevTaskRolesToEcs` | `iam:PassRole` on the two `orders-dev` roles, only to `ecs-tasks.amazonaws.com` | a task definition hands its roles to ECS |

Three statements use `"*"` as the resource, with a comment saying why: some actions can't be limited to one resource ARN, so they must use `"*"` (the Service Authorization Reference lists which can and which can't: https://docs.aws.amazon.com/service-authorization/latest/reference/list_amazonelasticcontainerservice.html).

```bash
terraform -chdir=infra/bootstrap plan        # read: 1 to add (the inline policy deploy-dev), nothing else
terraform -chdir=infra/bootstrap apply
```

**Prove the boundaries** (0.5 and 1.5's simulator):

```bash
ROLE_ARN="$(terraform -chdir=infra/bootstrap output -raw deploy_role_arn)"
SVC="arn:aws:ecs:us-east-1:${ACCOUNT_ID}:service/orders-dev/orders-api"
aws iam simulate-principal-policy --policy-source-arn "$ROLE_ARN" \
  --action-names ecs:UpdateService --resource-arns "$SVC" \
  --query 'EvaluationResults[].[EvalActionName,EvalDecision]' --output text
aws iam simulate-principal-policy --policy-source-arn "$ROLE_ARN" \
  --action-names ecs:DeleteService --resource-arns "$SVC" \
  --query 'EvaluationResults[].[EvalActionName,EvalDecision]' --output text
aws iam simulate-principal-policy --policy-source-arn "$ROLE_ARN" \
  --action-names elasticloadbalancing:DeleteLoadBalancer ec2:CreateVpc iam:CreateRole \
  --query 'EvaluationResults[].[EvalActionName,EvalDecision]' --output text
aws iam simulate-principal-policy --policy-source-arn "$ROLE_ARN" \
  --action-names iam:PassRole --resource-arns "arn:aws:iam::${ACCOUNT_ID}:role/orders-dev-task-exec" \
  --context-entries "ContextKeyName=iam:PassedToService,ContextKeyValues=ecs-tasks.amazonaws.com,ContextKeyType=string" \
  --query 'EvaluationResults[].[EvalActionName,EvalDecision]' --output text
aws iam simulate-principal-policy --policy-source-arn "$ROLE_ARN" \
  --action-names iam:PassRole --resource-arns "arn:aws:iam::${ACCOUNT_ID}:role/gha-deploy" \
  --context-entries "ContextKeyName=iam:PassedToService,ContextKeyValues=ecs-tasks.amazonaws.com,ContextKeyType=string" \
  --query 'EvaluationResults[].[EvalActionName,EvalDecision]' --output text
```

`--context-entries` tells the simulator the value of a condition key (`iam:PassedToService`), since nothing is really being passed.

- **Expected result:** `plan` shows `+ aws_iam_role_policy.gha_deploy_dev` and `Plan: 1 to add, 0 to change, 0 to destroy.`. The simulator prints, in order: `ecs:UpdateService allowed`; `ecs:DeleteService implicitDeny`; `elasticloadbalancing:DeleteLoadBalancer`, `ec2:CreateVpc`, `iam:CreateRole` all `implicitDeny`; `iam:PassRole allowed` for `orders-dev-task-exec`; `iam:PassRole implicitDeny` for `gha-deploy` itself (it can't hand its own role to a task).
- **Verification command:**

```bash
aws iam list-role-policies --role-name gha-deploy --query 'PolicyNames' --output text        # expect: deploy-dev  ecr-push
terraform -chdir=infra/bootstrap plan -detailed-exitcode >/dev/null; echo "plan exit: $?"    # expect: plan exit: 0
```

- **Teardown command:** none: the policy is part of the long-lived `bootstrap` (free). Section 9 of 1.5 removes it with the role at the end of the course.
- **Cost note:** USD 0 (IAM has no charge).

### Lab 3 — `deploy.yml`: merge, publish, roll out

- **Region:** `us-east-1` (GitHub runs it).
- **Task:** move `publish` into a new `deploy.yml` with a `deploy` job, merge, and watch your merge reach dev.

**1. The workflows.**
- In `.github/workflows/ci.yml`, **delete the whole `publish:` job** (from 1.5/1.6). `ci.yml` goes back to checking pull requests: `test` and `image`.
- Create `.github/workflows/deploy.yml` from the reference solution. Read it with the concepts open:
  - `on: push: branches: [main]`: only merged changes deploy.
  - `concurrency: { group: deploy-dev, cancel-in-progress: false }`: one deploy at a time, and a newer merge **waits** instead of cancelling the running one. Cancelling a `terraform apply` halfway leaves exactly the stale lock you cleared in 2.2's debugging lab. GitHub keeps at most **one** run waiting per group: if a third merge arrives while one deploys and one waits, the waiting run is cancelled before it starts and the newest one waits instead. That's fine: the newest commit contains everything before it (the cancelled run's image is simply never built).
  - `publish` builds and pushes `sha-<12>` (your 1.5/1.6 job, with `APP_VERSION`), and passes the tag to `deploy` through **job outputs** (`outputs:` / `needs.publish.outputs.tag`), because jobs run on separate machines and share nothing else.
  - `deploy`: **Is dev up?** asks ECS whether `orders-api` is `ACTIVE` and records `up=true`/`false`; every later step has `if: steps.dev.outputs.up == 'true'`. Then `setup-terraform` (Terraform 1.17.2, pinned), `init` with the state bucket, `apply -var image_tag=$TAG`, and `verify_deploy.sh`.
  - The verify step sets **`shell: bash`**, which turns on **`pipefail`**. `pipefail` makes a pipeline (`a | b`) fail if *any* command in it fails; without it, only the last command counts. So without it, `verify_deploy.sh … | tee` would take `tee`'s exit code (0), and a rolled-back release would show **green**. Try it: `bash -e -c 'false | tee /dev/null'; echo $?` prints `0`; `bash -eo pipefail -c 'false | tee /dev/null'; echo $?` prints `1`.

**2. Commit, open a PR, merge.** With dev **up** (Lab 1):

```bash
git add infra scripts .github/workflows
git status --short      # ci.yml (publish removed), deploy.yml, the module change, deploy-permissions.tf, verify_deploy.sh
git commit -m "Continuous deployment to dev with a guarded, least-privilege deploy job and a circuit breaker"
git push -u origin feature/cd
```

On the PR, **CI / test** and **CI / image** run (no `publish` any more). Merge (merge commit), delete the branch. In the **Actions** tab, open the **Deploy** run for the merge: `publish`, then `deploy`.

```bash
git switch main && git pull && git branch -d feature/cd && git fetch --prune
NEW="sha-$(git rev-parse HEAD | cut -c1-12)"; echo "$NEW"
ALB="$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)"
curl -s "http://$ALB/version"; echo
```

- **Expected result:** `deploy` shows **Is dev up?** green with `up=true`, `terraform apply` replacing the task definition and updating the service (`1 to add, 1 to change, 1 to destroy`, as in 2.2 Lab 4), and **Check the new image is really live** ending `verify: OK, sha-… is live`. The run summary lists the pushed image and the verify output. `/version` returns `{"version":"<$NEW>"}`: your merge commit, live, without you running anything.
  **If a Deploy run fails or is cancelled during `terraform apply`** (a timeout, a manual cancel), it can leave the state lock behind, and your next `plan` stops with "Error acquiring the state lock". Check after any red run: `aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/dev/" | grep tflock`. If a lock is there and no Deploy run is in progress (Actions tab), clear it with `terraform force-unlock <ID>` (2.2's debugging lab).
- **Verification command:**

```bash
./scripts/verify_deploy.sh dev "$NEW"; echo "exit: $?"                                        # expect: verify: OK …, exit: 0
terraform -chdir=infra/envs/dev output -raw image_tag; echo                                    # expect: the same sha-… (CI's apply updated the shared state)
```

- **Teardown command:** continue to Lab 4. If you stop here, `./scripts/teardown.sh dev`.
- **Cost note:** dev ≈ USD 0.05/hour; the run ≈ 6 Actions minutes.

### Lab 4 — A bad release, rolled back by itself

- **Region:** `us-east-1`.
- **Task:** release a tag that doesn't exist, watch the circuit breaker roll it back while the site stays up, and see what Terraform and the deploy check make of it.

A tag that doesn't exist is the simplest failed release: every new task fails to pull its image. **This failure is the point of the lab.** The site stays up throughout; while ECS retries, nothing is wrong, so watch terminal 2. Do it locally (your admin credentials), exactly as the pipeline would:

```bash
GOOD="$(terraform -chdir=infra/envs/dev output -raw image_tag)"; echo "good: $GOOD"
ALB="$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)"

# terminal 2: watch the site the whole time (Ctrl+C to stop)
while true; do echo "$(date +%T) $(curl -s -m 3 "http://$ALB/version")"; sleep 5; done

# terminal 1
terraform -chdir=infra/envs/dev apply -var "image_tag=sha-000000000000"      # returns in about a minute: it only *requests* the change
./scripts/verify_deploy.sh dev sha-000000000000; echo "exit: $?"              # 5–15 minutes: ECS retries, then the circuit breaker trips
aws ecs describe-services --cluster orders-dev --services orders-api \
  --query 'services[0].events[0:8].message' --output text | tr '\t' '\n'
```

Then look at what Terraform thinks, and put it right:

```bash
terraform -chdir=infra/envs/dev plan -var "image_tag=$GOOD"       # read it before applying
terraform -chdir=infra/envs/dev apply -var "image_tag=$GOOD"
./scripts/verify_deploy.sh dev "$GOOD"; echo "exit: $?"
```

- **Expected result:**
  - terminal 2 shows `{"version":"<good tag>"}` **the whole time**: the old task never stopped serving;
  - the service's events show new tasks stopping with a `CannotPullContainerError` (the image isn't found), then the deployment marked failed and a rollback;
  - `verify_deploy.sh` ends `verify: FAILED, expected sha-000000000000 but the service runs <good tag> (rolled back?)` and `exit: 1`. That's exactly the line that turns a CI deploy red;
  - the service events (newest first) tell the story: tasks failing to start, the deployment failing with the circuit breaker, and a rollback to the earlier task definition. (By the time `verify_deploy.sh` returns, only the restored deployment is left in the service's deployments list; the events keep the history);
  - the plan with the good tag replaces the task definition again and updates the service: Terraform's state still had the bad revision. After `apply`, `verify_deploy.sh` says `OK`.
- **Verification command:**

```bash
curl -s "http://$ALB/version"; echo                                                             # expect: {"version":"<good tag>"}
terraform -chdir=infra/envs/dev plan -detailed-exitcode -var "image_tag=$GOOD" >/dev/null; echo "plan exit: $?"   # expect: plan exit: 0
```

- **Teardown command:** continue to the debugging lab, or `./scripts/teardown.sh dev` if you stop here.
- **Cost note:** each failing task bills at least 1 minute (Fargate's minimum). The circuit breaker trips after 3 failures at a desired count of 1 (https://docs.aws.amazon.com/AmazonECS/latest/developerguide/deployment-circuit-breaker.html), so a few task-minutes: well under USD 0.01. Dev ≈ USD 0.05/hour as before.

## 7. Debugging lab

- **Region:** `us-east-1`.
- **Scenario:** a teammate reviewing the `gha-deploy` role in the console removed a statement that looked unneeded, reasoning that CI doesn't manage IAM. The next deploy fails, and the app keeps running the old version: least privilege doing its job, in the wrong direction.
- **How to create the broken state:** with dev up and the "every new terminal" lines done:

```bash
bash ~/aws-devops-course/phases/phase-2/03-continuous-deployment/labs/debug-passrole/break.sh
```

  Then trigger a deploy: merge any small change to `main` (for example a line in `README.md`, through a pull request), or open the last **Deploy** run in the **Actions** tab and **Re-run all jobs**.
- **Symptom you will see:** `publish` green; `deploy` red at **Roll out the new image (terraform apply)**, with an error from creating the task definition that contains `AccessDeniedException` and `is not authorized to perform: iam:PassRole`.
- **Your task:**
  1. Which API call failed, which permission was missing, and on which resource? (It's all in the error line.)
  2. Why does *registering a task definition* need `iam:PassRole`? (Concepts.)
  3. Find the difference between what's deployed and what's in code. Which tool from 1.4/1.5 shows it without reading JSON by eye?
  4. Fix it so that it stays fixed, and write one sentence: what was wrong, and which output proved it.
- **Done when:** a re-run of the failed **Deploy** run is green, ending `verify: OK, sha-… is live`, and:

```bash
terraform -chdir=infra/bootstrap plan -detailed-exitcode >/dev/null; echo "plan exit: $?"                     # expect: plan exit: 0
aws iam get-role-policy --role-name gha-deploy --policy-name deploy-dev --query 'PolicyDocument.Statement[].Sid' --output text | tr '\t' '\n' | grep -c PassDevTaskRolesToEcs   # expect: 1
```

- **Teardown:** section 9.

The diagnosis and model explanation are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. What exactly happens, job by job, between merging a pull request and the new version answering on `/version`?
2. Why does the `deploy` job check whether dev is up first, and what would go wrong without that check?
3. Why `cancel-in-progress: false` in `deploy.yml`, when 1.3's `ci.yml` uses `true`?
4. A teammate merges a change that adds a security group rule. What happens in the `deploy` job, and why is that the behaviour you want?
5. Why does `RegisterTaskDefinition` need `iam:PassRole`, and why is the permission limited to two role ARNs *and* to `ecs-tasks.amazonaws.com`?
6. `terraform apply` succeeded but the release was rolled back. Why didn't `apply` notice, and what in the pipeline does?
7. Why does the verify step use `shell: bash`? Show what would happen without it.
8. After a circuit-breaker rollback, what does Terraform's state say about the service, and how do you bring state and reality back together?

## 9. Teardown

**At the end of every sitting:**

```bash
cd ~/aws-devops-platform
export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
eval "$(aws configure export-credentials --profile p0-admin --format env)"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
./scripts/teardown.sh dev; echo "exit: $?"            # expect: … nothing tagged env=dev left …, exit: 0
```

Don't merge to `main` while `teardown.sh` is running: a deploy that starts mid-teardown can find the service still up and try to apply against a half-deleted environment. Wait for `exit: 0`.

**Then see the guard work:** merge one more small change (a `README.md` line, through a pull request). Its **Deploy** run must show `publish` green and, in `deploy`, **Is dev up?** with the summary line `dev is down: sha-… was published, nothing was deployed.` and every later step **skipped**.

**Confirm nothing is left** (again after that merge, to prove the guard really created nothing):

```bash
python3 scripts/check_tags.py dev; echo "exit: $?"                                                  # expect: … nothing tagged env=dev left …, exit: 0
aws elbv2 describe-load-balancers --names orders-dev-alb 2>&1 | grep -c LoadBalancerNotFound          # expect: 1
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/dev/" | grep -c tflock                           # expect: 0 (no lock left by CI)
```

**Kept on purpose:** `deploy.yml` (merges keep publishing images; with dev down they deploy nothing), the `deploy-dev` policy on `gha-deploy` (free), the circuit breaker in the module, `verify_deploy.sh`, and the ECR images (≈ USD 0.01/month each, at most about 10).

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-12-13. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** `us-east-1`.
- **Versions:** Terraform 1.17.2 · `hashicorp/aws` 6.75.0 · `hashicorp/setup-terraform@v4` (v4.0.1, Node 24; inputs `terraform_version`, `terraform_wrapper` checked in its `action.yml`) · `aws-actions/configure-aws-credentials@v6` · `aws-actions/amazon-ecr-login@v2` · `actions/checkout@v7` · runner `ubuntu-24.04`.
- **Notes (author dry run, not a verification):** `terraform fmt -check` and `validate` passed for `bootstrap` (with `deploy-permissions.tf`) and `envs/dev` (with the circuit breaker). Both workflows parse as YAML. The `pipefail` claim was shown locally (`bash -e -c 'false | tee /dev/null'` exits 0; with `-eo pipefail`, 1). Against a local mock of AWS (moto 5.2.7): `bootstrap` applied the `deploy-dev` policy with all six statements; the debugging lab's `break.sh` removed exactly the PassRole statement; `terraform plan` showed it as drift and `apply` restored it. **Not run against real AWS or GitHub:** the Deploy workflow, the guard, OIDC with the new permissions (in particular whether the read list covers every call the provider makes on refresh), the circuit breaker's rollback and its timing, the policy simulator results, and a run by a human.
