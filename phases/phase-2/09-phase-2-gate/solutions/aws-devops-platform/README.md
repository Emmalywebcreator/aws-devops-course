# aws-devops-platform

`orders-api`: a small FastAPI service that stores orders in memory, deployed to AWS ECS on Fargate behind a load balancer, with Terraform, GitHub Actions, blue/green releases with a person's approval, and alarms that email a person.

<!-- Reference README for module 2.9 (after Lab 6). Read it AFTER your own clean-room rebuild, not before.
     Yours will differ in wording and detail; what matters is that a stranger could follow it. -->

| Endpoint | Answer |
|---|---|
| `GET /health` | `200 {"status":"ok"}` |
| `GET /version` | `200 {"version":"<APP_VERSION>"}`: the image tag, `sha-<12 characters of the commit>` |
| `GET /orders` | `200 [ ...orders... ]` |
| `POST /orders` | `201 {"item":"…","quantity":1,"id":1}`; body `{"item": "...", "quantity": 1}`; `422` if invalid |

More: Phase 2 summary (`docs/phase-2-summary.md`) · runbook (`docs/runbook.md`) · SLOs (`docs/slo.md`) · cost (`docs/cost.md`) · decisions (`docs/adr/`) · incidents (`docs/incidents/`)

## Run it locally

Needs Python 3.12.

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements-dev.txt
python -m pytest -q                        # all tests pass
uvicorn app.main:app --port 8000           # then: curl http://127.0.0.1:8000/health
```

Or in a container: `docker compose up --build`.

## What CI and CD do

| Workflow | When | What |
|---|---|---|
| `ci.yml` | every pull request, and `main` | tests, image build, smoke test |
| `terraform.yml` | pull requests that touch `infra/`; daily | `fmt`, `validate`, a plan of dev as `gha-plan` (read-only); the daily run reports drift |
| `deploy.yml` | every push to `main` | publishes the image as `sha-<12>`; **if dev is up**, applies it with Terraform as `gha-deploy` and waits for a person's approval |
| `release.yml` | **Run workflow** on `main`, input `vX.Y.Z` | gives main's image a release tag, without rebuilding it |

No AWS keys are stored anywhere: workflows get temporary credentials through GitHub OIDC.

## Rebuild from scratch

This brings the `dev` environment up from an empty folder, and takes it down again. Dev costs about **USD 1.32 per day** while it's up (see `docs/cost.md`): **tear it down at the end of every sitting.** A rebuild takes about 30 minutes.

### 1. What must already exist

These are long-lived and are **not** rebuilt here:

- **Bootstrap** (`infra/bootstrap`): the state bucket `tfstate-<account-id>-us-east-1`, the ECR repository `aws-devops-platform`, the GitHub OIDC provider, and the roles `gha-deploy` and `gha-plan`. Its Terraform state is a **local file** on the maintainer's computer (`infra/bootstrap/terraform.tfstate`, not in Git): change bootstrap only from there (see ADR 0005 (`docs/adr/0005-remote-state-s3-lockfile.md`)). Check that it exists:

  ```bash
  aws s3api head-bucket --bucket "tfstate-$(aws sts get-caller-identity --query Account --output text)-us-east-1" && echo "state bucket: ok"
  aws iam get-role --role-name gha-deploy --query Role.RoleName --output text      # gha-deploy
  ```

- **Repository secrets** (GitHub → Settings → Secrets and variables → Actions): `AWS_DEPLOY_ROLE_ARN`, `AWS_PLAN_ROLE_ARN`, `ALERT_EMAIL`.
- **An image of `main`** in ECR (every merge to `main` publishes one).

### 2. Tools and versions

| Tool | Version | Check |
|---|---|---|
| AWS CLI | 2.34.49 (blue/green approval needs at least this) | `aws --version` |
| Terraform | 1.17.2 | `terraform version` |
| Python | 3.12.16 (CI and the image; locally, any 3.12.x installs the same pinned packages) | `python3 --version` |
| Git, with an SSH key on GitHub | the version you installed in 0.1 (`git --version`); not version-sensitive | `ssh -T git@github.com` |

An AWS CLI profile `p0-admin` for an admin user, signed in with `aws login`.

### 3. In every new terminal

```bash
cd aws-devops-platform                               # the repo root: every command below runs from here
export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
aws login --profile p0-admin                         # if the session has expired
eval "$(aws configure export-credentials --profile p0-admin --format env)"   # so Terraform gets credentials
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
export TF_VAR_alert_email=you@example.com            # where alarm emails go (Terraform needs it on every plan and apply)
```

### 4. Which image to deploy

Main's latest commit:

```bash
git switch main && git pull
IMAGE_TAG="sha-$(git rev-parse HEAD | cut -c1-12)"; echo "$IMAGE_TAG"
aws ecr describe-images --repository-name aws-devops-platform --image-ids imageTag="$IMAGE_TAG" \
  --query 'imageDetails[0].imageTags' --output text      # must print the tag; if "ImageNotFoundException", the Deploy run hasn't finished
