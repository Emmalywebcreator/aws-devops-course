---
phase: "phase-1"
moduleId: "1.6"
title: "Phase 1 gate"
goal: "Prove one commit flows from pull request to a published image that reports its own version, show the account is clean, and pass the Phase 1 exit gate."
timeEstimate: "5.5-8h"
costEstimate: "<$1"
costAssumptions: "us-east-1; ECR storage USD 0.10/GB-month (AWS price list, checked 2026-12-13); 1-2 extra images about 0.1 GB each; two pulls of about 0.1 GB each out to the internet at USD 0.09/GB (author's figure, re-check; AWS's monthly free data-out allowance not assumed); GitHub Free Actions minutes; skip teardown ≈ $0.001/day for the images"
lastVerified: null
prerequisites: ["1.5"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "terraform": "1.17.2"
  "awscli": "2.33.14"
  "docker.io": "29.1.3-0ubuntu3~24.04.2"
  "python-image": "3.12.16-slim"
---

# Phase 1 · Module 1.6 — Phase 1 gate

## 1. Goal

Prove one commit flows from pull request to a published image that reports its own version, show the account is clean, and pass the Phase 1 exit gate.

## 2. Prerequisites

- **Modules:** all of Phase 1: [1.1](../01-app-local/module.md), [1.2](../02-containers/module.md), [1.3](../03-ci-github-actions/module.md), [1.4](../04-terraform-intro/module.md) and [1.5](../05-ci-publish-ecr/module.md). Your `aws-devops-platform` repo has the app, tests, Dockerfile, `compose.yaml`, `ci.yml` with `test`, `image` and `publish`, and `infra/bootstrap` (applied, with its local state).
- **Tools installed:** Docker with buildx (1.2), Terraform 1.17.2 and the AWS CLI with your `aws login` session (1.4).
- **Access:** your AWS account (admin user) and GitHub.
- Update the course clone for the lab files: `git -C ~/aws-devops-course pull`.

**This module is the Phase 1 exit gate.** The gate itself, all four parts (A–D) and every check, is in [`assessments/phase-1-gate.md`](../../../assessments/phase-1-gate.md). Lab 1 makes one last change so the pipeline can prove itself; Labs 2–4 collect the evidence. If one part doesn't pass, you fix only that part and re-check it: parts that already passed still count. Most learners re-check at least one part; that's normal.

## 3. Time estimate

**5.5–8 hours.** Most of it is writing (Gate D and the README) and re-collecting debugging-lab output for Gate B.

| Lab | Time |
|---|---|
| 1 — Make the image report its own version | 1 h |
| 2 — Pull the published image and check it | 0.5 h |
| 3 — Gate C: run the checks, save the evidence | 1–1.5 h |
| 4 — Gates A, B and D: evidence, explanations and README | 2–4 h |
| Debugging lab | 0.5 h |
| Reading the concepts | 0.5 h |

## 4. Cost estimate

**Under USD 1** (a few cents).

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| ECR storage: 1–2 more images | **yes, per GB-month** | USD 0.10 per GB-month (`us-east-1`, AWS price list, checked 2026-12-13) | about 0.1 GB each (1.5 Lab 3 showed you your size) | ≈ USD 0.02/month |
| Data transfer out of AWS (pulling the image to your computer in Labs 2 and 3) | per GB | USD 0.09 per GB (author's figure; ECR bills data out at the same rates as EC2: **re-check** at https://aws.amazon.com/ecr/pricing/; AWS's monthly free data-out allowance not assumed) | 2 pulls × ≈ 0.1 GB = 0.2 GB | ≈ USD 0.02 |
| GitHub Actions minutes | only while running | GitHub Free: 2,000 minutes/month for private repos (1.3) | 4 runs (Lab 1's PR and merge, Lab 4's PR and merge) × about 5 minutes ≈ 20 minutes | USD 0 |
| IAM, OIDC provider, Terraform | no | no charge | already exist | USD 0 |

- **Pricing assumptions:** Region `us-east-1`; on-demand; no free tier assumed.
- **Total if you follow the teardown steps:** under USD 1.
- **If you skip teardown: about USD 0.001/day**, the same as following it: this module's 1–2 new images (≈ 0.2 GB × USD 0.10 / 30 ≈ USD 0.0007/day) are *kept on purpose*, and teardown only removes local files. Nothing in this module runs or bills by the hour.
- **The whole repository, for reference:** the lifecycle policy caps it at about 10 images ≈ 1 GB ≈ **USD 0.10/month** (≈ USD 0.003/day).

## 5. Concepts

> Short, and used straight away. Everything else was taught in 1.1–1.5.

### A version you can prove from the outside

- **Problem it solves:** since 1.5, every image in ECR is tagged with the commit it was built from. But the running app doesn't know that: `/version` says `local` (1.1's default). Once the image runs somewhere, you'd have no way to ask it "which code are you?".
- **How it works:** a Dockerfile has two kinds of variables:
  - **`ARG`** is a **build argument**: a value you can pass to `docker build --build-arg NAME=value`. It exists **only while the image is being built**, then it's gone.
  - **`ENV`** sets an **environment variable** that is saved **in the image** and is there every time a container runs (1.2).

  To hand a build-time value to the running app, you need both. `ARG APP_VERSION=local` receives it; `local` is the default for builds on your computer. `ENV APP_VERSION=${APP_VERSION}` keeps it in the image. The `publish` job passes `--build-arg APP_VERSION=sha-…`, and from then on `curl …/version` answers with the same tag the image has in ECR. The image proves its own identity.
