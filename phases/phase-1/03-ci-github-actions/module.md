---
phase: "phase-1"
moduleId: "1.3"
title: "Continuous integration with GitHub Actions"
goal: "Make every pull request run the tests and build and smoke-test the image on GitHub Actions, and fix a failing pipeline from its logs."
timeEstimate: "4-5.5h"
costEstimate: "$0"
costAssumptions: "Region none (no AWS); GitHub Free, 2,000 included Actions minutes/month for private repos (github.com/pricing, checked 2026-12-12), about 8 runs ≈ 15-25 minutes used; public repos free; skip teardown $0/day"
lastVerified: null
prerequisites: ["1.2"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "actions/checkout": "v7"
  "actions/setup-python": "v7"
  "runner": "ubuntu-24.04"
  "python": "3.12.16"
---

# Phase 1 · Module 1.3 — Continuous integration with GitHub Actions

## 1. Goal

Make every pull request run the tests and build and smoke-test the image on GitHub Actions, and fix a failing pipeline from its logs.

## 2. Prerequisites

- **Modules:** [1.2 Containers: Dockerfile and Compose](../02-containers/module.md) (the `Dockerfile`), on top of [1.1 The app: build and test locally](../01-app-local/module.md) (the tests and the two requirements files, all merged to `main` of `aws-devops-platform`). Also used directly: [0.3 Git & GitHub workflows](../../phase-0/03-git-github/module.md) (branches and pull requests) and [0.4 Python for ops](../../phase-0/04-python-ops/module.md) (exit codes: 0 means success).
- **Tools installed:** `git` with the `aws-devops-platform` SSH key (1.1). A web browser for GitHub. Docker isn't needed on your computer for this module: GitHub's machines build the image.
- **Access:** your GitHub account. No AWS in this module.
- Update the course clone for the lab files: `git -C ~/aws-devops-course pull`.

## 3. Time estimate

**4–5.5 hours.** Much of it is waiting for runs to finish (2–4 minutes each) and reading their logs.

| Lab | Time |
|---|---|
| 1 — The first workflow: tests on every pull request | 1–1.5 h |
| 2 — A red build, and fixing it from the log | 0.5–1 h |
| 3 — The image job: build, smoke test, `needs`, and green on `main` | 1–1.5 h |
| Debugging lab | 1 h |
| Reading the concepts | 0.5 h |

## 4. Cost estimate

**USD 0.** The runs use GitHub's own machines, within the free plan's allowance.

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| GitHub Actions minutes, private repo, standard Linux runner | no (only while a job runs) | included in GitHub Free: **2,000 minutes per month** for private repos (https://github.com/pricing: "Free … 2,000 minutes/month · Free for public repositories"; the billing docs give the same allowance as USD 12 of included compute at USD 0.006 per Linux minute; both checked 2026-12-12). Each job is rounded up to a whole minute | about 8 runs: Lab 1: 1, Lab 2: 2, Lab 3: 2 (two jobs each), debugging lab: 2–3 → about 15–25 minutes | USD 0 |
| Actions cache (pip downloads) | no | free within the per-repo cache limit | a few MB | USD 0 |
| GitHub private repo and pull requests | no | free personal plan (checked 2026-11-18: https://github.com/pricing) | 2 PRs | USD 0 |

- **Pricing assumptions:** Region: none (no AWS resources). GitHub Free, with the allowance above (checked 2026-12-12).
- **If you used up the included minutes:** with **no payment method** on your GitHub account, usage is simply blocked until next month: new runs don't start, so the PR shows no new check. If you **have** a payment method saved, extra minutes can be billed, limited only by any **budget** you set. This module uses about 1% of the allowance, so it won't happen here; if you have a card on GitHub, setting a budget is a good habit. Sources: https://docs.github.com/en/billing/concepts/product-billing/github-actions and https://docs.github.com/en/billing/how-tos/set-up-budgets
- **Total if you follow the teardown steps:** USD 0.
- **If you skip teardown: USD 0/day.** A workflow that isn't running uses no minutes; teardown only closes the debugging lab's pull request and branch.

## 5. Concepts

> Each concept is short and used straight away in a lab.

### Continuous integration: why

- **Problem it solves:** in 1.1 you proved, once, that a fresh clone passes the tests. That proof is already out of date the moment someone changes a file. People forget to run the tests, or run them on a laptop whose venv has drifted (1.1's debugging lab), and broken code gets merged.
- **How it works:** **continuous integration (CI)** means a machine runs the same checks on **every** change, automatically, *before* it's merged: a fresh checkout, a fresh install from your pinned files, the tests, the image build. The result appears on the pull request as a green tick or a red cross. It's 1.1 Lab 5's fresh-clone proof, done for you every time, on a computer that has never seen your venv.
- **Applied in:** all labs.

### GitHub Actions: workflow, event, job, step, runner

- **Problem it solves:** you need somewhere to run those checks, and a way to say *when* and *what*.
- **How it works:** GitHub Actions is GitHub's built-in CI service. Five words, then one picture:
  - a **workflow** is a YAML file (1.2) in `.github/workflows/` in your repo. Committing it is what turns it on;
  - an **event** is what starts it: `pull_request` (a PR is opened or updated) or `push` (commits arrive on a branch). For a pull request, the branch it merges *into* is its **base** branch (here, `main`);
  - a **job** is a group of steps that runs on one fresh machine. Jobs run **at the same time** unless one says `needs: <other job>`;
  - a **step** is one command (`run:`) or one ready-made **action** (`uses:`), a published, reusable step such as "check out the repo";
  - a **runner** is the machine a job runs on. `runs-on: ubuntu-24.04` asks for a GitHub-hosted Linux machine, created fresh for the job and thrown away after it.

  ```text
  pull_request (event)
   └─ workflow "CI"  (.github/workflows/ci.yml)
       ├─ job "test"   on a fresh ubuntu-24.04 runner:  checkout → set up Python 3.12.16 → pip install → pytest
       └─ job "image"  needs: test → on another fresh runner:  checkout → docker build → run it → curl /health
  ```

  If any step exits with a non-zero code (0.4), the step fails, its job fails, and the jobs that `need` it don't run. The pull request shows a red cross.
- **Applied in:** Labs 1 and 3.
- **Source:** https://docs.github.com/en/actions/get-started/understand-github-actions

### Pinning, again: actions, runner, Python

- **Problem it solves:** the same course rule as everywhere else (0.1): a pipeline that floats is a pipeline that breaks on its own one day, with no change of yours to blame.
- **How it works:** three things are pinned in this workflow:
  - **actions by version:** `actions/checkout@v7`, never `@main`. `@v7` gets the publisher's fixes but never jumps to v8, a new **major version** that may change how the action works. (Pinning to an exact commit is stricter still. You don't need that yet.)
  - **the runner image:** `ubuntu-24.04`, not `ubuntu-latest`, which GitHub moves to newer Ubuntu releases over time.
  - **Python:** `python-version: "3.12.16"`, the exact version in your Docker base image (1.2). Always quote versions: unquoted, YAML reads `3.10` as the number 3.1. `3.12.16` would survive, but the habit protects you the day it wouldn't.
- **Applied in:** Lab 1.
- **Source:** https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax

### Least privilege for the pipeline: `permissions`

- **Problem it solves:** every run gets **`GITHUB_TOKEN`**: a temporary password that lets the workflow act on your repo. It expires when the job ends, like a role's credentials in 0.5. If a step runs bad code (say, a malicious package that `pip` installed), that code can do whatever the token allows.
- **How it works:** `permissions: contents: read` at the top of the workflow means the token can only read the repo. The checks need nothing more. This is **least privilege**: give a job only the access it needs, the same idea as the narrow IAM policies in 0.5.
- **Applied in:** Lab 1.
- **Source:** https://docs.github.com/en/actions/tutorials/authenticate-with-github_token

### What a check can and can't stop

- **Problem it solves:** a red cross is information, not a lock. Someone can still click **Merge**.
- **How it works:** GitHub can make a check **required**: a required check must be green before the **Merge** button works. You set that up with a **ruleset** (or the older branch protection rules). On GitHub Free, rulesets work only on **public** repos; private repos need a paid plan. Your repo is private, so in this module the check informs and the rule is yours to keep: **never merge a red pull request**. (Your repo holds no secrets, so making it public is a reasonable choice if you want GitHub to enforce the rule. That's up to you; this module doesn't need it.)
- **Applied in:** Labs 2 and 3.
- **Source:** https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/about-rulesets ("Rulesets are available in public repositories with GitHub Free …, and in public and private repositories with GitHub Pro, GitHub Team, and GitHub Enterprise Cloud.")

## 6. Labs

> **Region:** none. Nothing in this module touches AWS.
>
> **Where:** `~/aws-devops-platform`. Lab 1 and the debugging lab start from an up-to-date `main`; Labs 2 and 3 continue on Lab 1's branch, `feature/ci` (each lab's first command says so).
>
> **GitHub screens** (UI as of 2026-12-12, written from GitHub's docs and not click-checked; names may differ slightly): a pull request has a **Checks** tab, and a summary box near the bottom of its **Conversation** tab listing each check with a tick, a cross or a spinner. Your repo's **Actions** tab lists every run; click a run, then a job, then a step to see its log.
>
> **Reference solution:** `~/aws-devops-course/phases/phase-1/03-ci-github-actions/solutions/aws-devops-platform/.github/workflows/ci.yml`.

### Lab 1 — The first workflow: tests on every pull request

- **Region:** none.
- **Task:** write a workflow that runs the tests, push it on a branch, open a pull request and watch the check run.

```bash
cd ~/aws-devops-platform && git switch main && git pull
git switch -c feature/ci
mkdir -p .github/workflows
```

Create `.github/workflows/ci.yml`:

```yaml
# CI: on every pull request (and every push to main), prove the code still works.
name: CI

on:
  pull_request:
  push:
    branches: [main]

# The token this workflow gets may only read the repo. Nothing here needs more.
permissions:
  contents: read

# A newer push to the same branch cancels the run that's still going for the old one.
concurrency:
  group: ci-${{ github.ref }}
  cancel-in-progress: true

jobs:
  test:
    runs-on: ubuntu-24.04
    timeout-minutes: 10
    steps:
      - uses: actions/checkout@v7
      - uses: actions/setup-python@v7
        with:
          python-version: "3.12.16"
          cache: pip
          cache-dependency-path: |
            app/requirements.txt
            requirements-dev.txt
      - name: Install pinned dependencies
        run: pip install -r requirements-dev.txt
      - name: Run the tests
        run: python -m pytest -v
```

Reading it:
- `on:` lists the events. `pull_request:` with nothing under it means "any pull request". `push:` limited to `branches: [main]` means "commits arriving on `main`" (after a merge), so `main` gets a tick or cross of its own.
- `${{ … }}` is an **expression**: GitHub replaces it with a value before the job starts. `github.ref` becomes the branch being built (for a pull request, a name GitHub gives that PR, like `refs/pull/1/merge`). Runs with the same `group` name form a **concurrency group**, and only one runs at a time; with `cancel-in-progress`, a new push cancels the older run, so you don't spend minutes testing code you've already replaced.
- Under `jobs:`, `test` is a name you chose. `timeout-minutes: 10` stops a stuck job instead of letting it burn minutes for hours (the default limit is 6 hours).
- `actions/checkout` puts your repo's files on the runner (a fresh runner has none). `actions/setup-python` installs Python 3.12.16; `cache: pip` keeps pip's downloads between runs, keyed on your two requirements files, so later runs install faster.
- `- name:` gives a step a readable title in the log; `run:` is the shell command, exactly as you'd type it in 1.1.

Commit, push, and open a pull request (as in 1.1 Lab 5):

```bash
git add .github/workflows/ci.yml
git commit -m "CI: run the tests on every pull request"
git push -u origin feature/ci
```

On GitHub: **Compare & pull request** → **Create pull request**. Don't merge yet. Then:
1. On the PR's **Conversation** tab, near the bottom, find the check **CI / test** with a spinner (it appears within a few seconds).
2. Click **Details** to watch its steps run.
3. When it's done, open the **Run the tests** step and find pytest's line ending in `passed`.
4. Open **Set up job** (the first step) and find `ubuntu-24.04`: it names the runner image and its version.

- **Expected result:** after 1–2 minutes the check turns into a green tick. The **Run the tests** log ends with `9 passed`. The **Install pinned dependencies** log shows pip installing exactly the versions in your files (for example `fastapi==0.168.0`). **Set up job** mentions `ubuntu-24.04`.
- **Verification command:** in the browser (UI as of 2026-12-12): the PR shows **CI / test** with a green tick. And locally, the workflow file is committed and pushed:

```bash
git ls-files .github/workflows/ci.yml                                         # expect: .github/workflows/ci.yml
[ "$(git rev-parse HEAD)" = "$(git ls-remote origin refs/heads/feature/ci | cut -f1)" ] && echo "pushed"   # expect: pushed
```

- **Teardown command:** none yet: the pull request stays open for Labs 2 and 3.
- **Cost note:** about 1–2 minutes of the free allowance per run.

### Lab 2 — A red build, and fixing it from the log

- **Region:** none.
- **Task:** break the app on purpose, watch CI catch it, find the cause *from the log alone*, and fix it with a new commit.

```bash
cd ~/aws-devops-platform && git switch feature/ci
sed -i 's/return {"status": "ok"}/return {"status": "OK"}/' app/main.py
#   macOS: sed -i '' 's/return {"status": "ok"}/return {"status": "OK"}/' app/main.py
git diff                                                   # one line changed: the return line in health()
git commit -am "Make the health status uppercase"
git push
```

Pretend you didn't make this change and someone else did: you only have the pull request. A red cross here is good news: CI caught the bug before it reached `main`.

1. On the PR, the check turns into a **red cross**. Open it, then the failed step (**Run the tests**, marked with a cross).
2. Read the log **from the bottom up** (1.1 Lab 3): the last lines name the failing test; just above, `assert` shows the two values that differed.
3. Fix it the way you'd fix a teammate's bad commit on a shared branch: with a new commit that undoes it (`git revert`, 0.3), not by rewriting history.

```bash
git revert --no-edit HEAD
git push
```

- **Expected result:** the first run fails in about a minute. The log ends with `FAILED tests/test_health_version.py::test_health_returns_ok` and `1 failed, 8 passed`; just above, `AssertionError` shows `{'status': 'OK'} == {'status': 'ok'}`. pytest exits with code 1, so the job, the workflow and the PR check are all red. The **Merge pull request** button now warns that checks failed, but still lets you merge (see the concepts). After the revert, a new run starts by itself and turns green.
- **Verification command:** in the browser: the PR's **Commits** tab lists your two commits, the first with a red cross, the revert with a green tick. Locally:

```bash
git log --oneline -3     # expect: 'Revert "Make the health status uppercase"', then that commit, then the CI commit
grep -c 'return {"status": "ok"}' app/main.py      # expect: 1
```

- **Teardown command:** none: the revert commit *is* the fix, and the PR continues in Lab 3.
- **Cost note:** about 1–2 minutes per run.

### Lab 3 — The image job: build, smoke test, `needs`, and green on `main`

- **Region:** none.
- **Task:** add a second job that builds the Docker image and checks that it actually starts and answers, but only after the tests pass. Then merge and see `main` get its own green tick.

```bash
cd ~/aws-devops-platform && git switch feature/ci && git pull
```

Add this job to the end of `.github/workflows/ci.yml`, indented to the same level as `test:` (two spaces):

```yaml
  image:
    needs: test
    runs-on: ubuntu-24.04
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@v7
      - name: Build the image
        run: docker build -t orders-api:ci .
      - name: Smoke test the image
        run: |
          docker run -d --name ci-smoke -p 8000:8000 -e APP_VERSION=ci orders-api:ci
          curl -fsS --retry 15 --retry-all-errors --retry-delay 1 http://127.0.0.1:8000/health
          curl -fsS http://127.0.0.1:8000/version
      - name: Show the container's log if anything failed
        if: failure()
        run: docker logs ci-smoke || true
```

Reading it:
- `needs: test`: this job waits for `test` and runs only if it passed. Building an image of code whose tests fail would only waste minutes.
- The runner already has Docker; `docker build` is exactly what you ran in 1.2.
- A **smoke test** is the quickest possible "does it even start?" check. `run: |` lets one step run several lines. `curl -f` makes curl exit non-zero on an HTTP error, so a broken `/health` fails the step. `--retry 15 --retry-all-errors --retry-delay 1` keeps trying for about 15 seconds while uvicorn starts (1.2).
- `if: failure()` runs that step only when an earlier step failed: then the container's own log is in the job log, where you need it.

```bash
git add .github/workflows/ci.yml
git commit -m "CI: build and smoke-test the image after the tests pass"
git push
```

Watch the PR: **CI / test** runs first; **CI / image** waits ("Waiting…" or queued) until it's done, then runs. In the **Actions** tab, the run's summary page draws the two jobs as boxes joined by a line: that's `needs`.

Also open the new run's setup-python step in `test` (it has no `name:`, so the log titles it **Run actions/setup-python@v7**): this time it reports the pip cache was **restored**, and **Install pinned dependencies** is faster than in Lab 1.

When both are green, **merge the pull request** with a plain merge commit (**Merge pull request** → **Confirm merge** → **Delete branch**; if the button offers *Squash* or *Rebase*, pick **Create a merge commit**, or the local `git branch -d` below will say "not fully merged"). The merge is a push to `main`, so CI runs once more, this time for `main`.

```bash
git switch main && git pull
git branch -d feature/ci && git fetch --prune
```

- **Expected result:** both checks green. The **Smoke test the image** log may show one or two `curl: (52) Empty reply from server` or `curl: (56) Recv failure: Connection reset by peer` lines while uvicorn starts (normal: those are the retries), then `{"status":"ok"}{"version":"ci"}` on one line (curl doesn't add a line break after each answer). After the merge, the repo's front page shows a green tick next to the latest commit on `main` (click it: **CI / test** and **CI / image**, both for the `push` event).
- **Verification command:** in the browser: the **Actions** tab lists a run for the `push` to `main` with both jobs green. Locally:

```bash
git ls-files .github/workflows/ci.yml                          # expect: .github/workflows/ci.yml (on main now)
grep -cE '^[[:space:]]+(test|image):$' .github/workflows/ci.yml         # expect: 2
git branch -a --list '*feature/ci'                             # expect: no output (deleted on both sides)
```

- **Teardown command:** none: the workflow stays on `main` and runs on every pull request from now on. That's the point.
- **Cost note:** about 3–4 minutes per run (two jobs).

## 7. Debugging lab

- **Region:** none.
- **Scenario:** a teammate "simplified" the CI workflow and opened a pull request. "CI is happy," they say, "no failures." Then a reviewer notices the PR doesn't show any checks at all.
- **How to create the broken state:**

```bash
cd ~/aws-devops-platform && git switch main && git pull
git switch -c debug/ci
cp ~/aws-devops-course/phases/phase-1/03-ci-github-actions/labs/debug-ci/ci.yml .github/workflows/ci.yml
git commit -am "Simplify CI"
git push -u origin debug/ci
```

  Open a pull request for `debug/ci` into `main` on GitHub. **Don't merge it**, whatever happens in this lab.
- **Symptom you will see:** the PR shows **no checks** (no tick, no cross, no spinner), and the **Actions** tab shows no new run for it.
- **Your task:** there are two problems; you'll only see the second once the first is fixed.
  1. Why does nothing run? Read the `on:` section of the teammate's file, and the docs for `pull_request` filters: https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request. (Which branch does `branches:` refer to for a pull request: the one you're merging *from*, or its **base**, the one you're merging *into*?)
  2. Fix it, commit, push. Now a run appears and fails. Find the failing step and the exact error in its log, and fix that too. (Check what files this repo really has. And if you get past that step, make sure the next one can run.)
  3. Write one sentence per problem: what was wrong, and how the log or the docs showed it.
- **Done when:** the PR's **Checks** tab shows **CI / test** with a green tick, using the teammate's workflow with your two fixes and nothing else changed. Locally:

```bash
git diff --stat main..debug/ci            # expect: only .github/workflows/ci.yml changed
git log --oneline main..debug/ci          # expect: "Simplify CI" plus your fix commit(s)
git diff ':/^Simplify CI' debug/ci        # expect: exactly your two fixes (the branch filter line and the install line)
```

  (`:/^Simplify CI` means "the newest commit whose message starts with *Simplify CI*": the teammate's commit, before your fixes.)

- **Teardown:** this branch must **not** be merged: `main` keeps the full workflow from Lab 3. On GitHub, **Close pull request** (don't merge), then **Delete branch**. Locally:

```bash
git switch main && git branch -D debug/ci && git fetch --prune
git branch -a --list '*debug/ci'                         # expect: no output
git diff --quiet origin/main -- .github/workflows/ci.yml && echo "main's workflow untouched"   # expect: main's workflow untouched
```

The diagnosis and model explanations are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. You ran the tests locally before pushing. What does CI add that your own run doesn't?
2. Name the five parts of a GitHub Actions setup (workflow, event, job, step, runner) and point to one example of each in your `ci.yml`.
3. Why `runs-on: ubuntu-24.04` instead of `ubuntu-latest`, and why `python-version: "3.12.16"` in quotes?
4. What does `permissions: contents: read` protect against? Give a concrete example.
5. The `test` job fails. What happens to the `image` job, and why is that the behaviour you want?
6. In a `pull_request` trigger, `branches: [main]` filters on which branch: the PR's source or its target?
7. Your PR has a red cross, but GitHub still lets you click **Merge**. Why, and what would stop it?
8. Why does the smoke test use `curl -f` with retries rather than a plain `curl`?

## 9. Teardown

Nothing in this module bills. Teardown only removes the debugging lab's leftovers; the workflow on `main` stays on purpose.

```bash
cd ~/aws-devops-platform && git switch main && git pull
git branch -D debug/ci feature/ci 2>/dev/null || true   # local branches, if any are left ("not found" is fine)
git fetch --prune
```

On GitHub (UI as of 2026-12-12): the **Pull requests** tab, filtered to open PRs (`is:open`), shows none from this module (close `debug/ci`'s without merging if it's still open, then delete its branch).

**Confirm nothing is left:**

```bash
git branch -a --list '*debug/ci' '*feature/ci'                               # expect: no output
git ls-remote --heads origin debug/ci feature/ci                             # expect: no output (gone on GitHub too)
git diff --quiet origin/main -- .github/workflows/ci.yml && grep -c 'needs: test' .github/workflows/ci.yml   # expect: 1 (main has the full workflow)
git status --short | wc -l                                                   # expect: 0
```

**Kept on purpose:**
- `.github/workflows/ci.yml` on `main`. It runs on every pull request push and every merge to `main` from now on: about 3–4 minutes each, so the 2,000-minute allowance covers roughly 500 runs a month (and minutes are free if the repo is public).
- The closed pull requests (GitHub doesn't let you delete them; they cost nothing) and the workflow runs and logs (kept for a limited time, 90 days by default; they cost nothing here; you can delete runs from the **Actions** tab).
- The pip cache that `setup-python` stored. It expires by itself when unused, and you can delete caches under **Actions** → **Caches**.

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-12-12. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** none (no AWS).
- **Versions:** `actions/checkout@v7` (v7.0.1, the latest release on 2026-12-12; runs on Node 24) · `actions/setup-python@v7` (v7.1.0; inputs `python-version`, `cache`, `cache-dependency-path` checked in its `action.yml`) · runner `ubuntu-24.04` · Python 3.12.16 (listed for ubuntu-24.04 in `actions/python-versions`' manifest on 2026-12-12).
- **Notes (author dry run, not a verification):** the workflow can't run outside GitHub, so each step's commands were run locally instead: `pip install -r requirements-dev.txt` and `python -m pytest -v` inside `python:3.12.16-slim` (9 passed); `docker build` + the smoke-test commands on Docker 29.1.3 (passed after two retries while uvicorn started, which printed `(52)` and `(56)` lines); and the debugging lab's second-stage errors (`Could not open requirements file … 'requirements.txt'`, then, with only `app/requirements.txt`, `No module named pytest`). Both workflow files parse as YAML. Review pass (2026-12-12): a labs agent replayed every git step against a local bare repo and every job's commands in Docker, which found that Lab 2's first `sed` also changed the docstring (fixed: anchored on the `return` line) and that Lab 3 lacked a starting command; QA confirmed the 2,000-minute allowance on github.com/pricing and corrected the out-of-minutes behaviour. **Not run:** any GitHub Actions run, the pull-request screens, the GitHub "no checks" behaviour of the debugging lab's trigger, caching, macOS `sed -i ''`, and a run by a human.