```

To deploy a release instead, use its tag (`v1.0.0`): see the runbook.

### 5. Bring dev up

```bash
terraform -chdir=infra/envs/dev init -backend-config="bucket=tfstate-${ACCOUNT_ID}-us-east-1"
terraform -chdir=infra/envs/dev plan -var "image_tag=$IMAGE_TAG"      # read it: only "to add", nothing to change or destroy
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"     # type yes; about 5 minutes
```

Don't merge anything to `main` while you're bringing dev up: its Deploy run would try to deploy at the same time.

### 6. Approve the first deployment, and confirm the alert email

The service starts with a blue/green deployment that **waits for a person**:

```bash
./scripts/approve.sh dev continue       # "isn't waiting for approval (yet?)": the task is still starting; wait a minute and repeat
./scripts/verify_deploy.sh dev "$IMAGE_TAG"   # verify: OK, <tag> is live  (it waits through the 5-minute bake)
```

AWS also emails `TF_VAR_alert_email` an **AWS Notification - Subscription Confirmation**: click **Confirm subscription**, or no alarm will reach you. (A new link comes every time dev is rebuilt.)

### 7. Check it works

```bash
ALB="$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)"
curl -s "http://$ALB/health"; echo               # {"status":"ok"}
curl -s "http://$ALB/version"; echo              # {"version":"<IMAGE_TAG>"}
./scripts/tf_plan.sh dev >/dev/null 2>&1; echo "plan exit: $?"        # plan exit: 0  (AWS matches the code)
aws cloudwatch describe-alarms --alarm-name-prefix orders-dev \
  --query 'MetricAlarms[].[AlarmName,StateValue]' --output text      # three alarms, OK (the healthy-tasks one after a 10-minute warm-up)
```

Dashboard (UI as of 2026-12-16): CloudWatch → Dashboards → `orders-dev`.

### 8. Tear it down

```bash
./scripts/teardown.sh dev; echo "exit: $?"     # ends with: check_tags: nothing tagged env=dev left in us-east-1, exit: 0
```

It destroys everything in `infra/envs/dev`, deletes old task definitions, checks the dashboard by name and then checks that nothing tagged `env=dev` is left. Don't merge to `main` while it runs. It doesn't touch bootstrap, ECR images or the GitHub secrets. Exit `1` = something is still there (it lists it); exit `2` = it couldn't check (session expired?).

To be sure nothing else is billing, in any region: the all-region check in `docs/phase-2-evidence.md` (Gate C, T4).

## What's not built yet

One environment only (`dev`), brought up per sitting; HTTP only, on the load balancer's address; tasks in public subnets (no NAT Gateway, by design: ADR 0001 (`docs/adr/0001-public-subnets-no-nat.md`)); no secrets store (the app has none to keep yet).