- **The command that shows it:** `docker image inspect <image> --format '{{json .Config.Env}}'` lists the variables saved in the image (`Config` is the settings stored inside the image; `Env` is its list of environment variables).
- **Applied in:** Labs 1–2 and the debugging lab.
- **Source:** https://docs.docker.com/reference/dockerfile/#arg and https://docs.docker.com/reference/dockerfile/#env

### What a gate is for

- **Problem it solves:** "I did the labs" isn't the same as "I can do this". Phase 2 builds a running service on top of everything in Phase 1; gaps here become confusing failures there.
- **How it works:** the gate asks for **evidence** you can show anyone: real command output (Gate C), working debugging-lab fixes (Gate B), and explanations in your own words (Gate D). It's also a small rehearsal of real work: a change goes through a pull request, the pipeline proves it, and you can show exactly what's running and what it costs.

## 6. Labs

> **Region:** `us-east-1`.
>
> **Where:** `~/aws-devops-platform`.
>
> **Every new terminal (Labs 2 and 3):** the same lines as 1.4:
>
> ```bash
> cd ~/aws-devops-platform
> export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
> aws login --profile p0-admin          # if your session has expired
> eval "$(aws configure export-credentials --profile p0-admin --format env)"
> ```
>
> **Reference solution:** `~/aws-devops-course/phases/phase-1/06-phase-1-gate/solutions/aws-devops-platform/` (`Dockerfile` and `.github/workflows/ci.yml` after Lab 1).

### Lab 1 — Make the image report its own version

- **Region:** none (local and GitHub). The merge at the end publishes to ECR in `us-east-1`.
- **Task:** pass the commit into the image at build time so `/version` reports it, make CI prove it, and merge.

```bash
cd ~/aws-devops-platform && git switch main && git pull
git switch -c feature/version-in-image
```

**1. The Dockerfile.** Just above `EXPOSE 8000`, add:

```dockerfile
# The version this image reports at /version: CI passes the commit with --build-arg; a local build says "local".
ARG APP_VERSION=local
ENV APP_VERSION=${APP_VERSION}
```

Try it on your computer, with and without the build argument:

