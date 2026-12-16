# Solution · 3.1 self-check

> Not linked from the module.

1. `aws s3 ls "s3://tfstate-<acct>-us-east-1/envs/" --recursive` → `envs/dev/terraform.tfstate` and `envs/staging/terraform.tfstate`. Same key → both directories think they own the same resources: a staging apply would "correct" dev's resources to staging's values, and a staging destroy would delete dev.
2. `.terraform/` caches the backend configuration. With dev's cache and staging's new key in `versions.tf`, `init` detects a backend change and offers to **copy existing state to the new backend** — i.e. dev's state into the staging key.
3. The `digest_of_env` comparison in Lab 3 (ECS task `imageDigest` vs `aws ecr describe-images … imageDigest`). Immutable tags (2.5) stop a tag being re-pointed *today*, but the digest is the bits themselves: it stays true if someone switches the repository back to mutable (2.5's debugging lab), and it's what the running task actually reports.
4. Reason: the env is explicit in the path and backend key, so you can't apply to the wrong env by forgetting `terraform workspace select`; also allows different backends/credentials per env (HashiCorp workspace docs). Cost: small duplicated `envs/<env>/*.tf` that must be kept identical (Lab 2's `diff` check).
5. The `terraform.yml` plan matrix (Lab 4) plans **prod** (and dev, staging) on every PR that touches `infra/**`, including module-only changes, with the read-only `gha-plan` role, now allowed to read prod's state.
6. A `moved` block is code: it's reviewed, and applies to *every* state that uses the module (dev, staging, prod) on their next plan/apply. `state mv` is a manual, one-state, unrecorded operation.
7. Exit `2` = changes pending in dev. A staging-only change shouldn't do that → something shared changed: look first at `git diff` under `infra/modules/` (or a shared file), then at the dev plan's resource list.
8. Dev's image is set by CI on every merge (`deploy.yml`, `-var image_tag=…`); a committed `release.auto.tfvars` in dev would go stale, and the next hand `apply` would quietly roll dev back to it. `tf_plan.sh` always passed `-var image_tag=<running tag>`, and `-var` beats any `.tfvars` file, so a PR changing staging's `release.auto.tfvars` planned as "No changes": the promotion was invisible to reviewers. Now an env with a promotion file is planned with that file.
