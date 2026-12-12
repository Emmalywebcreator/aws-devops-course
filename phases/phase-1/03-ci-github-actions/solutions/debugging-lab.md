# Solution · 1.3 debugging lab: "CI is happy" (because it never ran)

> Not linked from the module. Try it first.

The teammate's workflow has **two** problems. The first hides the second: as long as nothing runs, nothing can fail.

## Problem 1: no checks at all

```yaml
on:
  pull_request:
    branches: [master]
```

For the `pull_request` event, `branches:` filters on the pull request's **base** branch: the one it merges *into*. This PR merges into `main`, so the filter never matches and the workflow never starts. No run means no check on the PR, which is easy to misread as "nothing failed".

**How to find it:** the **Actions** tab has no run for the PR at all (not a failed one: none). When a workflow doesn't start, the cause is in `on:`, never in the steps. The events reference explains that for `pull_request`, the branch filters apply to the branch the pull request **targets** (its base): https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request

**Fix:** match the real base branch, or drop the filter so every PR is checked (what the course's `ci.yml` does):

```yaml
on:
  pull_request:
    branches: [main]
```

Commit and push; a run starts within seconds (for `pull_request`, GitHub runs the workflow as it is *in the pull request* (its merge commit), so your fix takes effect immediately).

## Problem 2: the run fails at the install step

```text
Run pip install -r requirements.txt
ERROR: Could not open requirements file: [Errno 2] No such file or directory: 'requirements.txt'
Error: Process completed with exit code 1.
```

This repo has no `requirements.txt` at the top: since 1.1 it has `app/requirements.txt` (to run) and `requirements-dev.txt` (to run *and* test). `ls` or `git ls-files '*requirements*'` shows it.

**The tempting half-fix:** `pip install -r app/requirements.txt`. The install then succeeds, and the next step fails instead:

```text
Run python -m pytest -v
/opt/hostedtoolcache/Python/3.12.16/x64/bin/python: No module named pytest
```

because pytest is only in the dev file (1.1). (The exact path in that line may differ.)

**Fix:**

```yaml
      - run: pip install -r requirements-dev.txt
```

Then the run is green: `9 passed`.

## Model explanation (one sentence per problem)

1. The `pull_request` trigger was filtered to `branches: [master]`, which matches the PR's *target* branch, and this PR targets `main`, so the workflow never started (no run in the Actions tab; the events docs define the filter); changing it to `main` made it run.
2. The install step pointed at `requirements.txt`, which doesn't exist in this repo (`Could not open requirements file` in the step's log); installing `requirements-dev.txt` (the file with the app's packages *and* pytest) made the tests run and pass.

## Why the teammate thought it worked

"No failures" and "passed" look the same if you only look for red. A check that never ran is the most dangerous kind: it protects nothing and shows nothing. Look for the green tick, not for the absence of red.
