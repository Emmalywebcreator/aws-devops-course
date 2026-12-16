---
phase: "phase-3"
moduleId: "3.1"
title: "Multi-environment Terraform"
goal: "Run `dev` and `staging` from the same Terraform modules with fully separate state, promote one exact image from dev to staging, and keep `prod` as a reviewed plan — then prove a change to one environment can't silently hit another."
timeEstimate: "6-8h"
costEstimate: "<$1"
costAssumptions: "us-east-1, on-demand, no free tier; per env ≈ USD 0.055/h (Phase 2 contract §6, author's figures 2026-11-17, not yet checked) plus monitoring USD 3.50/month (dashboard + 5 alarm metrics); dev ≤ 7 h, staging ≤ 5 h; green task ≈ USD 0.005 per blue/green deployment × ≈ 4; GitHub Free Actions minutes; if you skip teardown ≈ $2.87/day"
lastVerified: null
prerequisites: ["0.6", "2.9"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "terraform": "1.17.2"
  "hashicorp/aws": "6.75.0"
  "aws-cli": "2.34.49"
  "runner": "ubuntu-24.04"
  "actions/checkout": "v7"
  "aws-actions/configure-aws-credentials": "v6"
  "hashicorp/setup-terraform": "v4"
---

# Phase 3 · Module 3.1 — Multi-environment Terraform

## 1. Goal

Run `dev` and `staging` from the same Terraform modules with fully separate state, promote one exact image from dev to staging, and keep `prod` as a reviewed plan — then prove a change to one environment can't silently hit another.

## 2. Prerequisites

- **Gates:** [Phase 0 exit gate](../../../assessments/gate-rules.md#part-2-the-phase-0-exit-gate-module-06) passed **and the [Phase 2 gate](../../../assessments/phase-2-gate.md) passed**. Your repo matches [the Phase 2 exit contract](../../phase-2/CONTRACT.md); its §5 is the bring-up sequence this module uses for every environment.
- **You must already be able to** (Phase 2): bring dev up and approve its first deployment ([2.6](../../phase-2/06-blue-green-approval-rollback/module.md)), read a plan, run `tf_plan.sh` and the drift check ([2.4](../../phase-2/04-terraform-in-ci/module.md)), apply `infra/bootstrap` yourself, tear down with `teardown.sh` ([2.2](../../phase-2/02-terraform-for-real/module.md)).
- **Tools:** Terraform **1.17.2**, AWS CLI **2.34.49** (`approve.sh` needs it), Git.
- **Access:** your AWS admin profile (`p0-admin`, `aws login`); the repo secrets `AWS_DEPLOY_ROLE_ARN`, `AWS_PLAN_ROLE_ARN` and `ALERT_EMAIL` (Phase 2); the email inbox your alarms go to.

## 3. Time estimate

**6–8 hours**, best in one sitting: both envs are up for most of it.

| Part | Time |
|---|---|
| Lab 1 — Create `staging` from the same modules | 1–1.5 h (two bring-ups with approval ≈ 15 min each) |
| Lab 2 — Per-environment values, shared code | 45 min |
| Lab 3 — Promote one exact image from dev to staging | 1–1.5 h (a release to dev, then to staging) |
| Lab 4 — Prod as a plan in CI | 1–1.5 h |
| Incident lab | 45–60 min |
| Teardown and merge | 30 min |

## 4. Cost estimate

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| `dev` env (ALB + 1 Fargate task 0.25 vCPU/0.5 GB + 3 public IPv4) | **yes, every hour it's up** | ≈ USD 0.055/hour (Phase 2 contract §6) | ≤ 7 h | ≤ USD 0.39 |
| `staging` env (same shape) | **yes** | ≈ USD 0.055/hour | ≤ 5 h | ≤ USD 0.28 |
| Green task during blue/green deployments (Phase 2 contract §6) | yes, while both run | ≈ USD 0.005 per deployment | ≈ 4 (two bring-ups, the Lab 3 release, the Lab 3 promotion) | ≈ USD 0.02 |
| Monitoring per env (1 dashboard + 5 alarm metrics, Phase 2 contract §6) | **yes**, prorated by the hour | USD 3/month dashboard + USD 0.10/month per alarm metric; **free tier not assumed** | 2 envs, ≤ 7 h | ≈ USD 0.06 |
| `prod` env | — | **never applied** in this module (plan only) | 0 | USD 0 |
| S3 state + ECR storage (bootstrap, kept) | yes | ≈ USD 0.15–0.25/month (Phase 2 contract §2) | existing | ≈ USD 0.01 |
| GitHub Actions minutes | only while running | GitHub Free: 2,000 minutes/month for private repos | 2 PRs × (3 plan jobs + CI) + 2 Deploy runs ≈ 40–60 min | USD 0 |

- **Pricing assumptions:** Region `us-east-1`; on-demand; no free tier; per-env figure from the Phase 2 contract §6 (author's figures as of 2026-11-17), **not yet checked** against https://aws.amazon.com/fargate/pricing/, https://aws.amazon.com/elasticloadbalancing/pricing/, https://aws.amazon.com/vpc/pricing/, https://aws.amazon.com/cloudwatch/pricing/.
- **Total if you follow teardown:** under **USD 1** (≈ USD 0.75).
- **If you skip teardown: ≈ USD 2.87/day** (dev + staging: 2 × 0.055 × 24 = 2.64, plus 2 × USD 3.50/month monitoring ÷ 30 = 0.23). With the CloudWatch free tier covering dashboards and alarms: ≈ USD 2.64/day.

## 5. Concepts

### Why more than one environment

A change you've only tested on your laptop or in `dev` can still break production. A **staging** environment is a copy of production's *shape* where a release is proven first. **Production** is where real users are. The rule this module teaches: **every environment is built from the same code; only a few values differ** (size, count, name). If staging and prod drift apart in *code*, staging stops proving anything.

### Directory-per-environment (and why not workspaces here)

Terraform offers *workspaces* (one directory, many states) or *one directory per env* (`infra/envs/dev`, `infra/envs/staging`, `infra/envs/prod`), each with its own backend key.

- **This course uses directories:** the environment is visible in the path you type and in the PR diff, each has its own backend key, and there's no hidden "which workspace am I in?" state that lets you apply to the wrong env.
- **Trade-off:** a little duplication in each `envs/<env>/` — kept tiny because all real logic lives in `infra/modules/`, and dev's `main.tf` already uses `var.env` everywhere, so it can be copied unchanged.
- **Source:** https://developer.hashicorp.com/terraform/language/state/workspaces (HashiCorp notes workspaces are not suitable for strong separation between environments that need separate credentials/access controls).

### State isolation

Each env's state is a separate object in the bootstrap bucket: `envs/dev/terraform.tfstate`, `envs/staging/terraform.tfstate`, `envs/prod/terraform.tfstate`. The key is set in each env's `versions.tf` (`backend "s3"`, Phase 2). A `destroy` in one directory **can only touch resources in that state**. That's the blast-radius boundary.

### Promotion: the same artifact, not "the same code rebuilt"

Staging must run **the exact image** dev ran — same digest, not a rebuild. Dev keeps getting its image from CI (every merge to `main`, 2.3). Staging and prod record theirs in `infra/envs/<env>/release.auto.tfvars`: promoting is a pull request that copies dev's tag into staging's file, and a person applies it. ECR tags are `IMMUTABLE` (2.5), so a tag always means the same bits; the digest is still what you check.

### Prod as a plan

Running a third environment 24/7 costs money this course doesn't need to spend. Instead, CI plans prod on every infrastructure PR, with the read-only `gha-plan` role (2.4). You review what *would* happen to prod — that's the skill — without paying for it.

### Who may change which environment

Phase 2's CI roles are scoped to dev on purpose: `gha-deploy` may only roll out `orders-dev`, and `gha-plan` may only read dev's state. This module widens **only** `gha-plan` (read staging's and prod's state, take their locks). Staging is applied by a person after a reviewed promotion PR, so `gha-deploy` stays dev-only: CI can't change staging or prod.

### `moved` blocks

Renaming a resource or module in code changes its **address**. Without help, Terraform sees "old address gone, new address present" and plans **destroy + create** — on a load balancer, that's an outage and a new DNS name. A `moved { from = … to = … }` block tells Terraform it's the same object.
**Source:** https://developer.hashicorp.com/terraform/language/modules/develop/refactoring

---

## 6. Labs

> **Region for every lab:** `us-east-1`.
>
> **Every new terminal** (Phase 2's lines):
>
> ```bash
> cd ~/aws-devops-platform
> export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
> aws login --profile p0-admin          # if your session has expired
> eval "$(aws configure export-credentials --profile p0-admin --format env)"
> ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
> export TF_VAR_alert_email=you@example.com
> ```
>
> **Don't merge anything to `main` while you're bringing an env up or tearing one down,** except the Lab 3 release (Phase 2 contract §5).

### Lab 1 — Create `staging` from the same modules

- **Region:** `us-east-1`
- **Task:** bring dev up, then create `infra/envs/staging` from dev's files and bring it up on the image dev runs.

**1. Dev up,** exactly as your README's **Rebuild from scratch** says (Phase 2 contract §5):

```bash
git switch main && git pull && git switch -c phase3/multi-env
IMAGE_TAG="sha-$(git rev-parse HEAD | cut -c1-12)"
terraform -chdir=infra/envs/dev init -backend-config="bucket=tfstate-${ACCOUNT_ID}-us-east-1"
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"
./scripts/approve.sh dev continue          # repeat after a minute if it "isn't waiting for approval (yet?)"
./scripts/verify_deploy.sh dev "$IMAGE_TAG"
```

**2. Staging's files.** Copy only the configuration files, not the `.terraform/` directory, then change the two places that say `dev`: the state key in `versions.tf`, and the default of `var.env` in `variables.tf`.

```bash
mkdir -p infra/envs/staging
cp infra/envs/dev/*.tf infra/envs/dev/.terraform.lock.hcl infra/envs/staging/
sed -i 's#envs/dev/terraform.tfstate#envs/staging/terraform.tfstate#' infra/envs/staging/versions.tf
sed -i -E 's/^([[:space:]]*default[[:space:]]*=[[:space:]]*)"dev"/\1"staging"/' infra/envs/staging/variables.tf
sed -i 's/phase      = "2"/phase      = "3"/' infra/envs/staging/providers.tf      # staging is Phase 3 work (cost reports, 2.9)
grep -rn 'envs/dev\|"dev"' infra/envs/staging/      # expect: no output
grep -n 'key' infra/envs/staging/versions.tf         # expect: key = "envs/staging/terraform.tfstate"
grep -n 'phase' infra/envs/staging/providers.tf      # expect: phase      = "3"
```

`main.tf` needs no change: every module gets `env = var.env`. (Linux/WSL: macOS `sed` needs `sed -i ''`.) `providers.tf`'s default tags now say `phase = "3"`, so 2.9's cost-by-phase report counts staging as Phase 3 spending.

**Why not `cp -r`?** `infra/envs/dev/.terraform/` remembers dev's backend. Copy it, and `terraform init` in staging would offer to **migrate dev's state into staging** — two directories now "own" the same ALB.

**3. Staging up,** on the image dev runs:

```bash
terraform -chdir=infra/envs/staging init -backend-config="bucket=tfstate-${ACCOUNT_ID}-us-east-1"
DEV_TAG="$(terraform -chdir=infra/envs/dev output -raw image_tag)"; echo "Deploying '$DEV_TAG' to staging"   # a sha-… tag, not ''
terraform -chdir=infra/envs/staging apply -var "image_tag=$DEV_TAG"
./scripts/approve.sh staging continue
./scripts/verify_deploy.sh staging "$DEV_TAG"
```

AWS emails a **new** subscription confirmation, for `orders-staging-alerts`: click it, or staging's alarms reach nobody.

- **Expected result:** `Apply complete!` with resources named `orders-staging…` (cluster, ALB `orders-staging-alb`, target groups `orders-staging-tg` and `-tg-alt`, alarms, dashboard `orders-staging`); `verify: OK, <tag> is live`.
- **Verification command:**

```bash
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/" --recursive | grep -c 'terraform.tfstate$'
# expect: 2 (envs/dev/… and envs/staging/…)
curl -fsS "http://$(terraform -chdir=infra/envs/staging output -raw alb_dns_name)/health"; echo
# expect: {"status":"ok"}
./scripts/tf_plan.sh dev >/dev/null 2>&1; echo "dev plan exit: $?"
# expect: dev plan exit: 0   (creating staging changed nothing in dev)
```

- **Teardown command:** `./scripts/teardown.sh staging` (at module end — Lab 3 needs staging).
- **Cost note:** staging bills ≈ USD 0.055/hour plus its monitoring while up.

### Lab 2 — Per-environment values, shared code

- **Region:** `us-east-1`
- **Task:** put the values that may differ between envs in one small, committed file per env, so the `.tf` files are identical across envs apart from `env` and the state key.

**1. Two more variables.** Dev already has `desired_count` and `require_approval`. Add `cpu` and `memory` to **both** envs' `variables.tf`, with the module's defaults, so nothing changes yet:

```hcl
variable "cpu" {
  description = "Task CPU units (256 = 0.25 vCPU)."
  type        = number
  default     = 256
}

variable "memory" {
  description = "Task memory in MiB."
  type        = number
  default     = 512
}
```

and pass them in both `main.tf` files, inside `module "ecs_service"`: `cpu = var.cpu` and `memory = var.memory`.

**2. One values file per env:**

```bash
for e in dev staging; do
  cat > "infra/envs/$e/terraform.tfvars" <<'EOF'
# Values that may differ between environments. No secrets here: this file is committed.
# (alert_email stays in TF_VAR_alert_email / the ALERT_EMAIL secret.)
desired_count    = 1
cpu              = 256
memory           = 512
require_approval = true
EOF
done
```

`terraform.tfvars` is loaded automatically by every `plan` and `apply` in that directory. `infra/.gitignore` doesn't ignore it, which is what you want: it holds no secrets, and the values are part of the reviewed code.

**3. Prove the code is shared:**

```bash
terraform fmt -recursive infra                  # same layout everywhere, so diff compares content, not spacing
diff infra/envs/dev/main.tf infra/envs/staging/main.tf && echo "main.tf identical"
diff infra/envs/dev/variables.tf infra/envs/staging/variables.tf    # expect: only the env default differs
```

(`versions.tf` and `providers.tf` differ too, on purpose: the state key and the `phase` tag.)

- **Expected result:** `main.tf identical`; the second `diff` shows only `"dev"` vs `"staging"`; both plans show **no changes** (the values are the same as before).
- **Verification command:**

```bash
for e in dev staging; do ./scripts/tf_plan.sh "$e" >/dev/null 2>&1; echo "$e: $?"; done
# expect: dev: 0   staging: 0
```

Now set `desired_count = 2` in **staging's** `terraform.tfvars` only, and run the loop again: expect `dev: 0`, `staging: 2` (2 = changes pending). Revert it to `1`.

- **Teardown command:** none (code only). `git status` should show the new `terraform.tfvars` files, the two `variables.tf`/`main.tf` pairs, and `infra/envs/staging/`.
- **Cost note:** USD 0 (plans only).

### Lab 3 — Promote one exact image from dev to staging

- **Region:** `us-east-1`
- **Task:** release a new image to dev the Phase 2 way, then promote that exact image to staging through a file, and prove by digest that it's the same bits.

**1. Teach `tf_plan.sh` about promotion files.** Today it always plans with `-var image_tag=<the tag running now>`, and a `-var` beats any `.tfvars` file. A pull request that changes staging's `release.auto.tfvars` would then plan as "No changes", and nobody would review the promotion. Change the end of `scripts/tf_plan.sh` so an env with a promotion file is planned with that file:

```bash
# Staging and prod (3.1) record their image in release.auto.tfvars: plan THAT, so a promotion PR shows the change.
# Dev has no such file: plan with the tag running now, as before (2.4).
if [ -f "$DIR/release.auto.tfvars" ]; then
  echo "planning $ENV with $(grep image_tag "$DIR/release.auto.tfvars")"
  VARS=()
else
  TAG="$(terraform -chdir="$DIR" output -raw image_tag 2>/dev/null)" || TAG=""
  [ -n "$TAG" ] || TAG="sha-000000000000"
  echo "planning $ENV with image_tag=$TAG"
  VARS=(-var "image_tag=$TAG")
fi

terraform -chdir="$DIR" plan -input=false -no-color -lock-timeout=10m -detailed-exitcode "${VARS[@]}"
```

(These lines replace everything from the `TAG=` line to the end of the file. An empty `"${VARS[@]}"` under `set -u` needs bash 4.4 or newer: Ubuntu 24.04 and WSL have 5.2.)

**2. A new build on dev.** First commit your work so far, so switching branches can't carry it along: `git add -A infra scripts && git commit -m "Staging env, per-env values, tf_plan.sh reads promotion files"`. Then, in a second branch from `main`, merge a one-line change to `README.md` the Phase 2 way: pull request, CI green, merge, delete the branch. Dev is up, so its **Deploy** run rolls the merge's image out to dev and waits for you: `./scripts/approve.sh dev continue` (2.6). (The Deploy run applies **main's** code to dev, which doesn't have this branch's Lab 2 variables yet. That's harmless here: their values equal the defaults.)

```bash
git switch main && git pull
BUILD="sha-$(git rev-parse HEAD | cut -c1-12)"
./scripts/verify_deploy.sh dev "$BUILD"            # verify: OK, <BUILD> is live
git switch phase3/multi-env && git merge --no-edit main   # bring the README change into this branch
```

**3. Release it, then promote the release.** Staging and prod should run **releases**, not builds. ECR's lifecycle keeps only the 10 newest `sha-*` builds, but the 30 newest `v*` releases (2.5): a promoted `sha-*` tag would vanish after ten more merges, and prod's next apply would fail to pull it. So cut a release of the image dev runs, as in 2.5 (UI as of 2026-12-16): **Actions** → **Release** → **Run workflow** on `main`, version the next one after your last (for example `v1.1.0`).

```bash
NEW=v1.1.0                                        # yours: the version you just released
aws ecr describe-images --repository-name aws-devops-platform --image-ids imageTag="$NEW" \
  --query 'imageDetails[0].imageTags' --output text      # expect: both tags, <BUILD> and <NEW>: one image, no rebuild
echo "image_tag = \"$NEW\"" > infra/envs/staging/release.auto.tfvars
./scripts/tf_plan.sh staging | grep -E 'image_tag|Plan:'     # the plan shows staging moving to $NEW
terraform -chdir=infra/envs/staging apply                    # no -var: release.auto.tfvars is loaded automatically
./scripts/approve.sh staging continue
./scripts/verify_deploy.sh staging "$NEW"
git add infra/envs && git commit -m "Promote $NEW to staging"
```

`*.auto.tfvars` files are loaded automatically. Dev keeps **no** such file: its image is set by CI on every merge, and a forgotten file there would roll dev back the next time someone applied it by hand.

- **Expected result:** staging's plan replaces the task definition and updates the service (nothing else); after approval, staging's `/version` returns `<BUILD>`, the same as dev's: a release is a second name for a build, and an image reports the build it is (2.5).
- **Verification command:** prove the **digests** match, not just the tags:

```bash
digest_of_env () {
  local task; task="$(aws ecs list-tasks --cluster "orders-$1" --service-name orders-api --query 'taskArns[0]' --output text)"
  aws ecs describe-tasks --cluster "orders-$1" --tasks "$task" --query 'tasks[0].containers[0].imageDigest' --output text
}
echo "dev:     $(digest_of_env dev)"
echo "staging: $(digest_of_env staging)"
aws ecr describe-images --repository-name aws-devops-platform --image-ids imageTag="$NEW" \
  --query 'imageDetails[0].imageDigest' --output text
# expect: three identical sha256:… values
./scripts/tf_plan.sh staging >/dev/null 2>&1; echo "staging plan exit: $?"   # expect: 0 (the file and AWS agree)
```

- **Teardown command:** none until module teardown.
- **Cost note:** two blue/green deployments ≈ USD 0.01; a PR, a Deploy run and a Release run of Actions minutes.

### Lab 4 — Prod as a plan in CI

- **Region:** `us-east-1`
- **Task:** create `infra/envs/prod` (never applied), let the read-only `gha-plan` role read all three envs' state, and make every infrastructure PR plan all three.

**1. Prod's files,** as in Lab 1 step 2 but copied from staging, so they include Lab 2's variables and values file. Then prod's values and its image, which is staging's:

```bash
mkdir -p infra/envs/prod
cp infra/envs/staging/*.tf infra/envs/staging/.terraform.lock.hcl infra/envs/staging/terraform.tfvars infra/envs/prod/
sed -i 's#envs/staging/terraform.tfstate#envs/prod/terraform.tfstate#' infra/envs/prod/versions.tf
sed -i -E 's/^([[:space:]]*default[[:space:]]*=[[:space:]]*)"staging"/\1"prod"/' infra/envs/prod/variables.tf
cp infra/envs/staging/providers.tf infra/envs/prod/providers.tf                      # phase = "3", like staging
grep -rn 'envs/staging\|"staging"' infra/envs/prod/                                    # expect: no output
sed -i 's/^desired_count *= *1/desired_count    = 2/' infra/envs/prod/terraform.tfvars   # prod runs 2 tasks
cp infra/envs/staging/release.auto.tfvars infra/envs/prod/release.auto.tfvars
terraform -chdir=infra/envs/prod init -backend-config="bucket=tfstate-${ACCOUNT_ID}-us-east-1"
./scripts/tf_plan.sh prod | tail -3          # expect: Plan: <N> to add, 0 to change, 0 to destroy.
```

**Do not apply it.**

**2. `gha-plan` may read every env's state.** Phase 2 scoped it to dev (Phase 2 contract §2). In `infra/bootstrap/plan-role.tf`, replace the two dev-only statements (`DevStateRead` and `DevLock`) with these, which cover all three keys:

```hcl
  # Read each environment's state, but never write it: a plan doesn't change state (3.1: dev, staging, prod).
  statement {
    sid       = "EnvStateRead"
    actions   = ["s3:GetObject"]
    resources = [for env in ["dev", "staging", "prod"] : "${aws_s3_bucket.tfstate.arn}/envs/${env}/terraform.tfstate"]
  }
  # Take and release each environment's lock.
  statement {
    sid       = "EnvLocks"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = [for env in ["dev", "staging", "prod"] : "${aws_s3_bucket.tfstate.arn}/envs/${env}/terraform.tfstate.tflock"]
  }
```

The inline policy keeps its Phase 2 name, `plan-dev`: renaming it would delete and recreate it for no gain, but its statements now cover every env. CI never applies bootstrap; you do, from this clone (its state is the local file here, ADR 0005):

```bash
terraform -chdir=infra/bootstrap plan        # read it: only gha-plan's inline policy plan-dev changes, in place
terraform -chdir=infra/bootstrap apply
```

`gha-deploy` is **not** widened: staging is applied by a person, and CI can't touch staging or prod.

**3. Plan every env in CI.** In `.github/workflows/terraform.yml`:

- in the `static` job, validate every root: `for root in infra/bootstrap infra/envs/dev infra/envs/staging infra/envs/prod; do`;
- replace the `plan` job with this matrix (the steps are Phase 2's, with `dev` replaced by `${{ matrix.env }}`):

```yaml
  plan:
    needs: static
    if: github.event_name == 'pull_request'
    runs-on: ubuntu-24.04
    timeout-minutes: 20
    strategy:
      fail-fast: false
      matrix:
        env: [dev, staging, prod]
    env:
      TF_VAR_alert_email: ${{ secrets.ALERT_EMAIL }} # monitoring (2.8)
    steps:
      - uses: actions/checkout@v7
      - uses: hashicorp/setup-terraform@v4
        with:
          terraform_version: 1.17.2
          terraform_wrapper: false
      - name: Get temporary AWS credentials (OIDC, read-only role)
        uses: aws-actions/configure-aws-credentials@v6
        with:
          role-to-assume: ${{ secrets.AWS_PLAN_ROLE_ARN }}
          aws-region: us-east-1
      - name: Is ${{ matrix.env }} up?
        id: up
        run: ./scripts/env_is_up.sh ${{ matrix.env }} >> "$GITHUB_OUTPUT"
      - name: terraform plan (${{ matrix.env }})
        shell: bash
        env:
          ENV_NAME: ${{ matrix.env }}
          UP: ${{ steps.up.outputs.up }}
        run: |
          rc=0; ./scripts/tf_plan.sh "$ENV_NAME" > plan.txt 2>&1 || rc=$?
          cat plan.txt
          {
            echo "### terraform plan: $ENV_NAME"
            [ "$UP" = "true" ] || echo "$ENV_NAME is down, so this plan shows a full build. Read it for what your change adds."
            case "$rc" in
              0) echo "**No changes.**" ;;
              2) echo "**Changes:** read every line before approving." ;;
              *) echo "**The plan failed** (exit $rc): see the log." ;;
            esac
            echo '```text'; tail -c 60000 plan.txt; echo '```'
          } >> "$GITHUB_STEP_SUMMARY"
          [ "$rc" -eq 0 ] || [ "$rc" -eq 2 ]
```

- give the `drift` job the same `strategy` block, with `env: [dev, staging]` (prod is never up), and replace `dev` with `${{ matrix.env }}` in its steps' names, `env_is_up.sh` and `tf_plan.sh` calls.

**4. Push the branch and open a PR** (don't merge yet: dev and staging are up).

```bash
terraform fmt -recursive infra
git add infra .github && git commit -m "Staging and prod from the same modules; gha-plan reads every env; plan all envs on PRs"
git push -u origin phase3/multi-env
```

- **Expected result:** three `plan (…)` jobs. `dev` and `staging` summaries say **No changes.** (everything in the branch is already applied); `prod` says `prod is down, so this plan shows a full build` and `Plan: <N> to add, 0 to change, 0 to destroy.`
- **Verification command:** in the PR → **Checks** tab (UI as of 2026-12-16, not click-checked), all three `plan (…)` jobs are green and each summary shows its plan. Locally:

```bash
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/prod/"
# expect: no output (a plan never writes state)
terraform -chdir=infra/bootstrap plan -detailed-exitcode >/dev/null; echo "bootstrap plan exit: $?"
# expect: bootstrap plan exit: 0
```

- **Teardown command:** none — prod has nothing to destroy. The `gha-plan` change stays (free; later modules use it).
- **Cost note:** USD 0 on AWS; ≈ 15–20 GitHub Actions minutes.

## 7. Debugging lab (incident)

- **Scenario — the page you get:**

> 🔔 **#releases — 10:42** · *terraform / plan (staging)* on PR #31 "tidy ecs-service module": `Plan: … to add, … to change, … to destroy.` — and one of the destroys is the **load balancer**. Release freeze declared: the same module feeds prod. Nobody meant to touch the ALB. **You're on call — find out why, fix it so the plan is clean, and explain it in the incident note.**

- **How to create the broken state:** with dev and staging up, on a fresh branch from `phase3/multi-env`, run the script (don't read it first):

```bash
export COURSE=~/aws-devops-course                                # your clone of this course repo
git switch phase3/multi-env && git switch -c incident/3-1
bash "$COURSE/phases/phase-3/01-multi-env-terraform/labs/incident-alb-replace/break.sh" "$PWD"
./scripts/tf_plan.sh staging
```

- **Symptom you will see:** the staging plan shows the ALB (`aws_lb`) **destroyed and created**, its listeners replaced with it, and a summary with destroys in it (exact counts depend on your module).
- **Your task:** find the root cause using the plan output, `git diff phase3/multi-env`, and `terraform -chdir=infra/envs/staging state list`. Fix it **without** reverting the commit (the rename is wanted) and **without** `terraform state mv` by hand (the fix must travel to prod in code). Write a 3-line incident note: impact, root cause, fix.
- **Done when:**

```bash
./scripts/tf_plan.sh staging > /tmp/plan-3-1.txt 2>&1; echo "exit: $?"
# expect: exit: 0 — or exit 2 with a plan that shows only "has moved to" lines and 0 to destroy:
grep -E 'to destroy|has moved to' /tmp/plan-3-1.txt
# expect: "...has moved to..." and "0 to destroy"
```

- **Teardown:** `git switch phase3/multi-env && git branch -D incident/3-1` (the fix is learning; you don't need to keep the rename). Don't apply anything on the incident branch.

Diagnosis path: `solutions/incident.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. Show, with one command, that dev and staging have separate state objects. What would break if both pointed at the same key?
2. Why did Lab 1 forbid `cp -r infra/envs/dev infra/envs/staging`? What exactly would `terraform init` have offered to do?
3. Run the command that proves staging runs the *same bits* as dev. ECR tags are immutable here: why is the digest still the better proof?
4. Give one reason this course prefers directory-per-env over workspaces, and one cost of that choice.
5. A module change is merged and applied to dev. What in your CI guarantees you'll see its effect on prod before anyone applies prod?
6. What does a `moved` block do that `terraform state mv` doesn't, in a multi-env setup?
7. `tf_plan.sh dev` returned `2` after a staging-only change. What does that tell you, and where do you look first?
8. Why does dev have no `release.auto.tfvars`, and why did `tf_plan.sh` have to change before promotions could be reviewed?

## 9. Teardown

Tear both envs down **before** you merge the PR: the merge's Deploy run would otherwise roll out to dev.

```bash
./scripts/teardown.sh staging; echo "exit: $?"     # expect: … nothing tagged env=staging left …, exit: 0
./scripts/teardown.sh dev;     echo "exit: $?"     # expect: … nothing tagged env=dev left …, exit: 0
```

**Confirm nothing is left:**

```bash
for e in dev staging prod; do
  printf '%s: ' "$e"; ./scripts/env_is_up.sh "$e"
  python3 scripts/check_tags.py "$e" >/dev/null; echo "  check_tags exit: $?"
done
# expect: up=false and check_tags exit: 0 for each of dev, staging, prod
aws elbv2 describe-load-balancers --query 'LoadBalancers[?starts_with(LoadBalancerName, `orders-`)].LoadBalancerName' --output text
aws cloudwatch describe-alarms --alarm-name-prefix orders- --query 'MetricAlarms[].AlarmName' --output text
aws cloudwatch list-dashboards --dashboard-name-prefix orders- --query 'DashboardEntries[].DashboardName' --output text
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/" --recursive | grep -c tflock
# expect: no output from the first three; 0 from the last
```

Then merge the PR (merge commit, delete the branch; UI as of 2026-12-16). Dev is down, so its Deploy run only publishes. Later modules start from three env directories.

**Kept on purpose:** bootstrap (ECR, the OIDC roles with `gha-plan`'s wider read, the state bucket), per the Phase 2 contract; staging's empty state object (a few bytes).

## 10. Last verified

- **Date:** NOT YET VERIFIED — drafted 2026-11-17; rewritten 2026-12-16 against the finished Phase 2 (session 23).
- **Verified by:** —
- **Region:** `us-east-1`
- **Versions:** Terraform 1.17.2 · `hashicorp/aws` 6.75.0 (the lock file copied from dev) · AWS CLI 2.34.49 · runner `ubuntu-24.04` · `actions/checkout@v7` · `aws-actions/configure-aws-credentials@v6` · `hashicorp/setup-terraform@v4`
- **Notes:** the file names, variables, scripts and workflow jobs match the Phase 2 reference solutions (2.8). No command has been run against AWS or GitHub.