```bash
docker build -t orders-api:local .
docker build --build-arg APP_VERSION=test-123 -t orders-api:argtest .
docker run --rm orders-api:local sh -c 'echo $APP_VERSION'          # local
docker run --rm orders-api:argtest sh -c 'echo $APP_VERSION'        # test-123
docker rmi orders-api:argtest
```

`sh -c '…'` runs the quoted command in a shell inside the container, so `$APP_VERSION` is read *there*, not in your terminal.

**2. CI.** In `.github/workflows/ci.yml`, make three changes:

- in the `image` job, build with a known version:

  ```yaml
        - name: Build the image
          run: docker build --build-arg APP_VERSION=ci -t orders-api:ci .
  ```

- in its smoke test, drop `-e APP_VERSION=ci` from `docker run` (the version now comes from the image), and make the `/version` line *check* the answer:

  ```yaml
            docker run -d --name ci-smoke -p 8000:8000 orders-api:ci
            curl -fsS --retry 15 --retry-all-errors --retry-delay 1 http://127.0.0.1:8000/health
            curl -fsS http://127.0.0.1:8000/version | grep -q '"version":"ci"'   # the build-arg reached the running app
  ```

  `grep -q` prints nothing and exits non-zero if the text isn't found, so a missing version fails the step.

- in the `publish` job, pass the tag into the build:

  ```yaml
            docker build --build-arg APP_VERSION="$TAG" -t "$IMAGE" .
  ```

**3. Commit, pull request, merge.**

```bash
git add Dockerfile .github/workflows/ci.yml
git commit -m "Image reports its commit at /version"
git push -u origin feature/version-in-image
```

On the pull request, **CI / test** and **CI / image** must be green (`publish` is skipped). Merge with **Create a merge commit**, delete the branch, and watch the run on `main`: this time `publish` builds the image with the merge commit's tag *inside* it.

```bash
git switch main && git pull
git branch -d feature/version-in-image && git fetch --prune
git branch -a --list '*version-in-image'       # expect: no output (locally)
git ls-remote --heads origin feature/version-in-image   # expect: no output (on GitHub)
```

- **Expected result:** locally, `local` then `test-123`. On the PR, `image` passes (its `grep` found `"version":"ci"`). On `main`, all three jobs are green and the run summary names `…/aws-devops-platform:sha-<12 characters>`.
- **Verification command:**

```bash
docker image inspect orders-api:local --format '{{json .Config.Env}}' | grep -o 'APP_VERSION=[^"]*'   # expect: APP_VERSION=local
grep -c 'build-arg APP_VERSION' .github/workflows/ci.yml                                            # expect: 2
```

- **Teardown command:** none: these changes stay. (`orders-api:argtest` was removed above.)
- **Cost note:** one more image in ECR (≈ USD 0.01/month) and two CI runs.

### Lab 2 — Pull the published image and check it

- **Region:** `us-east-1`.
- **Task:** download the image CI just published, run it, and confirm it reports exactly the commit it's tagged with. This is check **P1** of the gate.

```bash
TAG="sha-$(git rev-parse HEAD | cut -c1-12)"; echo "$TAG"
REGISTRY="$(aws sts get-caller-identity --query Account --output text).dkr.ecr.us-east-1.amazonaws.com"
aws ecr get-login-password | docker login --username AWS --password-stdin "$REGISTRY"
docker run -d --rm --name gate-check -p 8000:8000 "$REGISTRY/aws-devops-platform:$TAG"
curl -s --retry 15 --retry-all-errors --retry-delay 1 http://127.0.0.1:8000/version; echo
docker stop gate-check
```

`aws ecr get-login-password` prints a temporary registry password (valid for 12 hours), and `--password-stdin` hands it to `docker login` without it appearing on screen or in your shell history. `docker run` pulls the image first, because it isn't on your computer yet.

