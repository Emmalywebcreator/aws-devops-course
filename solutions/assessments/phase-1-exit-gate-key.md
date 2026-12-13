# Rubric · Phase 1 exit gate, Gate D written explanations

> Grading rubric for Gate D in `assessments/phase-1-gate.md`. **Not linked from course navigation.**
> Score each explanation 0 / 1 / 2. Pass = every explanation ≥ 1, total ≥ 5/6, and the README passes.
> Self-graders: quote the sentence that earns each point you award.

**General scoring:** **2** = hits every *required* point, correctly, in the learner's own words. **1** = hits at least half the required points and states nothing dangerously wrong. **0** = misses most points, **or** states anything in the "automatic 0" column.

---

## E1 — OIDC instead of keys (1.5)

| Required points | Automatic 0 if it says… |
|---|---|
| The job asks GitHub for a short-lived, signed **token** (needs `id-token: write`) and exchanges it with **STS** (`AssumeRoleWithWebIdentity`) for **temporary credentials** (≤ 1 hour); no AWS key is stored anywhere. | The role ARN (or the secret holding it) is a credential that grants access by itself. |
| The **trust policy** checks `aud = sts.amazonaws.com` (token meant for AWS) and an exact **`sub`** naming this repo and `main`. | The trust policy limits what the role can *do* (that's the permissions policy). |
| The `sub` has numeric owner and repo IDs because repos created after 15 July 2026 use GitHub's **immutable** subject, so a recreated or renamed repo with the same name can't match. | |
| A **pull request** can't use it: the `publish` job is skipped for PRs, and a PR's token subject ends `:pull_request`, which the trust policy doesn't accept. | "PRs are safe because the job is skipped" as the *only* reason. |

**Model answer (2/2):**
> My workflow never holds an AWS key. When the publish job runs, it has `id-token: write`, so it can ask GitHub for an OIDC token: a short-lived message signed by GitHub that says which repo, branch and workflow is running. The configure-aws-credentials action sends that token to STS with AssumeRoleWithWebIdentity and asks for the gha-deploy role. AWS checks GitHub's signature through the OIDC provider, then checks the role's trust policy: the audience must be sts.amazonaws.com, and the subject must exactly equal repo:me@12345678/aws-devops-platform@987654321:ref:refs/heads/main. The numbers are my account's and repo's IDs: my repo is new, so GitHub uses the immutable format, and someone who recreated a repo with my repo's name couldn't match it. If both match, STS returns credentials that expire within an hour, and the permissions policy only lets them push to my one repository. A pull request can't use the role: the publish job only runs on pushes to main, and even if a PR asked for a token, its subject would end in :pull_request, so the trust policy would refuse it.

Sources: https://docs.github.com/en/actions/reference/security/oidc · https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles_providers_oidc.html

## E2 — Terraform state (1.4)

| Required points | Automatic 0 if it says… |
|---|---|
| State maps each resource in the code to the real object (its ID) and records its last known settings; `plan` compares code, state and the real resources. | State *is* the infrastructure, or deleting state deletes the resources. |
| It isn't in Git: it can contain secrets, and copies on different machines would disagree. | "It's in .gitignore because it's too big." |
| **Drift** = a real resource changed outside Terraform; `plan` shows it as a change back to the code, `apply` reverts it. | |
| Lost state with existing resources: `plan` would try to create them (and `apply` would fail with "already exists"); fix with **`import`** blocks (or `terraform import`) so state points at the existing objects, then a plan with no changes. Don't delete or recreate the real resources. | Fix lost state by deleting the real resources and applying again. |

**Model answer (2/2):**
> terraform.tfstate is Terraform's memory: it records that aws_ecr_repository.app in my files is the real repository aws-devops-platform, and what its settings were last time. On every plan, Terraform reads my .tf files, the state, and the current settings from AWS, and shows the difference. It's not in Git because state can hold secrets in plain text for some resources, and if every clone had its own copy they'd drift apart. Drift is when the real resource is changed outside Terraform: when someone turned off scan-on-push with the CLI, plan showed "scan_on_push = false -> true" and apply put it back. If I lost the state file but the repository still existed, plan would say "2 to add", and apply would fail with RepositoryAlreadyExistsException. I'd add import blocks for the repository and the lifecycle policy, with the repository name as the ID, check the plan says "2 to import, 0 to add", apply, and confirm the next plan shows no changes. I'd never delete the real repository to make Terraform happy: its images would go with it.

Sources: https://developer.hashicorp.com/terraform/language/state · https://developer.hashicorp.com/terraform/language/import

## E3 — The pipeline, end to end (1.1–1.3, 1.5)

| Required points | Automatic 0 if it says… |
|---|---|
| On a **pull request**: `test` (fresh Python 3.12.16, pinned install, pytest) and `image` (`needs: test`; build + smoke test) run; `publish` is **skipped**. | Images are pushed for every pull request. |
| After the **merge** (a push to `main`): the same jobs run, then `publish` (`needs: image`, `if:` push to main) gets OIDC credentials and pushes the image. | |
| Reproducibility: every Python package pinned with `==` (incl. transitive) in the two requirements files, the exact base image tag, pinned actions and runner image, and the Terraform lock file mean CI installs the same versions every time. | "Pinning isn't needed because CI starts fresh." |
| Traceability: the image tag is `sha-<first 12 of the commit>` and `/version` reports it, so `git show <sha>` shows the exact code inside any image. | |

**Model answer (2/2):**
> When I open a pull request, CI starts two jobs in order. test gets a fresh ubuntu-24.04 runner, installs Python 3.12.16 and exactly the packages pinned in requirements-dev.txt, and runs pytest. image needs test, so it only runs if the tests pass: it builds the Docker image from the pinned python:3.12.16-slim base with APP_VERSION=ci, and smoke-tests /health and that /version says ci. publish is skipped, because its if: only allows pushes to main. When I merge, the merge is a push to main, so all three run: after test and image pass, publish uses OIDC to get temporary AWS credentials, builds the image with the commit passed in as APP_VERSION, and pushes it as sha- plus the first 12 characters of the commit. The build is reproducible because nothing floats: every Python package, including the ones FastAPI pulls in, is pinned with ==, the base image and actions are pinned, and Terraform's provider version is in the lock file. To know what's inside any image, I read its tag or call /version, which returns the same sha-…, and run git show on that commit.

## README checklist (pass/fail)

- [ ] What the service is (one paragraph) and its four endpoints.
- [ ] How to run and test it locally (venv + `pip install -r requirements-dev.txt` + pytest + uvicorn; and/or `docker compose up`).
- [ ] What CI does on a pull request and on `main`.
- [ ] How images are published and tagged (`sha-<12>`, via OIDC, no keys) and how to check which version is running (`/version`).
- [ ] What it costs to keep (empty-ish ECR repository: cents per month, capped by the lifecycle policy; IAM free) and how to tear it down (1.5 section 9).
- [ ] What's not built yet (nothing runs in AWS; only images are stored).

*Status: drafted 2026-12-13 for the Phase 1 gate.*
