---
phase: "phase-1"
moduleId: "1.4"
title: "Infrastructure as Code intro: Terraform with local state"
goal: "Create, change, repair and destroy an ECR repository with Terraform, and read every plan before applying it."
timeEstimate: "5-7h"
costEstimate: "$0"
costAssumptions: "us-east-1, on-demand; ECR private repository storage USD 0.10/GB-month (AWS price list, checked 2026-12-12), and this module pushes no images, so storage is 0 GB; basic scan-on-push has no charge listed (re-check); no free tier assumed; skip teardown ≈ $0/day while the repository is empty"
lastVerified: null
prerequisites: ["1.3"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "terraform": "1.17.2"
  "hashicorp/aws": "6.75.0"
  "awscli": "2.33.14"
---

# Phase 1 · Module 1.4 — Infrastructure as Code intro: Terraform with local state

## 1. Goal

Create, change, repair and destroy an ECR repository with Terraform, and read every plan before applying it.

## 2. Prerequisites

- **Modules:** [1.3 Continuous integration with GitHub Actions](../03-ci-github-actions/module.md) (your `aws-devops-platform` repo, with CI on every pull request). Also used directly:
  - [0.0 Account safety & billing guardrails](../../phase-0/00-account-safety/module.md): the `p0-admin` profile and `aws login`.
  - [0.5 AWS core mental model + CLI](../../phase-0/05-aws-core-cli/module.md): regions, IAM, tags, the CLI with `--query`.
  - [0.6 Capstone](../../phase-0/06-capstone/module.md): building and tearing down from scripts, and why tags and idempotency matter. This module replaces the hand-written lookups of `build.sh` with a tool.
- **Tools installed:** AWS CLI 2.33.14 (0.0), `git` with the repo's SSH key (1.1), `curl` and `unzip`. Lab 1 installs Terraform.
- **Access:** your AWS account (admin user, `aws login`) and GitHub.
- Update the course clone for the lab files: `git -C ~/aws-devops-course pull`.

## 3. Time estimate

**5–7 hours.**

| Lab | Time |
|---|---|
| 1 — Install Terraform 1.17.2 and give it your AWS session | 0.5–1 h |
| 2 — The first configuration: init, plan, apply | 1.5–2 h |
| 3 — Read the plan: change in place, and forced replacement | 1 h |
| 4 — Drift: a change made outside Terraform | 0.5–1 h |
| 5 — Destroy, rebuild, commit | 0.5–1 h |
| Debugging lab | 0.5 h |
| Reading the concepts | 0.5 h |

## 4. Cost estimate

**USD 0.** The only AWS resource is an **empty** ECR repository. ECR charges for the images stored in it (and for transferring them out); this module never pushes an image.

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| ECR private repository `aws-devops-platform` | only for stored images | USD 0.10 per GB-month of storage (`us-east-1`, AWS price list `TimedStorage-ByteHrs`, checked 2026-12-12: https://pricing.us-east-1.amazonaws.com/offers/v1.0/aws/AmazonECR/current/us-east-1/index.json; page: https://aws.amazon.com/ecr/pricing/) | 0 GB: no images pushed in this module | USD 0 |
| ECR basic scanning (scan on push) | no | no charge listed: the price list has no basic-scanning item (**re-check** on the pricing page) | runs only when an image is pushed; none here | USD 0 |
| ECR lifecycle policy | no | no charge | 1 | USD 0 |
| Data transfer out, ECR API requests | per GB out | ECR API calls aren't charged; data out is billed per GB (same page) | 0 GB: nothing is pulled out | USD 0 |
| Terraform CLI and AWS provider | no | free downloads | — | USD 0 |

- **Pricing assumptions:** Region `us-east-1`; on-demand; no free tier assumed; storage price from the AWS price list, checked 2026-12-12; basic scanning assumed free (no charge listed; not confirmed in words on an AWS page).
- **Total if you follow the teardown steps:** USD 0.
- **If you skip teardown: USD 0/day** while the repository stays empty.
- **Why it's kept, and what it will cost later:** the repository is long-lived on purpose: later modules push images to it. Once they do, the lifecycle policy caps it at 10 images. Assuming about 0.2 GB per image (the author's assumption, re-check against your own image), that's at most 10 × 0.2 = 2 GB × USD 0.10 ≈ **USD 0.20/month** (about USD 0.007/day).
- **Scanning note:** if your account has Amazon Inspector *enhanced* scanning turned on, it replaces basic scanning and is billed per image; a new account doesn't have it.

## 5. Concepts

> Each concept is short and used straight away in a lab.

### Why Infrastructure as Code, after 0.6's `build.sh`

- **Problem it solves:** your 0.6 `build.sh` worked, but look at what *you* had to write: for every resource, a lookup by tags ("does it exist?"), then a create, then fixes for half-finished runs, then a matching `teardown.sh` in the reverse order, and nothing that tells you what *would* change before it changes. Every new resource repeats all of that.
- **How it works:** with **Infrastructure as Code (IaC)** you write down the infrastructure you *want*, and a tool works out the steps. `build.sh` was a list of *steps*; a **declarative** file is a description of the *result*: "there is one ECR repository called X, with scan-on-push on". **Terraform** is the most widely used IaC tool. It compares what you wrote with what exists. Then it does only the difference: create what's missing, change what differs, delete what you removed. The files live in Git, so infrastructure gets the same review, history and CI as code.
- **Applied in:** all labs.
- **Source:** https://developer.hashicorp.com/terraform/intro

### The words: provider, resource, variable, output

- **Problem it solves:** Terraform knows nothing about AWS by itself; you need a way to say *which* cloud, *what* to create, and *what to show* afterwards.
- **How it works:** Terraform files end in `.tf` and use **HCL**, a configuration language of **blocks** (`type "label" { … }`) holding `name = value` settings. One worked example from this module:

  ```hcl
  resource "aws_ecr_repository" "app" {   # resource: one thing to create. Type "aws_ecr_repository", your local name "app"
    name                 = var.repository_name   # var.… reads a variable (a setting with a default you can override)
    image_tag_mutability = "MUTABLE"

    image_scanning_configuration {        # a nested block: a group of related settings
      scan_on_push = true
    }
  }
  ```

  - a **provider** is the plugin that talks to one platform's API (here `hashicorp/aws`), downloaded by `terraform init`;
  - a **resource** is one thing to manage; elsewhere you refer to it as `aws_ecr_repository.app`, and to its attributes as `aws_ecr_repository.app.name`;
  - a **variable** is an input with a default (`var.region`);
  - an **output** prints a value after `apply` (the repository's URL).

  Terraform reads **every** `.tf` file in the folder as one configuration; splitting into `versions.tf`, `main.tf` and so on is only for people.
- **Applied in:** Lab 2.
- **Source:** https://developer.hashicorp.com/terraform/language

### The workflow: init → plan → apply (→ destroy)

- **Problem it solves:** "run it and see" is how 0.6's scripts left half-built stacks. You want to know exactly what will happen, *before* it happens.
- **How it works:**
  - `terraform init` downloads the provider and writes `.terraform.lock.hcl`, which records the exact provider version and its checksums (fingerprints of the files, so a changed download is caught; the same idea as 1.1's pinned requirements file; it goes in Git);
  - `terraform plan` shows what would change, and changes nothing;
  - `terraform apply` shows the plan again, asks `yes`, then makes the changes;
  - `terraform destroy` plans and performs the deletion of everything the configuration manages.

  Reading a plan is the core skill. Each resource line starts with a symbol: `+` create, `~` update in place, `-` destroy, and `-/+` **destroy and then create a new one** ("must be replaced"), with `# forces replacement` next to the setting that caused it. The last line sums it up. A worked example, the one Lab 3 shows you:

  ```text
  -/+ resource "aws_ecr_repository" "app" {
        ~ name = "aws-devops-platform" -> "orders-images" # forces replacement
  …
  Plan: 2 to add, 0 to change, 2 to destroy.
  ```
- **Applied in:** Labs 2–5.
- **Source:** https://developer.hashicorp.com/terraform/cli/commands/plan

### State: how Terraform remembers what it made

- **Problem it solves:** to know that `aws_ecr_repository.app` in your file *is* the repository `aws-devops-platform` in your account (and not a new one to create), Terraform needs a memory.
- **How it works:** after each `apply`, Terraform writes **state**, a JSON file `terraform.tfstate`, mapping each resource in your files to the real object's ID and its last known settings. At the next `plan` it reads the state, asks AWS for the current settings, and compares both with your files. Three rules follow:
  - **Don't edit state by hand**, and use `terraform state list` / `terraform state show` to read it.
  - **Don't commit it to Git.** State can contain secrets for some resources (passwords, keys), and two copies of state on two laptops disagree with each other.
  - **Keep it safe.** Without state, Terraform thinks nothing exists and plans to create everything again. That's recoverable (the debugging lab shows how), but it's work you can avoid. Here state lives in one file on your computer (**local state**), which is fine for one person learning; teams keep it in shared storage, locked so two people can't run `apply` at once.
- **Applied in:** Lab 2 and the debugging lab.
- **Source:** https://developer.hashicorp.com/terraform/language/state

### Drift, and importing what already exists

- **Problem it solves:** someone (maybe you, in a hurry) changes a resource in the console or with the CLI. Your files and reality now disagree, silently. Or a resource exists that Terraform has no state for.
- **How it works:** **drift** is any difference between the real resource and what Terraform last recorded. Before planning, `plan` asks AWS for the current settings. Any drift shows as a change back to what your files say, and `apply` makes that change.

  Sometimes a real resource exists but isn't in state at all. An **`import` block** tells Terraform: "this resource in my files is that existing object". The next plan says `will be imported`, and `apply` adds it to state and creates nothing.
- **Applied in:** Lab 4 and the debugging lab.
- **Source:** https://developer.hashicorp.com/terraform/language/import

### ECR: where container images will live

- **Problem it solves:** the image you built in 1.2 exists only on your computer (and briefly on a CI runner in 1.3). Anything that runs it elsewhere needs a registry to pull it from.
- **How it works:** **Amazon ECR** (Elastic Container Registry) is AWS's private image registry. A **repository** holds the versions of one image, each with **image tags**: names like `v1` that point to one image (not the same thing as the key/value resource tags from 0.5). Three settings in this module: `image_tag_mutability` (whether a tag like `v1` can later be moved to a different image; `MUTABLE` for now), `scan_on_push` (ECR checks each pushed image for known vulnerabilities; basic scanning has no charge listed), and a **lifecycle policy** that expires everything but the 10 newest images, so storage can't grow forever.
- **The command that shows it:** `aws ecr describe-repositories --repository-names aws-devops-platform`
- **Applied in:** Labs 2–5.
- **Source:** https://docs.aws.amazon.com/AmazonECR/latest/userguide/what-is-ecr.html · lifecycle policies: https://docs.aws.amazon.com/AmazonECR/latest/userguide/LifecyclePolicies.html

## 6. Labs

> **Region:** `us-east-1` for every lab that touches AWS.
>
> **Where:** `~/aws-devops-platform/infra/bootstrap` (Lab 2 creates it). `bootstrap` holds the few long-lived things everything else will need, starting with the image repository.
>
> **Every new terminal (Labs 2–5 and the debugging lab):**
>
> ```bash
> cd ~/aws-devops-platform/infra/bootstrap
> export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
> aws login --profile p0-admin          # if your session has expired (0.0)
> eval "$(aws configure export-credentials --profile p0-admin --format env)"
> ```
>
> **Why the last line:** `aws login` keeps its session where the AWS CLI finds it, but other tools may not read it the same way. Every tool built on AWS's SDKs, Terraform's AWS provider included, does read credentials from **environment variables** (0.4). `aws configure export-credentials` prints your session's temporary credentials as `export AWS_ACCESS_KEY_ID=…` lines, and **`eval`** runs those lines in this terminal (0.5). They're temporary: if Terraform says `ExpiredToken` or `security token included in the request is expired`, that's normal; run `aws login` and this line again. Never paste their values anywhere. Source: `aws configure export-credentials help`.
>
> **Reference solution:** `~/aws-devops-course/phases/phase-1/04-terraform-intro/solutions/aws-devops-platform/infra/`.

### Lab 1 — Install Terraform 1.17.2 and give it your AWS session

- **Region:** `us-east-1`.
- **Task:** install exactly Terraform 1.17.2, verified against HashiCorp's published checksum, and prove Terraform can reach your account.

HashiCorp publishes each version as a zip with a list of SHA-256 checksums. Checking the checksum proves the file you downloaded is the one HashiCorp published, not a corrupted or tampered copy:

```bash
mkdir -p ~/.local/bin && cd /tmp
V=1.17.2
OS=linux_amd64                    # macOS: darwin_arm64 (Apple silicon) or darwin_amd64 (Intel)
curl -fsSLO https://releases.hashicorp.com/terraform/${V}/terraform_${V}_${OS}.zip
curl -fsSLO https://releases.hashicorp.com/terraform/${V}/terraform_${V}_SHA256SUMS
grep "_${OS}.zip" terraform_${V}_SHA256SUMS | sha256sum -c -        # macOS: | shasum -a 256 -c -
unzip -o -q terraform_${V}_${OS}.zip terraform -d ~/.local/bin
rm terraform_${V}_${OS}.zip terraform_${V}_SHA256SUMS
cd ~
```

`~/.local/bin` is a folder for programs installed just for you, without `sudo`. Your shell finds programs by searching a list of folders called your **`PATH`**. Ubuntu adds `~/.local/bin` to that list, but only in terminals opened after the folder exists. So **open a new terminal** now. (macOS: add `export PATH="$HOME/.local/bin:$PATH"` to `~/.zshrc` and open a new terminal.)

Then, in the new terminal, give Terraform your AWS session and test it:

```bash
terraform version
export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
aws login --profile p0-admin                # if needed
eval "$(aws configure export-credentials --profile p0-admin --format env)"
aws sts get-caller-identity --query Arn --output text
```

`terraform version` may also say a newer version exists. That's expected: the course pins 1.17.2, so ignore the suggestion.

- **Expected result:** the checksum line prints `terraform_1.17.2_linux_amd64.zip: OK` (your OS's name). `terraform version` prints `Terraform v1.17.2`. `get-caller-identity` prints your admin user's ARN, `arn:aws:iam::<account-id>:user/<your-admin-user>`, not `:root` (0.0).
- **Verification command:**

```bash
terraform version | head -1                          # expect: Terraform v1.17.2
command -v terraform                                 # expect: /home/<you>/.local/bin/terraform
[ -n "$AWS_SESSION_TOKEN" ] && echo "temporary credentials loaded"   # expect: temporary credentials loaded
```

- **Teardown command:** none. Terraform stays for the rest of the course. (To remove it: `rm ~/.local/bin/terraform`.)
- **Cost note:** USD 0.

### Lab 2 — The first configuration: init, plan, apply

- **Region:** `us-east-1`.
- **Task:** describe an ECR repository in Terraform, initialise, read the plan, apply it, and look at the state it wrote.

```bash
cd ~/aws-devops-platform && git switch main && git pull
git switch -c feature/terraform-bootstrap
mkdir -p infra/bootstrap && cd infra/bootstrap
```

Create these five files in `infra/bootstrap` (the reference solution has the same files):

`versions.tf`: which Terraform and which provider versions this configuration accepts.

```hcl
terraform {
  # Any 1.17.x CLI; the course installs exactly 1.17.2.
  required_version = "~> 1.17.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.73" # 6.73 or newer 6.x; the exact version is recorded in .terraform.lock.hcl
    }
  }
}
```

`~>` allows the **last** number given to rise: `~> 1.17.0` means 1.17.x but never 1.18; `~> 6.73` means 6.73 or newer, but never 7.0.

`providers.tf`: the AWS provider, its region, and tags added to everything it creates.

```hcl
provider "aws" {
  region = var.region

  # Added to every resource this configuration creates, so you can always find them.
  default_tags {
    tags = {
      course     = "aws-devops-platform"
      phase      = "1"
      managed_by = "terraform"
    }
  }
}
```

`variables.tf`:

```hcl
variable "region" {
  description = "AWS region for the bootstrap resources."
  type        = string
  default     = "us-east-1"
}

variable "repository_name" {
  description = "Name of the ECR repository for the orders-api image."
  type        = string
  default     = "aws-devops-platform"
}
```

`main.tf`: the repository and its lifecycle policy.

```hcl
# The container registry repository that will hold orders-api images.
resource "aws_ecr_repository" "app" {
  name                 = var.repository_name
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }
}

# Keep the 10 newest images; ECR deletes older ones by itself, so storage can't grow forever.
resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep only the 10 most recent images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 10
      }
      action = { type = "expire" }
    }]
  })
}
```

`repository = aws_ecr_repository.app.name` is a **reference**: Terraform sees that the policy depends on the repository and creates them in that order. `jsonencode(…)` turns HCL's `{ key = value }` into the JSON text ECR expects.

`outputs.tf`:

```hcl
output "repository_name" {
  description = "Name of the ECR repository."
  value       = aws_ecr_repository.app.name
}

output "repository_url" {
  description = "Address to tag and push images to: <account>.dkr.ecr.<region>.amazonaws.com/<name>."
  value       = aws_ecr_repository.app.repository_url
}
```

**Pin the provider exactly**, then initialise. Copying the course's lock file means `init` installs exactly the provider version this module was tested with (6.75.0), checked against its recorded checksums, instead of whatever 6.x is newest today:

```bash
cp ~/aws-devops-course/phases/phase-1/04-terraform-intro/solutions/aws-devops-platform/infra/bootstrap/.terraform.lock.hcl .
terraform init
terraform fmt -check && echo "formatted"
terraform validate
```

`terraform fmt` rewrites files into Terraform's standard layout (with `-check` it only reports); `validate` checks the configuration makes sense without contacting AWS. If `fmt -check` lists a file, run `terraform fmt` once to fix it.

**Plan, read, apply:**

```bash
terraform plan
terraform apply          # read the plan it shows again, then type: yes
terraform output
```

**Look at what it remembered, and at the real thing:**

```bash
ls                                   # terraform.tfstate is new
terraform state list
terraform state show aws_ecr_repository.app
aws ecr describe-repositories --repository-names aws-devops-platform \
  --query 'repositories[0].[repositoryName,imageTagMutability,imageScanningConfiguration.scanOnPush]' --output text
ARN="$(aws ecr describe-repositories --repository-names aws-devops-platform --query 'repositories[0].repositoryArn' --output text)"
aws ecr list-tags-for-resource --resource-arn "$ARN" --query 'tags[].[Key,Value]' --output text
```

- **Expected result:**
  - `init` ends with `Terraform has been successfully initialized!` and says it installed `hashicorp/aws v6.75.0`, `(signed by HashiCorp)`. A `.terraform/` folder appears (the downloaded provider: it stays out of Git, see Lab 5).
  - `validate`: `Success! The configuration is valid.`
  - `plan` shows two resources with `+`, and ends `Plan: 2 to add, 0 to change, 0 to destroy.`, with `repository_url = (known after apply)` under `Changes to Outputs`.
  - `apply` ends `Apply complete! Resources: 2 added, 0 changed, 0 destroyed.` and prints `repository_url = "<account-id>.dkr.ecr.us-east-1.amazonaws.com/aws-devops-platform"`.
  - `state list` prints `aws_ecr_lifecycle_policy.app` and `aws_ecr_repository.app`. The CLI shows `aws-devops-platform  MUTABLE  True`, and the tags `course aws-devops-platform`, `managed_by terraform`, `phase 1`.
- **Verification command:**

```bash
terraform plan -detailed-exitcode >/dev/null; echo "plan exit: $?"     # expect: plan exit: 0  (0 = no changes, 2 = changes pending, 1 = error)
aws ecr get-lifecycle-policy --repository-name aws-devops-platform --query 'lifecyclePolicyText' --output text | grep -c imageCountMoreThan   # expect: 1
```

- **Teardown command:** keep it for Labs 3–5 (an empty repository costs nothing). If you stop the module here for good: `terraform destroy` (type `yes`), then `aws ecr describe-repositories --repository-names aws-devops-platform 2>&1 | grep -c RepositoryNotFoundException` (expect: `1`).
- **Cost note:** USD 0 while the repository is empty.

### Lab 3 — Read the plan: change in place, and forced replacement

- **Region:** `us-east-1`.
- **Task:** make two changes and *read* what Terraform would do. Apply only the safe one.

**A change in place.** In `main.tf`, set `scan_on_push = false`, then:

```bash
terraform plan
```

The plan shows `~ update in-place` for the repository and `~ scan_on_push = true -> false`: the same repository, one setting changed. Put it back to `true` and run `terraform plan` again: `No changes. Your infrastructure matches the configuration.`

**A change that replaces.** Don't edit any file; override the variable for one plan only with `-var`:

```bash
terraform plan -var repository_name=orders-images
```

Read it carefully. Both resources show `-/+ … must be replaced`, the `name` line ends `# forces replacement`, and the summary says `2 to add, 0 to change, 2 to destroy`. An ECR repository can't be renamed, so Terraform would **delete** the old one, *with every image in it*, and create a new, empty one. That's why you read plans: a one-word change can be destructive. **Don't apply it.** (If you did by mistake: your repository was empty, so nothing is lost. Run `terraform apply` without `-var` to go back to `aws-devops-platform`.)

- **Expected result:** the in-place plan says `Plan: 0 to add, 1 to change, 0 to destroy.` The rename plan says `Plan: 2 to add, 0 to change, 2 to destroy.` with `# forces replacement` on `name` (repository) and `repository` (lifecycle policy).
- **Verification command:**

```bash
grep -c 'scan_on_push = true' main.tf                    # expect: 1  (put back)
terraform plan -detailed-exitcode >/dev/null; echo $?    # expect: 0
```

- **Teardown command:** nothing was applied, so nothing to undo.
- **Cost note:** USD 0.

### Lab 4 — Drift: a change made outside Terraform

- **Region:** `us-east-1`.
- **Task:** change the repository behind Terraform's back, see `plan` notice it, and let `apply` put it back.

Pretend a colleague "quickly" turned off scanning with the CLI:

```bash
aws ecr put-image-scanning-configuration --repository-name aws-devops-platform \
  --image-scanning-configuration scanOnPush=false
terraform plan
```

Your files say `scan_on_push = true`, the state says `true`, AWS now says `false`. `plan` asks AWS first, finds the difference, and proposes to change it back. Apply it:

```bash
terraform apply          # read it: 1 to change, nothing destroyed. Then: yes
aws ecr describe-repositories --repository-names aws-devops-platform \
  --query 'repositories[0].imageScanningConfiguration.scanOnPush' --output text
```

The lesson isn't "Terraform fixes everything". It's that **changes outside Terraform don't last**: the next `apply` by anyone reverts them. If a change is wanted, it goes in the files, through a pull request.

- **Expected result:** the plan shows `~ update in-place` with `~ scan_on_push = false -> true` and `Plan: 0 to add, 1 to change, 0 to destroy.` After `apply`, the CLI prints `True`.
- **Verification command:**

```bash
terraform plan -detailed-exitcode >/dev/null; echo "plan exit: $?"      # expect: plan exit: 0
```

- **Teardown command:** none: the drift is repaired.
- **Cost note:** USD 0.

### Lab 5 — Destroy, rebuild, commit

- **Region:** `us-east-1`.
- **Task:** prove the configuration can rebuild everything from nothing, then commit it (without state) through a pull request.

```bash
terraform destroy        # read: 2 to destroy. Then: yes
aws ecr describe-repositories --repository-names aws-devops-platform 2>&1 | grep -c RepositoryNotFoundException   # 1: it's gone
terraform apply          # 2 to add. Then: yes
terraform output repository_url
```

**What goes in Git, and what never does.** The `.tf` files and `.terraform.lock.hcl` do. `.terraform/` (hundreds of MB of provider download) and the state files don't. Create `infra/.gitignore`:

```bash
cd ~/aws-devops-platform
cat > infra/.gitignore <<'EOF'
# Terraform: provider downloads, and state (which can hold secrets) never go to Git
.terraform/
*.tfstate
*.tfstate.*
crash.log
EOF
git add infra
git status --short                  # check the list before committing
git commit -m "Terraform bootstrap: ECR repository with lifecycle policy"
git push -u origin feature/terraform-bootstrap
```

Open a pull request. CI from 1.3 runs (its tests and image build don't touch `infra/`) and should be green. Merge with **Create a merge commit**, delete the branch, then:

```bash
git switch main && git pull
git branch -d feature/terraform-bootstrap && git fetch --prune
git ls-remote --heads origin feature/terraform-bootstrap     # expect: no output (deleted on GitHub too)
```

- **Expected result:** `destroy` ends `Destroy complete! Resources: 2 destroyed.`; the repository is gone; `apply` recreates it with the same name and URL. `git status --short` lists `infra/.gitignore` and the six files in `infra/bootstrap/` (`.terraform.lock.hcl`, `main.tf`, `outputs.tf`, `providers.tf`, `variables.tf`, `versions.tf`), and **no** `terraform.tfstate` and nothing under `.terraform/`.
- **Verification command:**

```bash
cd ~/aws-devops-platform
git ls-files infra | sort                       # expect: the 7 files above, nothing else
git ls-files | grep -c tfstate                  # expect: 0
ls infra/bootstrap/terraform.tfstate            # expect: the file is there, locally only
```

- **Teardown command:** none. The repository stays: it's empty (USD 0), and later modules push images to it. Section 9 shows how to remove it if you're stopping.
- **Cost note:** USD 0.

## 7. Debugging lab

- **Region:** `us-east-1`.
- **Scenario:** you've cloned your repo on a new laptop (or deleted the folder by accident) and want to manage the bootstrap again. The `.tf` files are all there. `terraform plan` looks harmless. `terraform apply` fails.
- **How to create the broken state:**

```bash
bash ~/aws-devops-course/phases/phase-1/04-terraform-intro/labs/debug-lost-state/break.sh
```

  This moves your `terraform.tfstate` (and its `.backup`) to `~/adp-tfstate-backup`. Nothing changes in AWS. **Keep that backup until the lab is over.** If you get stuck and want to start the lab again, put it back: `mv ~/adp-tfstate-backup/terraform.tfstate* ~/aws-devops-platform/infra/bootstrap/ && rmdir ~/adp-tfstate-backup`.
- **Symptom you will see:**

```bash
cd ~/aws-devops-platform/infra/bootstrap      # plus the "every new terminal" lines if this is a new terminal
terraform plan          # Plan: 2 to add, 0 to change, 0 to destroy.
terraform apply         # type yes, then:
# Error: creating ECR Repository (aws-devops-platform): … RepositoryAlreadyExistsException: The repository with name
#   'aws-devops-platform' already exists in the registry with id '<account-id>'
```

- **Your task:**
  1. Explain why `plan` wanted to create a repository that obviously exists. (What does Terraform compare your files with?)
  2. Fix it **without** copying the backup back, deleting the real repository, or renaming anything: that's what you'd have to do if the old state were really gone. Use `import` blocks (concepts; docs: https://developer.hashicorp.com/terraform/language/import) for **both** resources. For both, the ID is the repository's name.
  3. Run `terraform plan` and read it before applying: what must it say, and what must it *not* say?
  4. Write one sentence: what was wrong, and which output proved it.
- **Done when:**

```bash
terraform plan -detailed-exitcode >/dev/null; echo "plan exit: $?"      # expect: plan exit: 0  (no changes)
terraform state list                                                    # expect: aws_ecr_lifecycle_policy.app and aws_ecr_repository.app
aws ecr describe-repositories --repository-names aws-devops-platform --query 'repositories[0].createdAt' --output text
# expect: the original creation time from Lab 5, not a new one (nothing was recreated)
```

  Then remove your import file: once a resource is in state, the `import` block has done its job (leaving it does no harm, but it's clutter).
- **Teardown:** `rm -rf ~/adp-tfstate-backup` (the imported state replaces it), then `[ ! -e ~/adp-tfstate-backup ] && echo removed` (expect: `removed`) and `git -C ~/aws-devops-platform status --short` (expect: no output: no import file left behind).

The diagnosis and model explanation are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. 0.6's `build.sh` already created infrastructure from a file. What does Terraform do that the script made you write by hand?
2. In a plan, what do `+`, `~`, `-` and `-/+` mean? Which one should make you stop and read twice, and why?
3. What is `terraform.tfstate` for? Give two reasons it must not go into Git.
4. What does `.terraform.lock.hcl` record, and why *does* it go into Git?
5. Why did `terraform plan -var repository_name=orders-images` propose destroying the repository instead of renaming it?
6. A colleague changed a setting in the console. What will the next `terraform plan` show, and what happens to their change on the next `apply`?
7. After losing state, why does `apply` fail with `RepositoryAlreadyExistsException` rather than quietly adopting the repository? How did you fix it?
8. What does `terraform plan -detailed-exitcode` exit with when there are no changes, when there are changes, and on an error? Why is that useful?

## 9. Teardown

The ECR repository is **kept on purpose**: it's empty, costs USD 0, and later modules push images to it. Run this section only if you're stopping the course (or want to start the module again).

```bash
cd ~/aws-devops-platform/infra/bootstrap
export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
aws login --profile p0-admin                     # if your session has expired
eval "$(aws configure export-credentials --profile p0-admin --format env)"
terraform destroy                      # read the plan: 2 to destroy. Then: yes
```

If `destroy` fails with `RepositoryNotEmptyException`, images were pushed to it after this module. Delete them, check, then run `destroy` again (safe to repeat: the lifecycle policy may already be gone, and Terraform only plans what's left):

```bash
aws ecr list-images --repository-name aws-devops-platform --query imageIds --output json > /tmp/adp-ids.json
aws ecr batch-delete-image --repository-name aws-devops-platform --image-ids file:///tmp/adp-ids.json
aws ecr list-images --repository-name aws-devops-platform --query imageIds --output json     # expect: []
rm /tmp/adp-ids.json
terraform destroy
```

After a successful destroy, the local leftovers can go too (the state file is now empty, and `.terraform/` is the provider download, hundreds of MB): `rm -rf .terraform terraform.tfstate terraform.tfstate.backup`.

**Confirm nothing is left:**

```bash
aws ecr describe-repositories --repository-names aws-devops-platform 2>&1 | grep -c RepositoryNotFoundException   # expect: 1
aws resourcegroupstaggingapi get-resources --tag-filters Key=course,Values=aws-devops-platform Key=phase,Values=1 \
  --query 'ResourceTagMappingList[].ResourceARN' --output json                                                  # expect: [] (if it still lists the repo, wait a minute and rerun: this list lags a little)
[ ! -e ~/adp-tfstate-backup ] && echo "no state backup left"                                                     # expect: no state backup left
```

**Kept either way:** the Terraform CLI in `~/.local/bin`, the committed files in `infra/`, and the merged pull request (history; GitHub doesn't delete PRs).

**If you didn't destroy (the normal case),** also kept: the repository, plus `infra/bootstrap/terraform.tfstate`, `terraform.tfstate.backup` and `.terraform/`. The state file is Terraform's record of the repository: keep the folder (losing it is recoverable, as the debugging lab showed, but it's work). Check the repository is still empty, which is what keeps it at USD 0:

```bash
aws ecr describe-images --repository-name aws-devops-platform --query 'length(imageDetails)'     # expect: 0
```

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-12-12. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** `us-east-1`.
- **Versions:** Terraform 1.17.2 (1.17.3 was the newest release on 2026-12-12; the course pins 1.17.2) · `hashicorp/aws` 6.75.0 (recorded in the reference `.terraform.lock.hcl`, with hashes for every platform; `~> 6.73` allows it) · AWS CLI 2.33.14.
- **Notes (author dry run, not a verification):** on Ubuntu 24.04 with Terraform 1.17.2: `fmt -check`, `init` (installed `hashicorp/aws` 6.75.0, signed by HashiCorp) and `validate` passed on the reference files. Against a local **mock** of AWS (moto 5.2.7, via a provider override file used only for the dry run): `plan` (2 to add), `apply` (2 added; a second plan exit 0), drift after `put-image-scanning-configuration` (`~ scan_on_push = false -> true`, 1 to change), the rename plan (`-/+`, `# forces replacement`, 2 to add / 2 to destroy), the lost-state `apply` failing with `RepositoryAlreadyExistsException`, then the two `import` blocks (`Plan: 2 to import, 0 to add, 0 to change, 0 to destroy.`, `Apply complete! Resources: 2 imported …`, next plan exit 0) and `destroy` (2 destroyed). A mock proves syntax and logic, not real AWS behaviour. **Not run against real AWS:** all of it. Not observed: `aws login` sessions feeding Terraform through `export-credentials`, real ECR tags, the lifecycle-policy text, and timings. Short QA pass (2026-12-12): every Terraform argument checked against the provider docs, import IDs confirmed, ECR storage price confirmed in the AWS price list; basic-scanning "no charge" still unconfirmed in words. A full labs replay by a second agent is still to do.