- **Expected result:** `Login Succeeded`; Docker downloads the image (about 0.1 GB, a minute or two); `/version` prints `{"version":"sha-…"}` with **exactly** the tag in `$TAG`. If it prints `local`, the build argument didn't reach the image: the debugging lab is that exact problem. If `docker run` says `manifest unknown`, there's no image with that tag yet: the `publish` job hasn't finished, or it failed. Check the **Actions** tab, wait for green, and run it again.
- **Verification command:**

```bash
[ "$(docker run --rm "$REGISTRY/aws-devops-platform:$TAG" sh -c 'echo $APP_VERSION')" = "$TAG" ] && echo "image reports its own tag"
# expect: image reports its own tag
```

- **Teardown command:** remove the pulled copy from your computer, and log Docker out of the registry:

```bash
docker rmi "$REGISTRY/aws-devops-platform:$TAG"
docker logout "$REGISTRY"
docker images --format '{{.Repository}}' | grep -c 'dkr.ecr'       # expect: 0
```

- **Cost note:** one download of about 0.1 GB from AWS ≈ USD 0.01.

### Lab 3 — Gate C: run the checks, save the evidence

- **Region:** `us-east-1`.
- **Task:** run checks **P1–P6** from [`assessments/phase-1-gate.md`](../../../assessments/phase-1-gate.md), Gate C, exactly as written there, on the same day, and paste every command and its output into your evidence file. Then take the **P7** screenshot.

```bash
mkdir -p docs
cp ~/aws-devops-course/phases/phase-1/06-phase-1-gate/labs/templates/phase-1-evidence.md docs/phase-1-evidence.md
```

For each check, P1 to P6:
1. Run it as written in the gate file. (P1 repeats Lab 2: run it again, so all the evidence is from one session.)
2. Run it again, piped through the `sed` from the top of the gate file, so your account ID becomes `<account-id>`.
3. Paste the command and that cleaned output under the check's heading (`# P1`, `# P2`, …) in the Gate C block of `docs/phase-1-evidence.md`.

For **P7**, screenshot the **Actions** tab run for Lab 1's merge, with `test`, `image` and `publish` green, and save it as `docs/phase-1-pipeline.png`.

**If a check doesn't match its `expect` line,** that's useful information, not a failed phase. P2 exit `2` means drift: run `terraform -chdir=infra/bootstrap plan` and read it (1.4 Lab 4). P3 lists a key: find out what made it, then delete it (0.4 Lab 6 shows how). P6 lists something: the gate file says what to do. Fix it, then re-run only that check.

- **Expected result:** every check matches its `expect` line: P1 the same `sha-…` three times; P2 `plan exit: 0`; P3 `0` and `[]`; P4 `allowed` / `implicitDeny`; P5 a small number; P6 only the Phase 1 resources, `[]` for Phase 0, and no output from the all-region loop.
- **Verification command:**

```bash
grep -c 'plan exit: 0' docs/phase-1-evidence.md        # expect: 1 (P2's output is pasted)
grep -c 'implicitDeny' docs/phase-1-evidence.md         # expect: 1 or more (P4's output is pasted)
grep -cE '[0-9]{12}' docs/phase-1-evidence.md           # expect: 0 (no account ID left)
ls docs/phase-1-pipeline.png                            # expect: the file name, no error
```

- **Teardown command:** Lab 2's teardown again (P1 pulled the image): `docker rmi "$REGISTRY/aws-devops-platform:$TAG"; docker logout "$REGISTRY"`.
- **Cost note:** one more pull ≈ USD 0.01.

### Lab 4 — Gates A, B and D: evidence, explanations and README

- **Region:** none, unless you re-run a debugging lab that needs AWS (1.4, 1.5: `us-east-1`).
- **Task:** finish `docs/phase-1-evidence.md`, update `README.md`, and merge both.

