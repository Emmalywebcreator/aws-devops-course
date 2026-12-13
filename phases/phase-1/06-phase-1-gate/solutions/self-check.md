# Self-check answers · 1.6 Phase 1 gate

> Not linked from the module. Questions 1–3 are the gate's E1–E3: the scoring rubric and model answers are in `solutions/assessments/phase-1-exit-gate-key.md`. The short versions below are for checking yourself; the gate wants your own words.

**1. OIDC instead of keys.** The job (with `id-token: write`) gets a short-lived token signed by GitHub, which names the repo and branch, and exchanges it with STS (`AssumeRoleWithWebIdentity`) for credentials that expire within an hour; no key is stored. The trust policy checks `aud = sts.amazonaws.com` and an exact `sub` for this repo on `main`; the `sub` has the owner's and repo's numeric IDs because repos created after 15 July 2026 use GitHub's immutable subject. A PR can't use the role: `publish` is skipped for PRs, and a PR's token subject ends `:pull_request`, which the trust policy refuses.

**2. Terraform state.** It maps each resource in the code to the real object and its last known settings, so `plan` can compare code, state and reality. Not in Git: it can contain secrets, and copies would disagree. Drift: a real change made outside Terraform; `plan` shows it, `apply` reverts it. Lost state with live resources: add `import` blocks (ID = repository name for both ECR resources), check the plan says only imports, apply, confirm no changes. Never delete the real resources to "fix" it.

**3. The pipeline.** On a PR: `test` (fresh Python 3.12.16, pinned install, pytest), then `image` (`needs: test`; build with `APP_VERSION=ci`, smoke test checks `/health` and `/version`); `publish` skipped by its `if:`. After the merge (a push to `main`): the same, then `publish` (`needs: image`) gets OIDC credentials and pushes `sha-<12>` with that tag inside the image. Reproducible: every package pinned with `==` (transitive too), exact base image tag, pinned actions and runner, provider lock file. Which code is in an image: its tag and its `/version` both say `sha-…`; `git show <sha>` shows the code.

**4. `ARG` vs `ENV`.** `ARG` exists only during the build; `ENV` is saved in the image and present every time a container runs. The version arrives at build time (from CI's `--build-arg`), so `ARG` receives it, and the running app reads an environment variable, so `ENV` must keep it.

**5. `--password-stdin`.** The password goes through a pipe, not the command line, so it doesn't appear in your shell history or in the process list (`ps`) where other users of the machine could see it. `docker login -p` even prints a warning about this.

**6. Why also check Phase 0 and all regions.** The gate is "the account is clean", not "this module is clean": a leftover from 0.5 or 0.6 (an instance, an Elastic IP, a NAT gateway) bills by the hour whatever phase you're in. The tag list only finds resources the course tagged, and only in `us-east-1`; the all-region loop catches anything running anywhere, tagged or not.
