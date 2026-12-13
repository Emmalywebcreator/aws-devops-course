---
phase: "phase-2"
moduleId: "2.5"
title: "Safe releases I: versioned, immutable artifacts"
goal: "Make every image tag a promise that can't be broken, release versions by tagging an image that's already been tested instead of rebuilding it, and roll back to an exact earlier release."
timeEstimate: "6-7.5h"
costEstimate: "<$1"
costAssumptions: "us-east-1, on-demand, no free tier; prices from the AWS price list 2026-12-13 (as 2.1): dev env ≈ USD 0.050/h, up about 2.5-3 h in this module ≈ USD 0.15; ECR USD 0.10/GB-month, ≈ 0.1 GB per image, release tags add no storage; GitHub Free Actions minutes (2,000/month private), ≈ 65-80 min; ongoing ≈ USD 0.10-0.40/month ECR; if you skip teardown ≈ $1.20/day"
lastVerified: null
prerequisites: ["2.4"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "terraform": "1.17.2"
  "hashicorp/aws": "6.75.0"
  "aws-actions/configure-aws-credentials": "v6"
  "aws-actions/amazon-ecr-login": "v2"
  "hashicorp/setup-terraform": "v4"
  "actions/checkout": "v7"
  "runner": "ubuntu-24.04"
---

# Phase 2 · Module 2.5 — Safe releases I: versioned, immutable artifacts

## 1. Goal

Make every image tag a promise that can't be broken, release versions by tagging an image that's already been tested instead of rebuilding it, and roll back to an exact earlier release.

## 2. Prerequisites

- **Modules:** [2.4 Terraform in CI + drift detection](../04-terraform-in-ci/module.md): `terraform.yml`, `gha-plan`, `tf_plan.sh`, and "a person applies infrastructure changes". Also used directly:
  - [2.3 Continuous deployment + rollback basics](../03-continuous-deployment/module.md): `deploy.yml` (`publish` → `deploy`), `verify_deploy.sh`, the circuit breaker, rolling updates.
  - [1.6 Phase 1 gate](../../phase-1/06-phase-1-gate/module.md): images report their own `sha-…` at `/version`.
  - [1.4 Terraform intro](../../phase-1/04-terraform-intro/module.md): the ECR repository and its lifecycle policy in `infra/bootstrap`.
  - [1.2 Containers](../../phase-1/02-containers/module.md): images, layers, tags.
- **Tools installed:** Terraform 1.17.2, AWS CLI 2.33.14 with your `aws login` session.
- **Access:** your AWS account (admin user) and GitHub.
- Update the course clone for the lab files: `git -C ~/aws-devops-course pull`.

> **End every sitting with the teardown** (section 9): `./scripts/teardown.sh dev`. Labs 1–3 don't need dev up.

## 3. Time estimate

**6–7.5 hours**, over two sittings. Dev is up for about 2.5–3 hours (Lab 4 and the debugging lab).

| Lab | Time |
|---|---|
| 1 — Immutable tags, and a lifecycle that keeps releases | 1 h |
| 2 — A publish job that's safe to re-run | 1–1.5 h |
| 3 — Cut a release without rebuilding | 1 h |
| 4 — Roll back to an exact release | 1–1.5 h |
| Debugging lab | 1–1.5 h |
| Teardown | 0.5 h |
| Reading the concepts | 0.5 h |

## 4. Cost estimate

**Under USD 1** (about USD 0.15) if you end every sitting with the teardown. Unit prices are 2.1's (AWS price list, `us-east-1`, checked 2026-12-13).

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| Dev environment (ALB + 1 task (Fargate 0.25 vCPU / 0.5 GB) + 3 public IPv4) | **yes, every hour it's up** | ≈ USD 0.050/h (ALB 0.0225 + task 0.0123 + 3 × 0.005; ALB capacity units negligible at lab traffic) | ≈ 2.5–3 h | ≈ USD 0.15 |
| ECR images | per GB-month | USD 0.10/GB-month (AWS price list, 2026-12-13) | ≈ 3 more `sha-…` images of ≈ 0.1 GB (1.6's image size). A release tag (`v1.0.0`) is a second name for an image that's already stored: **no extra storage** | ≈ USD 0.03/month |
| GitHub Actions minutes | only while running | GitHub Free: 2,000 minutes/month for private repos (1.3); each job rounded up to whole minutes | 4 PRs × ≈ 8 min (CI + Terraform checks); 6 Deploy runs (Lab 1 merge, Lab 2's re-run, merge and re-run, Lab 3 merge, Lab 4 merge) × ≈ 4–6 min, the Lab 4 one ≈ 10–20 min with dev up; 3 Release runs × ≈ 1 min ≈ 65–80 min | USD 0 |
| ECR tag changes, IAM | no | no charge | — | USD 0 |
| Untagged image left by the debugging lab | per GB-month | as ECR above | ≈ 0.1 GB for at most 7 days (lifecycle rule 3) | < USD 0.01 |
| Rolling updates (Lab 4's three applies, the debugging lab's two redeployments) | yes, while they run | task 0.0123/h + 1 address 0.005/h extra | a second task for a few minutes each | < USD 0.01 |

- **Pricing assumptions:** Region `us-east-1`; on-demand; no free tier assumed for AWS; GitHub Free for Actions.
- **Total if you follow the teardown steps:** under USD 1.
- **Ongoing after teardown:** the ECR images, at ≈ 0.1 GB each, capped by the lifecycle policy at the 10 newest `sha-…` images plus up to 30 releases (≈ 4 GB ≈ USD 0.40/month at most, plus untagged images for up to 7 days; with about 10 images in this course, ≈ USD 0.10/month). Images whose tags start with neither `v` nor `sha-` match no rule and stay: there are none if you followed 1.5 onwards; 2.4's daily drift check (≈ 1 Actions minute a day).
- **If you skip teardown: about USD 1.20/day** (2.2's figure: ALB 0.54 + task 0.30 + 3 addresses 0.36).

## 5. Concepts

> Each concept is short and used straight away in a lab.

### A tag is a name; a digest is the image

- **Problem it solves:** since 1.5, every image is tagged `sha-<commit>`, and dev runs "`sha-3f2a9c1b7d4e`". But a tag is only a **name** pointing at an image, like a sticky note. In a repository with **mutable** tags (yours, so far), anyone with push access can move the note to different bytes. Then "`sha-3f2a…` passed its checks" and "`sha-3f2a…` is running" can be about two different images, and nobody can tell from the tag.
- **How it works:** every image also has a **digest**: `sha256:` plus 64 letters and digits, calculated from the image's contents. Change one byte and the digest changes. So a digest can't be moved or faked. When a deployment starts, ECS looks up the tag once, and every task in that deployment gets the same digest. You can see it with `aws ecs describe-tasks … containers[].imageDigest`.
  - A repository with **immutable tags** refuses to move a tag once it's pushed: `put-image` or `docker push` to an existing tag fails with `ImageTagAlreadyExistsException`. A tag can still be *deleted* and pushed again, but it can never silently point somewhere else: as long as nobody deletes tags or changes the setting, a tag is as reliable as a digest, and much easier to read.
- **Applied in:** Lab 1 and the debugging lab.
- **Source:** https://docs.aws.amazon.com/AmazonECR/latest/userguide/image-tag-mutability.html · https://docs.aws.amazon.com/AmazonECS/latest/developerguide/deployment-type-ecs.html#deployment-container-image-stability (container image resolution)

### Releases: build once, give the same bytes a version

- **Problem it solves:** `sha-…` names a build, but people talk about **versions**: "v1.2.0 has the new orders field", "roll back to v1.1.0". The tempting way to make `v1.2.0` is to rebuild from the commit with a different tag. But a rebuild is a *new* image: base image updates, newer package versions, a different build machine. What you release is then not what you tested.
- **How it works:** a release in this course is **a second tag on an image that already exists** (the image main runs now), plus a git tag on the same commit:
  - the new workflow `release.yml` has a **Run workflow** button with a `version` input;
  - it copies the image's **manifest** (the small JSON document listing its layers) from `sha-<commit>` to `v1.2.0` with `aws ecr put-image`, so both tags point at the **same digest**. No build, no new layers;
  - it pushes the git tag `v1.2.0` on the same commit, so the code for every release is one `git checkout v1.2.0` away.

  Version numbers follow **semantic versioning**, `vMAJOR.MINOR.PATCH`: bump PATCH for a fix, MINOR for a new feature that doesn't break anyone, MAJOR for a change that does. From `v1.0.0`: a bug fix → `v1.0.1`; a new optional field → `v1.1.0`; removing a field clients use → `v2.0.0`. The workflow refuses anything that isn't `vX.Y.Z`, and refuses a version that already exists.
- **Applied in:** Lab 3.
- **Source:** https://docs.aws.amazon.com/AmazonECR/latest/userguide/image-retag.html · https://semver.org/

### Immutability has consequences: re-runs and clean-up

- **Problem it solves:** two things that worked with mutable tags break with immutable ones.
- **How it works:**
  - **Re-running a Deploy run** (2.3's debugging lab did exactly that) runs `publish` again for the same commit. With immutable tags its `docker push` to `sha-<commit>` fails. So `publish` now asks ECR first: if the tag exists, it skips the build and reuses the image. A job that gives the same result however many times you run it is called **idempotent**.
  - **The lifecycle policy** (1.4: "keep the 10 newest images") would sooner or later delete `v1.0.0`, and then a rollback to it fails. The new policy has three rules, checked in order:
    1. keep the 30 newest `v…` releases;
    2. keep the 10 newest `sha-…` images (released ones count toward the 10, but rule 1 protects them);
    3. delete untagged images after 7 days.

    An image matched by a higher-priority rule is never expired by a lower one. Example: an image tagged `sha-3f2a…` and `v1.0.0` matches rule 1 first, so rule 2 never deletes it.
- **Applied in:** Labs 1 and 2.
- **Source:** https://docs.aws.amazon.com/AmazonECR/latest/userguide/LifecyclePolicies.html (lifecycle policy rules and evaluation)

### Rollback to a release, and the release flow so far

- **Problem it solves:** the circuit breaker (2.3) rolls back a release that never becomes healthy. But a release can be healthy and still wrong: a bug in an answer, a missing field. Then a person decides to go back.
- **How it works:** with immutable tags, rolling back is deploying an older tag: `terraform apply -var image_tag=v1.0.0` runs **exactly** the bytes v1.0.0 was, checked by comparing digests. The way a release replaces the old one is still a **rolling update** (2.2): new tasks start, pass health checks, old ones stop. Two other strategies exist, and you'll meet them in job descriptions:
  - **blue/green:** start a full second copy ("green") next to the live one ("blue"), test it, then switch all traffic at once, keeping blue ready for an instant switch back;
  - **canary:** send a small share of traffic (say 10%) to the new version first, and widen it only if it behaves.

  ECS can run blue/green deployments itself; AWS's documentation recommends that over the older blue/green done through a separate service, CodeDeploy.
- **Applied in:** Lab 4.
- **Source:** https://docs.aws.amazon.com/AmazonECS/latest/developerguide/deployment-type-blue-green.html · https://docs.aws.amazon.com/AmazonECS/latest/developerguide/deployment-type-bluegreen.html ("We recommend that you use the Amazon ECS blue/green deployment.")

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
> **Reference solution:** `~/aws-devops-course/phases/phase-2/05-versioned-immutable-artifacts/solutions/aws-devops-platform/` (`infra/bootstrap/main.tf`, `.github/workflows/`).

### Lab 1 — Immutable tags, and a lifecycle that keeps releases

- **Region:** `us-east-1`.
- **Task:** switch the repository to immutable tags with a release-safe lifecycle policy, and see ECR refuse to move a tag. Dev can stay down.

```bash
git switch main && git pull && git switch -c feature/immutable-tags
```

In `infra/bootstrap/main.tf`, change `image_tag_mutability` to `"IMMUTABLE"` and replace the `aws_ecr_lifecycle_policy` resource with the reference solution's (three rules; read each `description`).

```bash
terraform -chdir=infra/bootstrap plan        # read it: 2 to change, nothing to add or destroy
terraform -chdir=infra/bootstrap apply
```

**Now try to move a tag.** Take the newest image's tag, and try to point it at the oldest image's manifest:

```bash
NEWEST="$IMAGE_TAG"
OLDEST_DIGEST="$(aws ecr describe-images --repository-name aws-devops-platform \
  --query 'sort_by(imageDetails,&imagePushedAt)[0].imageDigest' --output text)"
MANIFEST="$(aws ecr batch-get-image --repository-name aws-devops-platform \
  --image-ids imageDigest="$OLDEST_DIGEST" --query 'images[0].imageManifest' --output text)"
aws ecr put-image --repository-name aws-devops-platform --image-tag "$NEWEST" --image-manifest "$MANIFEST"; echo "exit: $?"
```

- **Expected result:** the plan shows `~ image_tag_mutability = "MUTABLE" -> "IMMUTABLE"` on `aws_ecr_repository.app`, the lifecycle policy's `~ policy` changing from one rule to three, and `Plan: 0 to add, 2 to change, 0 to destroy.`. Existing images aren't touched. `put-image` fails with an error containing `ImageTagAlreadyExistsException` and `exit: 254` (the AWS CLI's exit code for an error from AWS).
- **Verification command:**

```bash
aws ecr describe-repositories --repository-names aws-devops-platform \
  --query 'repositories[0].imageTagMutability' --output text                                  # expect: IMMUTABLE
aws ecr get-lifecycle-policy --repository-name aws-devops-platform \
  --query 'lifecyclePolicyText' --output text | python3 -c 'import json,sys; [print(r["rulePriority"], r["description"]) for r in json.load(sys.stdin)["rules"]]'
# expect three lines: 1 Releases (v...) …, 2 Builds (sha-...) …, 3 Untagged images …
```

Commit and push the branch, open the pull request (its **Terraform / plan** shows nothing for dev: bootstrap isn't planned in CI, 2.4), merge, and delete the branch:

```bash
git commit -am "ECR: immutable tags, lifecycle policy that keeps releases" && git push -u origin feature/immutable-tags
# … after merging on GitHub:
git switch main && git pull && git branch -d feature/immutable-tags && git fetch --prune
```

- **Teardown command:** none: the repository is part of the long-lived `bootstrap`. 1.5's section 9 removes it at the end of the course.
- **Cost note:** USD 0 (ECR settings have no charge).

### Lab 2 — A publish job that's safe to re-run

- **Region:** `us-east-1` (GitHub runs it).
- **Task:** see a re-run fail because of immutability, then make `publish` idempotent and record each image's digest.

**1. The failure.** This run is meant to fail: watch where it fails and why. Nothing is broken, and nothing needs cleaning up. On GitHub (UI as of 2026-12-13): **Actions** → **Deploy** → the run for Lab 1's merge → **Re-run all jobs**.

**2. The fix.** On a new branch, copy `.github/workflows/deploy.yml` from the reference solution and compare (`git diff`). `publish` gains two steps:
- **Already published?** asks ECR whether `sha-<commit>` exists. If it does, the build-and-push step is skipped. If ECR says `ImageNotFoundException`, it builds. Any other error fails the step (2.3's rule: never guess).
- **Record the image digest** writes `sha-… = sha256:…` into the run summary, every time: the image's real identity, kept with the run.

```bash
git switch -c feature/idempotent-publish
# copy deploy.yml from the reference solution, then:
git diff --stat && git commit -am "Deploy: skip publishing an image that exists; record its digest" && git push -u origin feature/idempotent-publish
```

Open the pull request, merge it, and when the **Deploy** run for the merge has finished, open it and **Re-run all jobs** again.

- **Expected result:**
  - step 1: `publish` red at **Build and push the image**, with a `docker push` error saying the tag already exists and can't be overwritten because the repository is immutable (the exact wording comes from ECR);
  - the merge's Deploy run: `publish` builds and pushes, and the summary shows `Pushed …:sha-…` and `` `sha-…` = `sha256:…` ``. With dev down, `deploy` deploys nothing (2.3);
  - its re-run: **Already published?** writes `` `sha-…` is already in ECR (a re-run): not rebuilding. ``, **Build and push** is **skipped**, and the summary shows the **same digest** as the first run.
- **Verification command:**

```bash
git switch main && git pull && git branch -d feature/idempotent-publish && git fetch --prune
TAG="sha-$(git rev-parse HEAD | cut -c1-12)"
aws ecr describe-images --repository-name aws-devops-platform --image-ids imageTag="$TAG" \
  --query 'imageDetails[0].[imageTags,imageDigest]' --output text      # expect: the same sha256:… as both run summaries
```

- **Teardown command:** none (no AWS resources).
- **Cost note:** ≈ 15 Actions minutes.

### Lab 3 — Cut a release without rebuilding

- **Region:** `us-east-1` (GitHub runs it).
- **Task:** add `release.yml`, release main's image as `v1.0.0`, and see the workflow refuse a bad or repeated version.

Copy `.github/workflows/release.yml` from the reference solution and read it with the concepts open: `workflow_dispatch` (the **Run workflow** button, with a typed input); `contents: write` (lets the job push a git tag); `id-token: write` (keyless AWS login through OIDC, 1.5); the version check; `batch-get-image` → `put-image` (no `docker build` anywhere); the git tag.

```bash
git switch -c feature/release-workflow
# copy release.yml from the reference solution, then:
git add .github/workflows/release.yml && git commit -m "Release workflow: version main's image without rebuilding" && git push -u origin feature/release-workflow
```

Merge the pull request and wait for its **Deploy** run to finish (`publish` must have pushed the merge's image). Then, on GitHub (UI as of 2026-12-13): **Actions** → **Release** → **Run workflow** → branch `main`, version `v1.0.0` → **Run workflow**. Then run it twice more: once with `v1.0.0` again, once with `1.1`.

```bash
git switch main && git pull && git branch -d feature/release-workflow && git fetch --prune
git fetch --tags && git tag --list 'v*'
aws ecr describe-images --repository-name aws-devops-platform --image-ids imageTag=v1.0.0 \
  --query 'imageDetails[0].[imageTags,imageDigest]' --output text
```

- **Expected result:**
  - the first run is green; its summary says `Released v1.0.0`, `same image as sha-…`, and a digest;
  - ECR shows **one** image with **two** tags, `sha-…` and `v1.0.0`, and that image's digest is the one in the merge's Deploy summary: nothing was rebuilt;
  - `git tag --list 'v*'` prints `v1.0.0`, and `git rev-parse v1.0.0` is your merge commit;
  - the second run fails at **Check the version number**: `v1.0.0 already exists: a version is released once, then never changes`;
  - the third fails there too: `version must look like v1.2.3, got '1.1'`.
- **Verification command:**

```bash
[ "$(git rev-parse v1.0.0)" = "$(git rev-parse origin/main)" ] && echo "v1.0.0 = main"              # expect: v1.0.0 = main
aws ecr describe-images --repository-name aws-devops-platform --image-ids imageTag=v1.0.0 \
  --query 'length(imageDetails[0].imageTags)' --output text                                         # expect: 2
```

- **Teardown command:** none. Releases are kept on purpose (that's the point); the lifecycle policy keeps the 30 newest.
- **Cost note:** USD 0 for the release (no new storage); ≈ 15 Actions minutes for the PR and its Deploy run.

### Lab 4 — Roll back to an exact release

- **Region:** `us-east-1`.
- **Task:** with dev up, ship a newer build, roll back to `v1.0.0`, prove by digest that it's the same image, and roll forward again.

**1. Bring dev up on `v1.0.0`:**

```bash
terraform -chdir=infra/envs/dev init -backend-config="bucket=tfstate-${ACCOUNT_ID}-us-east-1"
terraform -chdir=infra/envs/dev apply -var "image_tag=v1.0.0"
ALB="$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)"
curl -s "http://$ALB/version"; echo
```

**2. Ship something newer.** Merge a small change through a pull request (a line in `README.md`). Its **Deploy** run rolls it out to dev (dev is up).

```bash
git switch main && git pull
NEW="sha-$(git rev-parse HEAD | cut -c1-12)"
./scripts/verify_deploy.sh dev "$NEW"; echo "exit: $?"
```

**3. Roll back.** "The new build has a bug: go back to v1.0.0."

```bash
terraform -chdir=infra/envs/dev apply -var "image_tag=v1.0.0"
./scripts/verify_deploy.sh dev v1.0.0; echo "exit: $?"
curl -s "http://$ALB/version"; echo
TASK="$(aws ecs list-tasks --cluster orders-dev --service-name orders-api --query 'taskArns[0]' --output text)"
aws ecs describe-tasks --cluster orders-dev --tasks "$TASK" --query 'tasks[0].containers[0].imageDigest' --output text
aws ecr describe-images --repository-name aws-devops-platform --image-ids imageTag=v1.0.0 --query 'imageDetails[0].imageDigest' --output text
```

**4. Roll forward** to the fixed build (here: the same `$NEW`, since nothing was really wrong):

```bash
terraform -chdir=infra/envs/dev apply -var "image_tag=$NEW"
./scripts/verify_deploy.sh dev "$NEW"; echo "exit: $?"
```

- **Expected result:**
  - step 1: `/version` returns the `sha-…` of the commit `v1.0.0` was cut from. That's expected: an image reports the build it is, and `v1.0.0` is a second name for the same image;
  - step 2: the Deploy run goes green, and `verify_deploy.sh` says `OK` for `$NEW`;
  - step 3: the plan replaces the task definition and updates the service; `verify` says `verify: OK, v1.0.0 is live`; `/version` shows `v1.0.0`'s commit again; the task's digest and ECR's digest for `v1.0.0` are **identical**: the exact bytes, not a rebuild;
  - step 4: `OK` for `$NEW`.
- **Verification command:**

```bash
curl -s "http://$ALB/version"; echo                                                                # expect: {"version":"<$NEW>"}
./scripts/tf_plan.sh dev >/dev/null 2>&1; echo "exit: $?"                                         # expect: exit: 0 (state and dev agree)
```

- **Teardown command:** continue to the debugging lab, or `./scripts/teardown.sh dev`, then section 9's **Confirm nothing is left**.
- **Cost note:** dev ≈ USD 0.05/hour while up.

## 7. Debugging lab

- **Region:** `us-east-1`.
- **Scenario:** during an incident, a teammate needed a hotfix on dev fast. They switched the repository back to mutable tags in the console, pushed a different build under the tag dev runs, and restarted the service. The change wasn't written down anywhere.
- **How to create the broken state:** with dev up on `$NEW` (end of Lab 4) and the "every new terminal" lines done:

```bash
bash ~/aws-devops-course/phases/phase-2/05-versioned-immutable-artifacts/labs/debug-moved-tag/break.sh
```

- **Symptom you will see:** after 3–5 minutes, `./scripts/verify_deploy.sh dev "$NEW"` still says `verify: OK, sha-… is live`. But `curl -s "http://$ALB/version"` answers with a **different** `sha-…`.
- **Your task:**
  1. Why does `verify_deploy.sh` say OK? What exactly does it compare?
  2. Find the digest dev actually runs, and the digest `$NEW` *should* be. (Two places record the second one: one from Lab 2, one in ECR.)
  3. How was the tag moved at all? Which tool shows that, without reading the console?
  4. Fix it so that `$NEW` means the right image again, dev runs it, and it can't happen again. Think about the **order** of your steps.
  5. Write one sentence: what was wrong, and which output proved it.
- **Done when:**

```bash
curl -s "http://$ALB/version"; echo                                                                # expect: {"version":"<$NEW>"}
terraform -chdir=infra/bootstrap plan -detailed-exitcode >/dev/null; echo "plan exit: $?"           # expect: plan exit: 0
aws ecr describe-repositories --repository-names aws-devops-platform --query 'repositories[0].imageTagMutability' --output text   # expect: IMMUTABLE
```

- **Teardown:** section 9.

**Doing it in a new sitting** (dev was torn down after Lab 4): bring dev up on the newest build first, then run `break.sh`:

```bash
git switch main && git pull
NEW="sha-$(git rev-parse HEAD | cut -c1-12)"
terraform -chdir=infra/envs/dev apply -var "image_tag=$NEW"
ALB="$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)"
```

The diagnosis and model explanation are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. What's the difference between an image's tag and its digest? Which one can change, and when?
2. Why does this course release `v1.0.0` by copying a manifest instead of `docker build -t …:v1.0.0`? What could differ in a rebuild?
3. A Deploy run is re-run. Walk through `publish` with immutable tags: what does each step do, and why is that safe?
4. Why did the lifecycle policy need changing when releases arrived? What would happen to `v1.0.0` under the old one, and when?
5. You need to roll back dev to `v1.2.0`. What's the command, and how do you prove the running image is exactly `v1.2.0`'s?
6. `verify_deploy.sh` said OK while dev ran the wrong code. What does it check, and what would make that check trustworthy?
7. Rolling update, blue/green, canary: one sentence each on how traffic moves, and one advantage of blue/green over rolling.
8. Which semantic version comes after `v1.4.2` for: a bug fix; a new optional field in the orders API; removing a field clients use?

## 9. Teardown

**At the end of every sitting:**

```bash
cd ~/aws-devops-platform
export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
eval "$(aws configure export-credentials --profile p0-admin --format env)"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
./scripts/teardown.sh dev; echo "exit: $?"            # expect: … nothing tagged env=dev left …, exit: 0
```

Don't merge to `main` or run a workflow while `teardown.sh` runs: wait for `exit: 0`.

**Confirm nothing is left:**

```bash
python3 scripts/check_tags.py dev; echo "exit: $?"                                                  # expect: … nothing tagged env=dev left …, exit: 0
./scripts/env_is_up.sh dev                                                                          # expect: up=false
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/dev/" | grep -c tflock                           # expect: 0
aws ecr describe-repositories --repository-names aws-devops-platform --query 'repositories[0].imageTagMutability' --output text   # expect: IMMUTABLE
terraform -chdir=infra/bootstrap plan -detailed-exitcode >/dev/null; echo "plan exit: $?"                                   # expect: plan exit: 0
```

If the repository says `MUTABLE` (a debugging lab left unfinished), run `terraform -chdir=infra/bootstrap apply` and check again.

**Kept on purpose:**
- the ECR images and their tags, including `v1.0.0` (≈ USD 0.01/month per image of ≈ 0.1 GB; the lifecycle policy caps them);
- 2.4's daily drift check (≈ 1 Actions minute a day);
- the git tag `v1.0.0`;
- `release.yml` and the updated `deploy.yml` (no cost until run).

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-12-13. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** `us-east-1`.
- **Versions:** Terraform 1.17.2 · `hashicorp/aws` 6.75.0 · AWS CLI 2.33.14 · `aws-actions/configure-aws-credentials@v6` · `aws-actions/amazon-ecr-login@v2` · `hashicorp/setup-terraform@v4` (in `deploy.yml`) · `actions/checkout@v7` · runner `ubuntu-24.04` (with `jq` preinstalled).
- **Notes (author dry run, not a verification):** `terraform fmt -check` passed; `validate` passed for `bootstrap` with the 2.4 code and this module's change is to `main.tf` only (a full Terraform run on the mock timed out on this machine's memory). All three workflows parse as YAML. Against a local mock of AWS (moto 5.2.7), using the AWS CLI: the three-rule lifecycle policy was accepted and switching to `IMMUTABLE` worked; Lab 1's overwrite was refused; the **Already published?** logic said yes for an existing tag and no (`ImageNotFoundException`) for a missing one; the release steps gave one image two tags with one digest, accepted a re-run, and refused a commit with no image; `break.sh` set the repository to `MUTABLE` and moved the live tag to another digest; the solution's fix put it back. The mock returns `ImageAlreadyExistsException` where AWS documents `ImageTagAlreadyExistsException` for a moved tag. **Not run against real AWS or GitHub:** the workflows, ECR's exact error texts, the lifecycle policy actually expiring images, ECS digest resolution, and a run by a human.