1. **Gate A:** the date you passed each module's Self-check.
2. **Gate B:** each debugging lab's **"Done when"** output, plus one sentence per cause. If you didn't keep it, re-run that debugging lab (each has its own setup and teardown). For 1.3 and 1.5, a screenshot of the green check is the evidence.
3. **Gate D:** **E1**, **E2** and **E3** in your own words, within the word counts, using your own repo as the example. Notes allowed; copied or AI-written text is not. The questions are in the gate file and in this module's self-check.
4. **README:** update `README.md` so it covers every item in the gate's README list: what it is, how to run and test it, what CI does, how images are published and tagged, how to see the running version, the cost to keep it, teardown, and what's not built yet.
5. **Self-grade or ask a mentor** with the rubric at `solutions/assessments/phase-1-exit-gate-key.md` in the course repo (deliberately not linked from the course pages), then fill in the Result table.

```bash
git switch -c docs/phase-1-gate
git add docs README.md
git commit -m "Phase 1 exit evidence and README"
git push -u origin docs/phase-1-gate
```

Open a pull request, let CI go green, merge (merge commit), delete the branch.

- **Expected result:** the evidence file has no empty section; the README covers all eight items; CI is green on the docs PR (a docs-only change still runs the checks).
- **Verification command:**

```bash
git switch main && git pull
ls docs/phase-1-evidence.md docs/phase-1-pipeline.png README.md       # expect: all three, no error
grep -cE '[0-9]{12}' docs/phase-1-evidence.md                          # expect: 0
[ "$(git rev-parse main)" = "$(git ls-remote origin refs/heads/main | cut -f1)" ] && echo "main matches GitHub"   # expect: main matches GitHub
```

- **Teardown command:** `git branch -d docs/phase-1-gate && git fetch --prune`, then `git branch -a --list '*phase-1-gate'` and `git ls-remote --heads origin docs/phase-1-gate` (expect: no output from either).
- **Cost note:** one CI run.

## 7. Debugging lab

- **Region:** none (local only).
- **Scenario:** a teammate added version reporting to the Dockerfile themselves. CI builds with `--build-arg APP_VERSION=sha-…`, the image in ECR has the right tag, but the running app insists it's `local`.
- **How to create the broken state:**

```bash
bash ~/aws-devops-course/phases/phase-1/06-phase-1-gate/labs/debug-version/break.sh
```

  This copies your repo (without `.venv` and `.git`) to `~/adp-debug-version`, swaps in the teammate's Dockerfile, and builds `orders-api:debug-version` exactly the way `publish` does, with `--build-arg APP_VERSION=sha-0123456789ab`. Nothing touches AWS or GitHub.
- **Symptom you will see:**

```bash
docker run -d --rm --name debug-version -p 8000:8000 orders-api:debug-version && sleep 3
curl -s http://127.0.0.1:8000/version; echo        # {"version":"local"}
docker stop debug-version
```

- **Your task:**
  1. Show what the image actually contains: `docker image inspect orders-api:debug-version --format '{{json .Config.Env}}'`. Is `APP_VERSION` there?
  2. Compare the teammate's `~/adp-debug-version/Dockerfile` with yours. What's missing, and why does the build argument vanish? (Concepts: `ARG` vs `ENV`.)
  3. Fix the teammate's Dockerfile, rebuild it the same way, and prove it.
  4. Write one sentence: what was wrong, and which command proved it.
- **Done when:**

```bash
cd ~/adp-debug-version
docker build -q --build-arg APP_VERSION=sha-0123456789ab -t orders-api:debug-version . >/dev/null
docker run --rm orders-api:debug-version sh -c 'echo $APP_VERSION'         # expect: sha-0123456789ab
docker build -q -t orders-api:debug-version-local . >/dev/null                 # and without the build argument…
docker run --rm orders-api:debug-version-local sh -c 'echo $APP_VERSION'   # expect: local
```

- **Teardown:**

```bash
docker rmi orders-api:debug-version orders-api:debug-version-local
cd ~ && rm -rf ~/adp-debug-version
[ ! -e ~/adp-debug-version ] && echo removed                                       # expect: removed
docker images orders-api --format '{{.Tag}}' | grep -c debug-version               # expect: 0
```

