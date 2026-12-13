---
phase: "phase-2"
moduleId: "2.2"
title: "Terraform for real: remote state, modules, network + ECS"
goal: "Describe the dev environment (network and the orders-api service) as reusable Terraform modules with shared, locked remote state, and build it and tear it down with one command each."
timeEstimate: "8.5-11h"
costEstimate: "<$1"
costAssumptions: "us-east-1, on-demand, no free tier; prices from the AWS price list 2026-12-13 (as 2.1): running dev env ≈ USD 0.050/h (ALB 0.0225 + task 0.0123 + 3 public IPv4 0.015); about 4 h up in this module ≈ USD 0.20; S3 state bucket ≈ USD 0 (KB); if you skip teardown ≈ $1.20/day"
lastVerified: null
prerequisites: ["2.1"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "terraform": "1.17.2"
  "hashicorp/aws": "6.75.0"
  "awscli": "2.33.14"
  "fargatePlatformVersion": "1.4.0"
---

# Phase 2 · Module 2.2 — Terraform for real: remote state, modules, network + ECS

## 1. Goal

Describe the dev environment (network and the orders-api service) as reusable Terraform modules with shared, locked remote state, and build it and tear it down with one command each.

## 2. Prerequisites

- **Modules:** [2.1 ECS on Fargate by hand](../01-ecs-fargate-by-hand/module.md): you built exactly this stack with the CLI and know every piece of it. Also used directly:
  - [1.4 Infrastructure as Code intro](../../phase-1/04-terraform-intro/module.md): Terraform's workflow, state, drift, `import`.
  - [1.5 CI publishes images to ECR via OIDC](../../phase-1/05-ci-publish-ecr/module.md): `infra/bootstrap` (ECR repository, OIDC role) with its local state, and `sha-…` images in ECR.
  - [0.4 Python for ops](../../phase-0/04-python-ops/module.md): `subprocess`, exit codes (for `check_tags.py`).
- **Tools installed:** Terraform 1.17.2, AWS CLI 2.33.14 with your `aws login` session, Python 3.12 (Phase 1).
- **Access:** your AWS account (admin user) and GitHub.
- Update the course clone for the lab files: `git -C ~/aws-devops-course pull`.

> **Each sitting that runs `apply` in `envs/dev` ends with Lab 5's teardown.** The dev environment bills about USD 0.05/hour while it exists. The state bucket and everything in `bootstrap` are cheap and stay.

## 3. Time estimate

**8.5–11 hours**, over two or three sittings. The environment is up for about 4 hours in total.

| Lab | Time |
|---|---|
| 1 — The state bucket (in `bootstrap`) | 1 h |
| 2 — `modules/network` and `envs/dev` with remote state | 2–2.5 h |
| 3 — `modules/ecs-service`: the whole stack in one apply | 2–3 h |
| 4 — Change it safely: read the plan, roll the service | 1 h |
| 5 — One-command teardown with proof, and a rebuild from nothing | 1–1.5 h |
| Debugging lab | 0.5–1 h |
| Reading the concepts | 1 h |

## 4. Cost estimate

**Under USD 1** (about USD 0.20) if you tear down at the end of each sitting. Unit prices are 2.1's (AWS price list, `us-east-1`, checked 2026-12-13).

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| ALB | **yes, every hour** | USD 0.0225/h (+ USD 0.008/LCU-h, negligible at lab traffic) | ≈ 4 h up | ≈ USD 0.09 |
| Fargate task 0.25 vCPU / 0.5 GB | **yes, while running** | USD 0.0123/h (2.1) | ≈ 4 task-hours (+ a short second task, and its public address, during Lab 4's rolling update) | ≈ USD 0.05 |
| Public IPv4 (2 ALB + 1 task) | **yes, every hour** | USD 0.005/h each | ≈ 12 address-hours | ≈ USD 0.06 |
| S3 state bucket (versioned, a few KB; old versions expire after 30 days) | per GB-month + requests | USD 0.023/GB-month; PUT USD 0.005 / 1,000, GET USD 0.0004 / 1,000 (S3 Standard, as in 0.4/1.4: re-check https://aws.amazon.com/s3/pricing/) | < 1 MB, a few hundred requests | ≈ USD 0 |
| CloudWatch Logs `/ecs/orders-dev` (7-day retention) | per GB | USD 0.50/GB ingested, USD 0.03/GB-month stored (author's figures, re-check: https://aws.amazon.com/cloudwatch/pricing/) | a few KB | ≈ USD 0 |
| VPC, subnets, IGW, security groups, IAM roles, ECS cluster, task definitions | no | no charge | — | USD 0 |
| NAT Gateway | — | **not used** (no-NAT design) | — | USD 0 |

- **Pricing assumptions:** Region `us-east-1`; on-demand; no free tier; about 4 environment-hours across the module.
- **Total if you follow the teardown steps:** under USD 1 (the table adds to about USD 0.20).
- **If you skip teardown: about USD 1.20/day**, the same as 2.1: ALB 0.54 + task 0.30 + 3 addresses 0.36. The state bucket adds nothing noticeable.

## 5. Concepts

> Each concept is short and used straight away in a lab.

### Remote state: one shared, locked, versioned file

- **Problem it solves:** in 1.4, state lived in a file on your laptop. That works for one person. Once a pipeline, a teammate or a second computer is involved, it breaks in three ways. Copies disagree. A pipeline can't see the file. Two `apply`s at once can corrupt it.
- **How it works:** a **backend** tells Terraform where state lives. The **`s3` backend** keeps it as an object in an S3 bucket: `s3://tfstate-<account-id>-us-east-1/envs/dev/terraform.tfstate`. Three properties come with this design:
  - **shared:** anyone (or any pipeline) with permission reads the same state;
  - **versioned:** the bucket keeps every previous version, so a bad write can be rolled back;
  - **locked:** with `use_lockfile = true`, Terraform writes a small lock object (`…/terraform.tfstate.tflock`) when `plan` or `apply` starts, and deletes it at the end. While it exists, anyone else's run stops with **"Error acquiring the state lock"** instead of corrupting the state. S3 does the locking itself (a write that only succeeds if the object doesn't exist yet), so no extra database is needed.
- **The chicken and the egg:** the state bucket can't keep its *own* state before it exists. So the bucket goes in `infra/bootstrap`, which keeps its small, rarely-changed **local** state (1.4); every environment after that uses the bucket.
- **Applied in:** Labs 1–2 and the debugging lab.
- **Source:** https://developer.hashicorp.com/terraform/language/backend/s3 (including "State Locking" and `use_lockfile`)

### Modules: write it once, use it per environment

- **Problem it solves:** in 2.1 you typed about 25 commands for one environment. A second environment (or a fix) means typing them again, slightly differently each time.
- **How it works:** a **module** is a folder of `.tf` files with **inputs** (variables) and **outputs**. You call it with a `module` block, giving it inputs; it creates its resources; you use its outputs elsewhere. Worked example, the call this module writes:

  ```hcl
  module "network" {
    source = "../../modules/network"   # the folder
    env    = var.env                   # an input: names become orders-dev-…
  }

  module "ecs_service" {
    source            = "../../modules/ecs-service"
    vpc_id            = module.network.vpc_id              # an OUTPUT of one module is an INPUT of the next
    public_subnet_ids = module.network.public_subnet_ids
    # …
  }
  ```

  `envs/dev` holds almost nothing but these calls and its own state. Another environment later would be another small folder calling the same modules.
- **Layout** (what this module adds to `infra/`; names fixed by the course, because later modules use them):

  ```text
  infra/
  ├── bootstrap/          # local state: ECR, OIDC role (Phase 1) + the state bucket (Lab 1)
  ├── modules/
  │   ├── network/        # VPC, IGW, 2 public subnets, route table
  │   └── ecs-service/    # SGs, logs, roles, cluster, task definition, ALB, target group, listener, service
  └── envs/
      └── dev/            # remote state; calls the two modules
  ```
- **Applied in:** Labs 2–3.
- **Source:** https://developer.hashicorp.com/terraform/language/modules

### What changes on an update: rolling deployments

- **Problem it solves:** changing anything about the running app (a new image, an environment variable, more memory) must not take the site down.
- **How it works:** a task definition can't be edited: a change makes a **new revision**. Terraform registers it and points the service at it. The ECS service then does a **rolling update**: it starts new tasks from the new revision, waits for the load balancer to report them healthy, and only then stops the old ones. The service's **deployment controller** decides how updates happen; this course uses ECS's own (`type = "ECS"`), set explicitly in the module so the behaviour never depends on a default.
- **Applied in:** Lab 4.
- **Source:** https://docs.aws.amazon.com/AmazonECS/latest/developerguide/deployment-type-ecs.html

### Proving teardown: tags, not hope

- **Problem it solves:** `terraform destroy` said "Destroy complete", but did it get everything? Something created outside Terraform, or a half-failed destroy, would keep billing silently.
- **How it works:** every resource in `envs/dev` carries **default tags** (`course=aws-devops-platform`, `phase=2`, `env=dev`, `managed_by=terraform`). After a destroy, `scripts/check_tags.py dev` asks AWS for anything still tagged `env=dev` and exits **1** if it finds any. `scripts/teardown.sh dev` runs both, so "torn down" is a command with an exit code, not a feeling.
- **Applied in:** Lab 5.

## 6. Labs

> **Region:** `us-east-1` for every lab.
>
> **Where:** `~/aws-devops-platform`. Work on a branch: `git switch main && git pull && git switch -c feature/terraform-dev` (Lab 2), and merge through a pull request at the end of Lab 5.
>
> **Every new terminal:**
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
> `IMAGE_TAG` is the newest image CI published (a `sha-…`). Every `plan`/`apply`/`destroy` in `envs/dev` needs it.
>
> **Reference solution:** `~/aws-devops-course/phases/phase-2/02-terraform-for-real/solutions/aws-devops-platform/` (`infra/` and `scripts/`). It shows the **finished** state, after Lab 4. Each lab says which folder to open. Type the files in rather than copying them, and before moving on, make sure you can say what each block does.

### Lab 1 — The state bucket (in `bootstrap`)

- **Region:** `us-east-1`.
- **Task:** add the bucket that will hold every environment's state to `infra/bootstrap`, with versioning, encryption, no public access, and old versions expiring after 30 days.

```bash
cd ~/aws-devops-platform && git switch main && git pull
git switch -c feature/terraform-dev
```

Create `infra/bootstrap/state-bucket.tf`:

```hcl
# Where every environment's Terraform state lives (envs/<env>/terraform.tfstate), shared and locked.
resource "aws_s3_bucket" "tfstate" {
  bucket = "tfstate-${data.aws_caller_identity.current.account_id}-${var.region}"
}

data "aws_caller_identity" "current" {}

# Every write keeps the previous version: a bad apply or a deleted state file can be rolled back.
resource "aws_s3_bucket_versioning" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "tfstate" {
  bucket                  = aws_s3_bucket.tfstate.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Old versions of state are only needed for a while: delete them 30 days after they're replaced.
resource "aws_s3_bucket_lifecycle_configuration" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id
  rule {
    id     = "expire-noncurrent-state-versions"
    status = "Enabled"
    filter {}
    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}
```

Reading it: in the AWS provider, a bucket's settings are **separate resources** that point at the bucket (`bucket = aws_s3_bucket.tfstate.id`), one per concern. `data "aws_caller_identity"` reads your account ID (no hard-coding, as always). The empty `filter {}` means "apply this rule to every object".

And add to the end of `infra/bootstrap/outputs.tf`:

```hcl
output "state_bucket" {
  description = "S3 bucket holding every environment's Terraform state."
  value       = aws_s3_bucket.tfstate.bucket
}
```

```bash
cd infra/bootstrap
terraform plan            # read it: the bucket and its 4 settings
terraform apply
terraform output -raw state_bucket; echo
cd ~/aws-devops-platform
```

- **Expected result:** `Plan: 5 to add, 0 to change, 0 to destroy.` (the `data` source is read, not added). `apply` creates them, and the output is `tfstate-<account-id>-us-east-1`.
- **Verification command:**

```bash
B="tfstate-${ACCOUNT_ID}-us-east-1"
aws s3api get-bucket-versioning --bucket "$B" --query Status --output text                         # expect: Enabled
aws s3api get-public-access-block --bucket "$B" --query 'PublicAccessBlockConfiguration.BlockPublicPolicy' --output text   # expect: True
aws s3api get-bucket-lifecycle-configuration --bucket "$B" --query 'Rules[0].NoncurrentVersionExpiration.NoncurrentDays' --output text   # expect: 30
terraform -chdir=infra/bootstrap plan -detailed-exitcode >/dev/null; echo "plan exit: $?"            # expect: plan exit: 0
```

- **Teardown command:** none: the bucket is long-lived (it will hold state for every later module), and costs ≈ USD 0. (Section 9 says how to remove it at the end of the course.)
- **Cost note:** ≈ USD 0 (a few KB).

### Lab 2 — `modules/network` and `envs/dev` with remote state

- **Region:** `us-east-1`.
- **Task:** write the network module, and an `envs/dev` folder that uses it with the S3 backend. Apply the network on its own first, and look at the state object and its lock.

**1. The module.** Create four files in `infra/modules/network/`: `main.tf`, `variables.tf`, `outputs.tf` and a one-block `versions.tf` declaring the AWS provider. They're in the reference solution's `infra/modules/network/`. What's new compared with 2.1's `vpc-up.sh`:
- `data "aws_availability_zones"` picks two AZs; `slice(sort(…), 0, 2)` takes the first two by name.
- `count = 2` makes two subnets from one block: `aws_subnet.public[0]` and `[1]`, and `count.index` (0, 1) varies the name, the AZ, and the address block.
- `cidrsubnet(var.cidr_block, 8, count.index + 1)` carves a `/24` from the `/16`: `10.0.1.0/24` and `10.0.2.0/24` (0.2).
- `aws_subnet.public[*].id` (in `outputs.tf`) means "the `id` of every subnet": a list of two.

**2. The environment.** Create `infra/envs/dev/` with `versions.tf`, `providers.tf` and `variables.tf` from the reference solution. Don't copy its `outputs.tf` or `main.tf` yet: they refer to the service module, which Lab 3 adds. For now, a `main.tf` with just the network:

```hcl
# infra/envs/dev/main.tf (first version)
module "network" {
  source = "../../modules/network"
  env    = var.env
}
```

and an `outputs.tf` with just the network's outputs and the tag:

```hcl
# infra/envs/dev/outputs.tf (first version)
output "vpc_id" {
  value = module.network.vpc_id
}

output "public_subnet_ids" {
  value = module.network.public_subnet_ids
}

output "image_tag" {
  description = "The image tag currently deployed."
  value       = var.image_tag
}
```

The important part of `versions.tf` is the backend:

```hcl
  backend "s3" {
    key          = "envs/dev/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
```

The bucket isn't in the file, because its name contains your account ID and the course never hard-codes those. You give it once, at `init`; Terraform remembers it in `.terraform/` (which isn't committed). `providers.tf` sets the default tags, now with `phase = "2"` and `env = var.env`. Copy `infra/bootstrap/.terraform.lock.hcl` to `infra/envs/dev/` so the same provider version is used.

**3. Init with the backend, and apply the network:**

```bash
cp infra/bootstrap/.terraform.lock.hcl infra/envs/dev/
terraform -chdir=infra/envs/dev init -backend-config="bucket=tfstate-${ACCOUNT_ID}-us-east-1"
terraform -chdir=infra/envs/dev plan -var "image_tag=$IMAGE_TAG"
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"
```

`-chdir=infra/envs/dev` runs Terraform as if you'd `cd`'d there, so you can stay in the repo root. `image_tag` isn't used yet, but it's declared as required, so every command asks for it.

**4. Look at the state, and catch the lock.** In a **second terminal** (with the "every new terminal" lines), start a plan, and while it runs, list the bucket from the first:

```bash
# terminal 2
terraform -chdir=infra/envs/dev plan -var "image_tag=$IMAGE_TAG" -refresh=true

# terminal 1, while that plan is still running
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/dev/"
```

Run the `ls` again after the plan finishes. (If the plan finishes before you can look, that's fine: you'll meet a lock in the debugging lab.)

- **Expected result:** `init` says `Successfully configured the backend "s3"!`. `plan` shows the VPC, internet gateway, 2 subnets, route table and 2 associations: `Plan: 7 to add, 0 to change, 0 to destroy.` During the plan, `ls` lists `terraform.tfstate` **and** `terraform.tfstate.tflock`; afterwards, only `terraform.tfstate`. There's no `terraform.tfstate` file in `infra/envs/dev/` on your computer.
- **Verification command:**

```bash
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/dev/terraform.tfstate"          # expect: one line with a size
ls infra/envs/dev/terraform.tfstate 2>&1 | grep -c "No such file"                        # expect: 1 (state is remote)
aws ec2 describe-vpcs --filters Name=tag:Name,Values=orders-dev Name=tag:env,Values=dev --query 'length(Vpcs)'   # expect: 1
```

- **Teardown command:** the network costs nothing, so keep it for Lab 3. If you stop here for good: `terraform -chdir=infra/envs/dev destroy -var "image_tag=$IMAGE_TAG"`.
- **Cost note:** USD 0 (VPC, subnets, route tables and internet gateways are free).

### Lab 3 — `modules/ecs-service`: the whole stack in one apply

- **Region:** `us-east-1`.
- **Task:** write the service module (everything 2.1 built by hand), call it from `envs/dev`, apply, and reach the app. **Billing starts here.**

**1. The module.** Create `infra/modules/ecs-service/` (`main.tf`, `variables.tf`, `outputs.tf`, `versions.tf`) from the reference solution. Map it to 2.1 as you read it; every resource is something you typed there:

| 2.1 command | Here |
|---|---|
| two `create-security-group` + `authorize-security-group-ingress` | `aws_security_group.alb` / `.app`, `aws_vpc_security_group_ingress_rule.*` (and explicit egress rules) |
| `logs create-log-group` | `aws_cloudwatch_log_group.app` (7-day retention) |
| `iam create-role` + `attach-role-policy` | `aws_iam_role.task_exec` + `aws_iam_role_policy_attachment.task_exec`, and a separate, empty `aws_iam_role.task` |
| `ecs create-cluster`, `register-task-definition` | `aws_ecs_cluster.this`, `aws_ecs_task_definition.app` (`container_definitions = jsonencode([...])`) |
| `elbv2 create-target-group`, `create-load-balancer`, `create-listener` | `aws_lb_target_group.app`, `aws_lb.this`, `aws_lb_listener.http` |
| `ecs create-service` | `aws_ecs_service.app` (with `deployment_controller { type = "ECS" }`) |

Three pieces that 2.1 didn't have:
- **`container_env`** and **`container_secrets`** inputs (both empty by default): `[for k, v in var.container_env : { name = k, value = v }]` is a **`for` expression** that turns a map like `{ LOG_LEVEL = "INFO" }` into the list ECS expects.
- **`count = length(var.container_secrets) > 0 ? 1 : 0`** creates the secrets-reading policy only when there are secrets (`condition ? a : b` picks `a` or `b`). With none, the execution role can read none: least privilege (only the permissions needed, 1.3 and 1.5) again.
- **`depends_on`** on the service. Terraform normally works out the order from references: `vpc_id = module.network.vpc_id` means the network comes first. The service doesn't reference the listener or the execution role's policy attachment, so the order is stated with `depends_on`: otherwise ECS could try to register tasks with a load balancer that isn't listening yet, or start tasks whose role can't pull the image yet.

**2. Call it.** Add to `infra/envs/dev/main.tf`, after the network call (type this in: the reference `main.tf` already contains Lab 4's change):

```hcl
data "aws_ecr_repository" "app" {
  name = "aws-devops-platform" # created by infra/bootstrap
}

module "ecs_service" {
  source            = "../../modules/ecs-service"
  env               = var.env
  image_uri         = "${data.aws_ecr_repository.app.repository_url}:${var.image_tag}"
  desired_count     = var.desired_count
  vpc_id            = module.network.vpc_id
  public_subnet_ids = module.network.public_subnet_ids
}
```

Then replace `infra/envs/dev/outputs.tf` with the reference version (all the service's outputs, plus `image_tag`).

**3. Init (a new module needs it), plan, apply, test:**

```bash
terraform -chdir=infra/envs/dev init
terraform -chdir=infra/envs/dev plan -var "image_tag=$IMAGE_TAG"
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"      # 3–6 minutes (the ALB is the slow part)
ALB="$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)"
aws ecs wait services-stable --cluster orders-dev --services orders-api
curl -s "http://$ALB/health"; echo
curl -s "http://$ALB/version"; echo
```

- **Expected result:** `plan` adds the service stack and changes nothing in the network: `Plan: 16 to add, 0 to change, 0 to destroy.` After `apply`, outputs include `alb_dns_name = "orders-dev-alb-….us-east-1.elb.amazonaws.com"`, `cluster_name = "orders-dev"`, `service_name = "orders-api"` and `image_tag = "sha-…"`. `/health` returns `{"status":"ok"}` and `/version` returns `{"version":"<your IMAGE_TAG>"}`.
- **Verification command:**

```bash
terraform -chdir=infra/envs/dev plan -detailed-exitcode -var "image_tag=$IMAGE_TAG" >/dev/null; echo "plan exit: $?"   # expect: plan exit: 0
aws ecs describe-services --cluster orders-dev --services orders-api \
  --query 'services[0].[deploymentController.type,desiredCount,runningCount]' --output text                         # expect: ECS  1  1
curl -s -o /dev/null -w '%{http_code}\n' "http://$ALB/health"                                                       # expect: 200
```

- **Teardown command:** if you stop the sitting here, run Lab 5 step 1 (`./scripts/teardown.sh dev`) once you've written it, or for now `terraform -chdir=infra/envs/dev destroy -var "image_tag=$IMAGE_TAG"`. **Don't leave it running overnight:** ≈ USD 1.20/day.
- **Cost note:** ≈ USD 0.05/hour from here until teardown.

### Lab 4 — Change it safely: read the plan, roll the service

- **Region:** `us-east-1`.
- **Task:** make a small change to the running app, predict the plan before you run it, and watch ECS replace the task without downtime.

Add an environment variable through the module's `container_env` input. In `infra/envs/dev/main.tf`, inside `module "ecs_service"`, add:

```hcl
  container_env = {
    LOG_LEVEL = "INFO"
  }
```

**Predict first** (write it down): which resources change, and how? Then:

```bash
terraform -chdir=infra/envs/dev plan -var "image_tag=$IMAGE_TAG"
```

Apply it, and while ECS rolls the service, poll the site every 2 seconds from a second terminal:

```bash
# terminal 2: one line per request (Ctrl+C to stop)
while true; do echo "$(date +%T) $(curl -s -o /dev/null -w '%{http_code}' -m 3 "http://$ALB/health")"; sleep 2; done

# terminal 1
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"
aws ecs wait services-stable --cluster orders-dev --services orders-api
aws ecs describe-services --cluster orders-dev --services orders-api --query 'services[0].events[0:6].message' --output text
```

- **Expected result:** (the plan's `1 to destroy` is the *old revision* being deregistered: it becomes `INACTIVE` and costs nothing.) The plan **replaces** `module.ecs_service.aws_ecs_task_definition.app` (`-/+`, `forces replacement` on `container_definitions`: a revision can't be edited) and **updates in place** `aws_ecs_service.app` (`~ task_definition = "…:1" -> (known after apply)`): `1 to add, 1 to change, 1 to destroy`. During the rollout, terminal 2 prints `200` on every line, or at most an occasional single non-200 while targets switch. The service events show a new task started, registered, healthy, and the old one deregistered and stopped.
- **Verification command:**

```bash
aws ecs describe-task-definition --task-definition orders-dev \
  --query 'taskDefinition.[revision,containerDefinitions[0].environment]' --output json       # expect: revision 2, and LOG_LEVEL=INFO
terraform -chdir=infra/envs/dev plan -detailed-exitcode -var "image_tag=$IMAGE_TAG" >/dev/null; echo "plan exit: $?"   # expect: 0
```


- **Teardown command:** continue to Lab 5, which tears it all down.
- **Cost note:** the second task runs only for the minute or two of the rollout.

### Lab 5 — One-command teardown with proof, and a rebuild from nothing

- **Region:** `us-east-1`.
- **Task:** add `scripts/check_tags.py` and `scripts/teardown.sh`, tear the environment down with proof, rebuild it from nothing to show the code is complete, tear it down again, and merge.

**1. The scripts.** Copy `scripts/check_tags.py` and `scripts/teardown.sh` from the reference solution into your repo's `scripts/` and **read both**.
- `teardown.sh` runs `terraform destroy`, then deletes the environment's old task-definition revisions (`destroy` only *deregisters* them, and they'd stay in your account, tagged, indefinitely), then runs `check_tags.py`, retrying for up to 3 minutes because the tag list lags behind deletes.
- `check_tags.py` calls the AWS CLI with `subprocess` (0.4) and exits **1** if anything tagged `env=<env>` is left. ECS leftovers that are already `INACTIVE` (a deleted cluster or service still listed for a while, a deregistered revision) run nothing and cost nothing, so it lists them as "ignoring" and doesn't count them. A service that's still `DRAINING` (stopping its tasks) *does* count. If it can't check something (an expired session), it exits **2**, never 0.

```bash
chmod +x scripts/teardown.sh scripts/check_tags.py
./scripts/teardown.sh dev; echo "exit: $?"
```

**2. Rebuild from nothing, test, tear down again.** If the code is complete, an empty account plus one `apply` gives a working site:

```bash
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"
ALB="$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)"
aws ecs wait services-stable --cluster orders-dev --services orders-api
curl -s "http://$ALB/version"; echo
./scripts/teardown.sh dev; echo "exit: $?"
```

**3. Commit and merge.** The `.gitignore` from 1.4 (`infra/.gitignore`) already keeps `.terraform/` and state out.

```bash
git add infra scripts
git status --short        # .tf files, the dev lock file, the scripts; no tfstate, no .terraform/
git commit -m "Terraform dev environment: remote state, network and ecs-service modules, teardown with proof"
git push -u origin feature/terraform-dev
```

Open a pull request, let CI go green, merge with **Create a merge commit**, delete the branch, then `git switch main && git pull && git branch -d feature/terraform-dev && git fetch --prune`.

- **Expected result:** each `teardown.sh` prints `Destroy complete! Resources: 23 destroyed.`, one or two `deleting inactive …task-definition/orders-dev:N` lines, possibly some `ignoring … (inactive ECS resource: no cost)` lines and a "checking again" or two, then `check_tags: nothing tagged env=dev left in us-east-1` and `exit: 0`. The rebuild answers `/version` with your tag.
- **Verification command:**

```bash
python3 scripts/check_tags.py dev; echo "exit: $?"                                              # expect: … nothing tagged env=dev left …, exit: 0
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/dev/"                                      # expect: terraform.tfstate only (an almost-empty state)
git ls-files infra scripts | grep -cE 'tfstate|\.terraform/'                                    # expect: 0
```

- **Teardown command:** done above. The state bucket and `bootstrap` stay.
- **Cost note:** the rebuild runs ≈ 15 minutes ≈ USD 0.01.

## 7. Debugging lab

- **Region:** `us-east-1`.
- **Scenario:** Sam, a teammate, ran `terraform apply` on dev and closed their laptop halfway. Now nobody can plan: every run stops before doing anything. Sam is on holiday.
- **How to create the broken state:** with the dev state existing in the bucket (after Lab 2; the environment can be up or torn down):

```bash
bash ~/aws-devops-course/phases/phase-2/02-terraform-for-real/labs/debug-state-lock/break.sh
```

  This writes one small object into your state bucket, as Sam's interrupted run would have left it. Nothing else changes.
- **Symptom you will see:**

```bash
terraform -chdir=infra/envs/dev plan -var "image_tag=$IMAGE_TAG"
# Error: Error acquiring the state lock
# … Lock Info:
#   ID:        <a long id>
#   Path:      tfstate-<account-id>-us-east-1/envs/dev/terraform.tfstate
#   Operation: OperationTypeApply
#   Who:       sam@sams-laptop
#   …
```

- **Your task:**
  1. Read the message: who holds the lock, since when, doing what? Where does the lock *live*? (`aws s3 ls` the state folder.)
  2. Before removing anyone's lock, decide how you'd **make sure** nobody is really running (with a real teammate: ask them; on your own: is any Terraform running on your machines?). Write it in your notes. Removing a lock under a live `apply` is how state gets corrupted.
  3. Remove it the Terraform way, using the lock ID from the message (`terraform force-unlock` docs: https://developer.hashicorp.com/terraform/cli/commands/force-unlock). Don't delete the S3 object by hand. `force-unlock` only deletes the lock: it doesn't touch your state or your AWS resources, and it's only risky if a run really is still going. If you can't confirm that, wait and ask; a lock costs nothing. If you paste the wrong ID, Terraform refuses and nothing changes: copy the ID from the error again.
  4. Write one sentence: what was wrong, and how you knew it was safe to remove.
- **Done when:**

```bash
terraform -chdir=infra/envs/dev plan -var "image_tag=$IMAGE_TAG" -lock-timeout=10s >/dev/null && echo "plan runs"   # expect: plan runs
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/dev/" | grep -c tflock                                          # expect: 0
```

- **Teardown:** nothing to tear down (the lock is gone). If the environment is up, finish with Lab 5's `./scripts/teardown.sh dev`.

The diagnosis and model explanation are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. Name three problems local state causes once more than one person (or a pipeline) works on an environment, and how the S3 backend solves each.
2. Why does `infra/bootstrap` keep local state while `envs/dev` uses the bucket?
3. What is the `.tflock` object, when does it exist, and what happens to a second `plan` while it does?
4. Why isn't the bucket name written in `versions.tf`, and where does Terraform remember it?
5. In `module "ecs_service"`, `vpc_id = module.network.vpc_id`. What does that line do, and what does it tell Terraform about order?
6. Lab 4's plan *replaced* the task definition but only *updated* the service. Why the difference, and why did the site stay up?
7. `terraform destroy` printed "Destroy complete!". Why is that not enough, and what does `teardown.sh` add?
8. When is `terraform force-unlock` safe, and what could go wrong if it isn't?

## 9. Teardown

**At the end of every sitting:** the dev environment.

```bash
cd ~/aws-devops-platform
export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
eval "$(aws configure export-credentials --profile p0-admin --format env)"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
./scripts/teardown.sh dev; echo "exit: $?"            # expect: … nothing tagged env=dev left …, exit: 0
```

If you haven't written the scripts yet (before Lab 5): `terraform -chdir=infra/envs/dev destroy -var "image_tag=$IMAGE_TAG"`, then the confirmation below.

**Confirm nothing is left:**

```bash
aws resourcegroupstaggingapi get-resources --tag-filters Key=course,Values=aws-devops-platform Key=env,Values=dev \
  --query 'ResourceTagMappingList[].ResourceARN' --output json                                       # expect: [] (rerun after a few minutes if it lags)
aws elbv2 describe-load-balancers --names orders-dev-alb 2>&1 | grep -c LoadBalancerNotFound          # expect: 1
aws ecs describe-clusters --clusters orders-dev --query 'clusters[?status==`ACTIVE`].clusterName' --output text   # expect: no output
aws ec2 describe-vpcs --filters Name=tag:env,Values=dev --query 'Vpcs[].VpcId' --output text          # expect: no output
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/dev/" | grep -c tflock                           # expect: 0 (no lock left behind)
```

**Kept on purpose:** the state bucket `tfstate-<account-id>-us-east-1` (a few KB and versions: ≈ USD 0/month; every later module uses it), `infra/bootstrap` (the OIDC role: free; the ECR repository: its images at USD 0.10/GB-month, at most about 10 × 0.1 GB ≈ USD 0.10/month under the lifecycle policy, 1.5) and the committed code.

**At the very end of the course** (not now): `terraform -chdir=infra/bootstrap destroy` refuses to delete a bucket that still holds objects or versions. Empty it first, every version and delete marker (the same loop as 0.6's `teardown.sh`), then destroy `bootstrap` in 1.5's section 9 order:

```bash
B="tfstate-${ACCOUNT_ID}-us-east-1"
for what in Versions DeleteMarkers; do
  aws s3api list-object-versions --bucket "$B" --query "$what[].[Key,VersionId]" --output text |
  while read -r key vid; do
    [ -z "$key" ] || [ "$key" = "None" ] && continue
    aws s3api delete-object --bucket "$B" --key "$key" --version-id "$vid" >/dev/null
  done
done
aws s3api list-object-versions --bucket "$B" --query '[length(Versions || `[]`), length(DeleteMarkers || `[]`)]' --output text   # expect: 0  0
```

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-12-13. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** `us-east-1`.
- **Versions:** Terraform 1.17.2 · `hashicorp/aws` 6.75.0 (the same lock file as `bootstrap`) · AWS CLI 2.33.14 · Fargate platform 1.4.0.
- **Notes (author dry run, not a verification):** `terraform fmt -check`, `init` and `validate` passed for `bootstrap` and `envs/dev` with Terraform 1.17.2 and `hashicorp/aws` 6.75.0. Against a local **mock** of AWS (moto 5.2.7, with AWS managed policies loaded; provider and backend overrides used only for the dry run): `bootstrap` created the state bucket and its settings; `envs/dev` initialised the S3 backend and wrote `envs/dev/terraform.tfstate` to the bucket; the full apply created 23 resources with the contract's outputs; Lab 4's `container_env` change planned a task-definition replacement plus an in-place service update; the debugging lab's `break.sh` produced `Error acquiring the state lock` with Sam's lock info, and `force-unlock` cleared it; `teardown.sh` destroyed 23 resources. That run exposed a real gap, now fixed: `destroy` leaves deregistered task definitions (still tagged), so `teardown.sh` now deletes them and `check_tags.py` ignores inactive ECS resources (re-tested: exit 1 while the resources existed, 0 after deletion). On the mock, a plan straight after apply showed 3 changes that are mock quirks (it doesn't store `health_check_grace_period_seconds`, and prefixes referenced security group IDs with the account ID); real AWS is expected to show none, to confirm on the human run. **Not run against real AWS:** all of it: ALB/ECS timings, the rolling update in Lab 4, and the real lock message wording are unobserved.
