# Self-check answers · 1.3 Continuous integration with GitHub Actions

> Not linked from the module.

**1. What CI adds.** It runs on **every** change, automatically, so nobody can forget; it starts from a **fresh machine and a fresh install** from the pinned files, so a drifted local venv can't hide a missing package (1.1's debugging lab); it runs the *same* steps for everyone; and it puts the result **on the pull request**, where the reviewer sees it before merging.

**2. The five parts in `ci.yml`.** **Workflow:** the file `.github/workflows/ci.yml` itself (`name: CI`). **Event:** `pull_request` and `push` under `on:`. **Job:** `test` and `image` under `jobs:`. **Step:** for example `- name: Run the tests` / `run: python -m pytest -v`, or `- uses: actions/checkout@v7` (a step that uses an action). **Runner:** `runs-on: ubuntu-24.04`, the fresh GitHub-hosted machine each job runs on.

**3. Pins.** `ubuntu-latest` is a label GitHub moves to newer Ubuntu releases over time, which can change installed tools and break a pipeline with no change of yours; `ubuntu-24.04` stays put. `"3.12.16"` matches the Docker base image exactly, so CI tests on the same Python the image runs. The quotes keep YAML from reading the version as a number (`3.10` would become `3.1`).

**4. `permissions: contents: read`.** It limits the automatic `GITHUB_TOKEN` to reading the repo. Example: if a compromised package installed by `pip install` ran code during the job, it could use the token, but only to read the repo, not to push commits to `main`, create releases or change pull requests.

**5. `test` fails.** The `image` job has `needs: test`, so it doesn't run at all (it's shown as skipped). That's what you want: there's no point spending minutes building and smoke-testing an image of code that already failed its tests, and the pull request is red either way.

**6. `branches:` in `pull_request`.** The **target** (base) branch: the one the PR merges into. That's why `branches: [master]` never matched a PR into `main` in the debugging lab.

**7. Red but mergeable.** A check reports; it doesn't block. Blocking needs a branch protection rule or ruleset that marks the check as **required**, and on GitHub Free those are only available for public repositories; this repo is private. So until then the rule is a habit: never merge on red. (Making the repo public, or a paid plan, would let GitHub enforce it.)

**8. `curl -f` with retries.** Plain `curl` exits 0 even when the server answers with an error status like 500, so a broken `/health` would still pass; `-f` makes it exit non-zero on HTTP errors, which fails the step. The retries are needed because uvicorn takes a second or two to start inside the container: without them, the first request often hits "connection reset" and fails a perfectly good image.