The diagnosis and model explanation are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`. Questions 1–3 are the gate's E1–E3: answer them in your own words in your evidence file too.

1. **OIDC instead of keys.** How does your `publish` job get permission to push to ECR without a stored key? Explain the token, `aud` and `sub` (and why your `sub` has numeric IDs), and why a pull request can't use the role.
2. **Terraform state.** What is `terraform.tfstate` for, why isn't it in Git, what is drift, and what would you do if the state file were lost but the resources still existed?
3. **Your pipeline, end to end.** From opening a pull request to an image in ECR: which jobs run when, what `needs` and the `publish` job's `if:` do, how pinning makes the build reproducible, and how to tell which code is in an image.
4. `ARG` vs `ENV` in a Dockerfile: which one is still there when the container runs? Why does the version need both?
5. Why does `aws ecr get-login-password | docker login … --password-stdin` beat `docker login -p <password>`?
6. Check P6 lists only Phase 1 resources. Why does it also check for Phase 0 resources and run an all-region loop?

## 9. Teardown

This module creates nothing that runs. What it leaves behind:

```bash
# Local leftovers (safe to repeat; no AWS session needed)
docker images --format '{{.Repository}}:{{.Tag}}' | grep 'dkr.ecr' | xargs -r docker rmi       # pulled ECR images
for r in $(grep -o '[0-9]\{12\}\.dkr\.ecr\.[a-z0-9-]*\.amazonaws\.com' ~/.docker/config.json 2>/dev/null | sort -u); do docker logout "$r"; done
docker rmi orders-api:debug-version orders-api:debug-version-local 2>/dev/null
cd ~ && rm -rf ~/adp-debug-version
```

**Confirm nothing is left:**

```bash
docker images --format '{{.Repository}}' | grep -c 'dkr.ecr'                       # expect: 0
grep -c 'dkr.ecr' ~/.docker/config.json 2>/dev/null || true                        # expect: 0 (no stored ECR login)
[ ! -e ~/adp-debug-version ] && echo removed                                       # expect: removed
git -C ~/aws-devops-platform branch -a --list '*version-in-image' '*phase-1-gate'  # expect: no output
git -C ~/aws-devops-platform ls-remote --heads origin feature/version-in-image docs/phase-1-gate   # expect: no output
```

**Kept on purpose:** the local image `orders-api:local` (rebuilt in Lab 1; no cost), everything in `aws-devops-platform` (the code, `ci.yml`, `infra/bootstrap` with its local state, `docs/`, the README), and in AWS the ECR repository with its images, the OIDC provider and the `gha-deploy` role: Phase 2 builds on them, and only the images cost anything (a few cents a month, capped by the lifecycle policy). To remove everything Phase 1 created, use **1.5's section 9** (it covers the role, the provider, the images and the repository, in the safe order).

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-12-13. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** `us-east-1`.
- **Versions:** Terraform 1.17.2 · AWS CLI 2.33.14 · Docker Engine 29.1.3 (`docker.io` 29.1.3-0ubuntu3~24.04.2) · base image `python:3.12.16-slim` · actions as in 1.5.
- **Notes (author dry run, not a verification):** with Docker 29.1.3 (legacy builder): an image built with `ARG` + `ENV` and `--build-arg APP_VERSION=sha-0123456789ab` answered `{"version":"sha-0123456789ab"}` at `/version` and listed `APP_VERSION` in `Config.Env`; with `ARG` only it answered `{"version":"local"}` and listed nothing; a plain local build echoed `local`. The debugging lab's `break.sh` produced the `local` symptom from a copy of the reference repo. The updated `ci.yml` parses as YAML. **Not run:** any GitHub Actions run, the ECR login and pull, the gate's P1–P6 against a real account, macOS, and a run by a human.
