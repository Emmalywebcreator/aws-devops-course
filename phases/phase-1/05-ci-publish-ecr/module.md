---
phase: "phase-1"
moduleId: "1.5"
title: "CI publishes images to ECR via OIDC"
goal: "Let GitHub Actions push a commit-tagged image to ECR with short-lived OIDC credentials and no stored AWS keys, and prove what the role can and can't do."
timeEstimate: "5-7h"
costEstimate: "<$1"
costAssumptions: "us-east-1; ECR storage USD 0.10/GB-month (AWS price list, checked 2026-12-12); at most 10 images kept by the lifecycle policy, about 0.1 GB each compressed (author's assumption, re-check) → ≤ USD 0.10/month; IAM roles and OIDC providers have no charge; GitHub Free Actions minutes (2,000/month private); skip teardown ≈ $0.001/day (0.3 GB), at most ≈ $0.003/day at the 10-image cap"
lastVerified: null
prerequisites: ["1.4"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "terraform": "1.17.2"
  "hashicorp/aws": "6.75.0"
  "awscli": "2.33.14"
  "aws-actions/configure-aws-credentials": "v6"
  "aws-actions/amazon-ecr-login": "v2"
  "actions/checkout": "v7"
---

# Phase 1 · Module 1.5 — CI publishes images to ECR via OIDC

## 1. Goal

Let GitHub Actions push a commit-tagged image to ECR with short-lived OIDC credentials and no stored AWS keys, and prove what the role can and can't do.

## 2. Prerequisites

- **Modules:** [1.4 Infrastructure as Code intro](../04-terraform-intro/module.md) (`infra/bootstrap` with the ECR repository, applied, with its local state) and [1.3 Continuous integration with GitHub Actions](../03-ci-github-actions/module.md) (`ci.yml` with the `test` and `image` jobs). Also used directly:
  - [0.5 AWS core mental model + CLI](../../phase-0/05-aws-core-cli/module.md): IAM roles, trust policies vs permissions policies, how a request is decided, and why roles beat keys.
  - [0.3 Git & GitHub workflows](../../phase-0/03-git-github/module.md): why credentials must never reach a repo.
- **Tools installed:** Terraform 1.17.2 and the AWS CLI with your `aws login` session (1.4), `git` with the repo's SSH key (1.1).
- **Access:** your AWS account (admin user) and GitHub.
- Update the course clone for the lab files: `git -C ~/aws-devops-course pull`.

## 3. Time estimate

**5–7 hours.**

| Lab | Time |
|---|---|
| 1 — Find the IDs GitHub puts in your OIDC token | 0.5–1 h |
| 2 — The OIDC provider and the `gha-deploy` role, in Terraform | 1.5–2 h |
| 3 — The publish job: push `sha-…` images from `main` | 1–1.5 h |
| 4 — Prove the boundaries: what the role can't do | 0.5–1 h |
| Debugging lab | 1 h |
| Reading the concepts | 0.5 h |

## 4. Cost estimate

**Under USD 1** (a few cents). For the first time, images are *stored*.

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| ECR storage (`aws-devops-platform`) | **yes, per GB-month stored** | USD 0.10 per GB-month (`us-east-1`, AWS price list, checked 2026-12-12: https://aws.amazon.com/ecr/pricing/) | 2–4 images in this module, about 0.1 GB each compressed (author's assumption: check yours in Lab 3) ≈ 0.3 GB | ≈ USD 0.03/month |
| Data transfer **into** ECR (the pushes) | no | no charge for data in (same page) | a few hundred MB | USD 0 |
| IAM OIDC provider, IAM role and inline policy | no | no charge | 1 each | USD 0 |
| GitHub Actions minutes | only while running | GitHub Free: 2,000 minutes/month for private repos (1.3) | about 6 runs × 4–6 minutes (the `publish` job adds a build + push) | USD 0 |

- **Pricing assumptions:** Region `us-east-1`; on-demand; no free tier assumed; ECR price from the AWS price list (2026-12-12); image size is the author's assumption.
- **Total if you follow the teardown steps:** under USD 1 (a few cents for the images while they exist).
- **If you skip teardown: about USD 0.001/day** for 0.3 GB stored (0.3 × 0.10 / 30). The lifecycle policy from 1.4 caps the repository at about 10 images, so the most it can reach at this size is about 1 GB: **USD 0.10/month, ≈ USD 0.003/day**.

## 5. Concepts

> Each concept is short and used straight away in a lab.

### The problem: CI needs AWS access, and keys are the wrong answer

- **Problem it solves:** to push an image to ECR, the CI job must be allowed to call AWS. The old way is an IAM user's access key stored as a GitHub secret. That key never expires, works from anywhere in the world, and you have to remember to rotate and delete it (0.3 showed how leaked keys get abused; 0.4 Lab 6 deleted the one key this course ever made).
- **How it works:** with **OIDC** (OpenID Connect), GitHub and AWS trust each other instead. A **token** here is a small signed message, like an ID card: GitHub signs it, so AWS can check it wasn't faked. Each fact inside it is a **claim** (which repo, which branch, which workflow). Trusting another system's ID cards is called **federated** identity. For each job that asks, GitHub issues a token that lasts minutes. The job hands it to **STS** (Security Token Service, the AWS service that hands out temporary credentials for roles) and asks to assume a role. AWS checks GitHub's signature and the role's trust policy, then returns temporary credentials that expire within an hour. Nothing long-lived is stored anywhere. It's the same "roles, not keys" idea as the EC2 instance role in 0.5, with GitHub in place of EC2.

  ```text
  GitHub Actions job ──(1) "give me a token"──► GitHub's OIDC issuer
          │   ◄── signed token: sub (subject: which repo + branch, next concept)
          │
          └──(2) AssumeRoleWithWebIdentity(role, token)──► AWS STS
                  STS checks: is the token signed by token.actions.githubusercontent.com? (the OIDC provider)
                              does the role's trust policy accept this aud and sub?
              ◄── temporary credentials (≤ 1 hour) ──┘
          (3) docker push with those credentials ──► ECR
  ```

  `AssumeRoleWithWebIdentity` is the STS call that means "here's a token from an outside identity provider: give me this role's credentials".
- **Applied in:** Labs 2 and 3.
- **Sources:** https://docs.github.com/en/actions/concepts/security/openid-connect · https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles_providers_oidc.html

### The trust policy is the security boundary: `aud` and `sub`

- **Problem it solves:** GitHub issues tokens to *every* repository on GitHub. If your role trusted "any GitHub token", anyone's workflow could push to your registry.
- **How it works:** the role's **trust policy** (0.5: *who* may assume it) checks two claims in the token:
  - **`aud`** (audience) must be `sts.amazonaws.com`: the token was meant for AWS.
  - **`sub`** (subject) must match exactly one repo and branch. Repositories created **after 15 July 2026** (yours: 1.1 created it) use an **immutable** subject that includes permanent numeric IDs:

    ```text
    repo:ada@12345678/aws-devops-platform@987654321:ref:refs/heads/main
         ↑owner ↑owner ID  ↑repo name   ↑repo ID      ↑branch
    ```

    Why IDs? Say you delete your repo and someone else creates one with the same name. With names alone, their workflow would match your trust policy. Numeric IDs are never reused, so it can't. Write the trust policy in the format **your** repo sends, or STS refuses with `Not authorized to perform sts:AssumeRoleWithWebIdentity`.

  (Repos created before that date use the older `repo:OWNER/REPO:ref:…` form unless they opt in. You'll meet it in older blog posts, which is exactly the debugging lab.)

  `:ref:refs/heads/main` limits it to workflows running for the `main` branch. A pull request's token has a different subject (ending `:pull_request`), so PRs can't assume this role at all.
- **Applied in:** Labs 1, 2 and 4, and the debugging lab.
- **Source:** https://docs.github.com/en/actions/reference/security/oidc ("Immutable subject claims": "repositories created after July 15, 2026 now use an immutable default subject format that includes both the owner ID and repository ID")

### Least privilege for the role

- **Problem it solves:** a role that can do "anything in ECR" (or worse, `AdministratorAccess`) turns one compromised workflow into a compromised account.
- **How it works:** the **permissions policy** (0.5: *what* it may do) allows exactly what AWS documents for pushing an image: `ecr:GetAuthorizationToken` (to log in; this action can't be limited to one repository, so it's `*`) and six actions on **this one repository's ARN** (five that upload, plus `BatchGetImage`, which `docker push` uses to check the image). It can't delete images, can't touch other repositories, and can't do anything outside ECR. The default deny (0.5) covers everything else.
- **Applied in:** Labs 2 and 4.
- **Source:** https://docs.aws.amazon.com/AmazonECR/latest/userguide/image-push-iam.html

### Image tags that name a commit

- **Problem it solves:** a tag like `latest` says nothing about *what* is inside, and it moves every push (the course rule since 0.1: never `:latest`).
- **How it works:** every image is tagged **`sha-<first 12 characters of the commit>`**, for example `sha-3f9c2a1b7d04`. Given any image in the registry, `git show 3f9c2a1b7d04` shows the exact code inside it, and given any commit, you know which image to look for.
- **Applied in:** Lab 3.

## 6. Labs

> **Region:** `us-east-1`.
>
> **Where:** `~/aws-devops-platform`. Terraform work in `infra/bootstrap`.
>
> **Every new terminal (Labs 2, 4 and the debugging lab):** the same lines as 1.4:
>
> ```bash
> cd ~/aws-devops-platform/infra/bootstrap
> export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
> aws login --profile p0-admin          # if your session has expired
> eval "$(aws configure export-credentials --profile p0-admin --format env)"
> ```
>
> **Reference solution:** `~/aws-devops-course/phases/phase-1/05-ci-publish-ecr/solutions/aws-devops-platform/` (`infra/bootstrap/` and `.github/workflows/ci.yml`).

### Lab 1 — Find the IDs GitHub puts in your OIDC token

- **Region:** none (GitHub only).
- **Task:** get your account's and repo's numeric IDs, which the trust policy needs, by asking a CI run to print them.

Your repo is private, so GitHub's public API won't show its ID. But every workflow run knows both IDs (`github.repository_owner_id` and `github.repository_id`). First, make a branch:

```bash
cd ~/aws-devops-platform && git switch main && git pull
git switch -c feature/publish-ecr
```

Now add this step to the `test` job in `.github/workflows/ci.yml`, just before **Install pinned dependencies** (same indentation as the other steps):

```yaml
      - name: Show the IDs in this repo's OIDC subject (public identifiers, not secrets)
        run: echo "owner=${{ github.repository_owner }} owner_id=${{ github.repository_owner_id }} repo_id=${{ github.repository_id }}"
```

```bash
git commit -am "CI: print the repo's OIDC subject IDs"
git push -u origin feature/publish-ecr
```

Open a pull request. In the **CI / test** job's log, open the new step and copy its line. Then write `infra/bootstrap/terraform.tfvars` (this file sets values for the variables Lab 2 adds; the IDs are public, so it's committed like any other file):

```bash
cd ~/aws-devops-platform/infra/bootstrap
cat > terraform.tfvars <<'EOF'
github_owner    = "<owner from the log>"
github_owner_id = "<owner_id from the log>"
github_repo_id  = "<repo_id from the log>"
EOF
```

Keep the step in `ci.yml`: when OIDC ever fails, it's the first thing to compare with the trust policy.

- **Expected result:** the step prints one line like `owner=your-name owner_id=12345678 repo_id=987654321` (your values). `terraform.tfvars` holds the same three values, with no `<` placeholders left.
- **Verification command:**

```bash
grep -c '<' ~/aws-devops-platform/infra/bootstrap/terraform.tfvars        # expect: 0
grep -cE '^github_(owner|owner_id|repo_id) += "' ~/aws-devops-platform/infra/bootstrap/terraform.tfvars   # expect: 3
```

- **Teardown command:** none: Lab 2 uses the file, and the step stays.
- **Cost note:** one CI run (2–3 minutes of the free allowance).

### Lab 2 — The OIDC provider and the `gha-deploy` role, in Terraform

- **Region:** `us-east-1`.
- **Task:** add three things to `infra/bootstrap`: the OIDC provider (AWS trusts GitHub's tokens), the role (only this repo on `main`), and its permissions (push to this one repository). Read the plan, apply, and inspect the result.

Add four variables to the end of `variables.tf`:

```hcl
variable "github_owner" {
  description = "Your GitHub username (the owner of the aws-devops-platform repo)."
  type        = string
}

variable "github_owner_id" {
  description = "Your GitHub account's numeric ID (CI prints it: owner_id=…)."
  type        = string
}

variable "github_repo" {
  description = "The GitHub repository allowed to use the deploy role."
  type        = string
  default     = "aws-devops-platform"
}

variable "github_repo_id" {
  description = "The repository's numeric ID (CI prints it: repo_id=…)."
  type        = string
}
```

The three without a `default` must be set: Terraform reads them from `terraform.tfvars` automatically (that file name is special).

Create `github-oidc.tf`:

```hcl
# Let AWS trust tokens that GitHub Actions issues (one provider per AWS account).
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
  # No thumbprint_list: for GitHub, IAM validates the certificate with its own trusted CAs.
}

locals {
  # Repos created after 15 July 2026 send this "immutable" subject: names AND numeric IDs.
  github_sub_main = "repo:${var.github_owner}@${var.github_owner_id}/${var.github_repo}@${var.github_repo_id}:ref:refs/heads/main"
}

# Trust policy: WHO may assume the role. Only workflows from this one repo, on main.
data "aws_iam_policy_document" "gha_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [local.github_sub_main]
    }
  }
}

resource "aws_iam_role" "gha_deploy" {
  name                 = "gha-deploy"
  description          = "Assumed by GitHub Actions (OIDC) from ${var.github_owner}/${var.github_repo} on main"
  assume_role_policy   = data.aws_iam_policy_document.gha_trust.json
  max_session_duration = 3600
}

# Permissions policy: WHAT the role may do. Log in to ECR, and push to this one repository.
data "aws_iam_policy_document" "gha_ecr_push" {
  statement {
    sid       = "EcrLogin"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"] # this action has no resource-level permissions
  }

  statement {
    sid = "EcrPushThisRepository"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage",
    ]
    resources = [aws_ecr_repository.app.arn]
  }
}

resource "aws_iam_role_policy" "gha_ecr_push" {
  name   = "ecr-push"
  role   = aws_iam_role.gha_deploy.id
  policy = data.aws_iam_policy_document.gha_ecr_push.json
}
```

Three new pieces of Terraform:
- a **`locals`** block names a value computed once (here, the exact subject string) so you can use it as `local.github_sub_main`. `"${…}"` inside a string fills in a value, like `${{ }}` in a workflow.
- a **`data`** block *reads* or *computes* something instead of creating it. `aws_iam_policy_document` writes IAM policy JSON (0.5) from HCL, so you can't produce invalid JSON, and `.json` gives the result.
- `aws_iam_role_policy` attaches that permissions policy to the role (an inline policy: it lives and dies with the role).
- `principals { type = "Federated" … }` in the trust policy says the caller is an outside identity provider (here, GitHub's OIDC provider), not an AWS user or service (0.5).

Add to the end of `outputs.tf`:

```hcl
output "deploy_role_arn" {
  description = "ARN of the role GitHub Actions assumes; store it as the repo secret AWS_DEPLOY_ROLE_ARN."
  value       = aws_iam_role.gha_deploy.arn
}

output "github_oidc_subject" {
  description = "The exact subject the trust policy accepts."
  value       = local.github_sub_main
}
```

Plan, read, apply:

```bash
terraform fmt -check && terraform validate
terraform plan
terraform apply                # read: 3 to add, 0 to change, 0 to destroy. Then: yes
terraform output
```

**If `apply` fails with `EntityAlreadyExists` on the OIDC provider:** your account already has one for `token.actions.githubusercontent.com` (from another project; only one is allowed per account). Don't delete it: import it with an `import` block (1.4's debugging lab), `id` = its ARN, which `aws iam list-open-id-connect-providers` prints. Then plan and apply again.

Look at what you built:

```bash
aws iam get-role --role-name gha-deploy --query 'Role.AssumeRolePolicyDocument.Statement[0].Condition' --output json
aws iam get-role-policy --role-name gha-deploy --policy-name ecr-push --query 'PolicyDocument.Statement[].[Sid,Resource]' --output json
```

- **Expected result:** `plan` shows `+` for `aws_iam_openid_connect_provider.github`, `aws_iam_role.gha_deploy` and `aws_iam_role_policy.gha_ecr_push`, and `Plan: 3 to add, 0 to change, 0 to destroy.` (the repository is unchanged). It also lists the two `data.aws_iam_policy_document` blocks as `will be read during apply`, because they need the provider's ARN, which doesn't exist yet: normal. `apply` prints `deploy_role_arn = "arn:aws:iam::<account-id>:role/gha-deploy"` and `github_oidc_subject = "repo:<you>@<owner_id>/aws-devops-platform@<repo_id>:ref:refs/heads/main"`. The condition shows `StringEquals` with the `aud` and your exact `sub`; the policy shows `EcrLogin` on `*` and `EcrPushThisRepository` on your repository's ARN only.
- **Verification command:**

```bash
terraform plan -detailed-exitcode >/dev/null; echo "plan exit: $?"                            # expect: plan exit: 0
aws iam list-open-id-connect-providers --query 'length(OpenIDConnectProviderList)'            # expect: 1 (or more if your account had others)
terraform output -raw github_oidc_subject | grep -cE '^repo:[^@/]+@[0-9]+/aws-devops-platform@[0-9]+:ref:refs/heads/main$'   # expect: 1
```

- **Teardown command:** keep it for Labs 3–4 (none of it costs anything). Section 9 removes it if you're stopping.
- **Cost note:** USD 0 (IAM has no charge).

### Lab 3 — The publish job: push `sha-…` images from `main`

- **Region:** `us-east-1`.
- **Task:** store the role ARN as a repository secret, add a `publish` job that runs only for `main`, merge, and find the image in ECR.

**1. The role ARN as a secret** (UI as of 2026-12-12, from GitHub's docs, not click-checked). An ARN isn't a password, but storing it as a secret keeps your account ID out of the logs (GitHub masks secrets in log output):

```bash
terraform -chdir=$HOME/aws-devops-platform/infra/bootstrap output -raw deploy_role_arn; echo
```

On GitHub: your repo → **Settings** → **Secrets and variables** → **Actions** → **New repository secret**. Name: **`AWS_DEPLOY_ROLE_ARN`**, value: the ARN printed above → **Add secret**.

**2. The job.** Add to the end of `.github/workflows/ci.yml` (same indentation as `test:` and `image:`):

```yaml
  publish:
    needs: image
    # Only for commits that reach main (after a merge), never for pull requests.
    if: github.event_name == 'push' && github.ref == 'refs/heads/main'
    runs-on: ubuntu-24.04
    timeout-minutes: 15
    permissions:
      contents: read
      id-token: write # lets this job ask GitHub for an OIDC token
    steps:
      - uses: actions/checkout@v7
      - name: Get temporary AWS credentials (OIDC, no keys)
        uses: aws-actions/configure-aws-credentials@v6
        with:
          role-to-assume: ${{ secrets.AWS_DEPLOY_ROLE_ARN }}
          aws-region: us-east-1
      - name: Log in to ECR
        id: ecr
        uses: aws-actions/amazon-ecr-login@v2
      - name: Build and push the image, tagged with the commit
        env:
          REGISTRY: ${{ steps.ecr.outputs.registry }}
        run: |
          TAG="sha-${GITHUB_SHA::12}"
          IMAGE="$REGISTRY/aws-devops-platform:$TAG"
          docker build -t "$IMAGE" .
          docker push "$IMAGE"
          echo "Pushed \`$IMAGE\`" >> "$GITHUB_STEP_SUMMARY"
```

Reading it:
- `if:` skips the job unless the run was started by a **push to main**. On a pull request it shows as *skipped*.
- `permissions:`: any job with `id-token: write` can ask for an OIDC token. Giving it only to `publish` means `test` and `image`, which run whatever code a pull request brings, can never ask. Job-level `permissions:` **replaces** the workflow's for this job only (unset ones become `none`), which is why it repeats `contents: read`.
- `configure-aws-credentials` does steps (1) and (2) of the concept diagram: gets the token, calls STS, and puts the temporary credentials in the job's environment. `amazon-ecr-login` runs the equivalent of `docker login` for your registry and outputs its address.
- `${GITHUB_SHA::12}` is shell for "the first 12 characters of `$GITHUB_SHA`" (the commit being built). `$GITHUB_STEP_SUMMARY` is a file GitHub shows on the run's summary page.

**3. Commit everything, merge, watch.**

```bash
cd ~/aws-devops-platform
git add .github/workflows/ci.yml infra/bootstrap
git status --short          # ci.yml, variables.tf, github-oidc.tf, outputs.tf, terraform.tfvars; never terraform.tfstate
git commit -m "Publish sha-tagged images to ECR from main via OIDC"
git push
```

On the pull request: **CI / test** and **CI / image** run; **CI / publish** shows as **skipped** (it's a PR). Merge with **Create a merge commit** and delete the branch. The merge is a push to `main`: open that run in the **Actions** tab and watch `publish`.

```bash
git switch main && git pull
git branch -d feature/publish-ecr && git fetch --prune
git branch -a --list '*publish-ecr'          # expect: no output
EXPECTED="sha-$(git rev-parse HEAD | cut -c1-12)"; echo "$EXPECTED"
aws ecr describe-images --repository-name aws-devops-platform \
  --query 'imageDetails[].[imageTags[0],imagePushedAt,imageSizeInBytes]' --output text
```

- **Expected result:** on `main`, all three jobs are green. In `publish`, the credentials step logs that it assumed `gha-deploy` (no keys anywhere), the push step ends with a `digest: sha256:…` line, and the run summary says `Pushed <account-id>.dkr.ecr.us-east-1.amazonaws.com/aws-devops-platform:sha-…` (the account ID may appear as `***`, masked). `describe-images` lists one image whose tag equals `$EXPECTED` (the merge commit), with its push time and size in bytes (compressed: around 70,000,000–100,000,000, i.e. 70–100 MB; that's the "about 0.1 GB" in the cost table).
- **Verification command:**

```bash
aws ecr describe-images --repository-name aws-devops-platform --image-ids imageTag="$EXPECTED" \
  --query 'imageDetails[0].imageTags[0]' --output text                                    # expect: the same sha-… as $EXPECTED
aws ecr describe-images --repository-name aws-devops-platform --query 'imageDetails[0].imageScanStatus.status' --output text   # expect: COMPLETE (scan on push, after a minute)
git ls-files infra/bootstrap | grep -c tfstate                                             # expect: 0
```

- **Teardown command:** keep the image for now (USD ≈ 0.01/month). Section 9 removes images if you're stopping.
- **Cost note:** about 0.1 GB stored per image: USD 0.01/month each.

### Lab 4 — Prove the boundaries: what the role can't do

- **Region:** `us-east-1`.
- **Task:** use IAM's policy simulator to show that the role can push to *this* repository and nothing else, and look at the trust policy's limits.

`aws iam simulate-principal-policy` asks IAM "would this role be allowed to do X on Y?" using its real policies, without doing anything (0.5 used `simulate-custom-policy` the same way):

```bash
ROLE_ARN="$(terraform -chdir=$HOME/aws-devops-platform/infra/bootstrap output -raw deploy_role_arn)"
REPO_ARN="$(aws ecr describe-repositories --repository-names aws-devops-platform --query 'repositories[0].repositoryArn' --output text)"
OTHER_ARN="${REPO_ARN%/*}/some-other-repo"          # same account and region, a repository name that isn't yours

aws iam simulate-principal-policy --policy-source-arn "$ROLE_ARN" \
  --action-names ecr:PutImage ecr:BatchDeleteImage ecr:DeleteRepository --resource-arns "$REPO_ARN" \
  --query 'EvaluationResults[].[EvalActionName,EvalDecision]' --output text
aws iam simulate-principal-policy --policy-source-arn "$ROLE_ARN" \
  --action-names ecr:PutImage --resource-arns "$OTHER_ARN" \
  --query 'EvaluationResults[].[EvalActionName,EvalDecision]' --output text
aws iam simulate-principal-policy --policy-source-arn "$ROLE_ARN" \
  --action-names s3:ListAllMyBuckets iam:CreateUser \
  --query 'EvaluationResults[].[EvalActionName,EvalDecision]' --output text
```

`${REPO_ARN%/*}` is shell for "`$REPO_ARN` with the last `/…` part removed".

Then the trust side. You can't fake a GitHub token from your laptop (that's the point), so read the policy and reason about it: which runs can get credentials?

```bash
aws iam get-role --role-name gha-deploy --query 'Role.AssumeRolePolicyDocument.Statement[0].Condition.StringEquals' --output json
```

- **Expected result:**

```text
ecr:PutImage            allowed
ecr:BatchDeleteImage    implicitDeny
ecr:DeleteRepository    implicitDeny
ecr:PutImage            implicitDeny        (some-other-repo)
s3:ListAllMyBuckets     implicitDeny
iam:CreateUser          implicitDeny
```

  `implicitDeny` is the default deny from 0.5: nothing allows it. The trust condition shows `aud` = `sts.amazonaws.com` and `sub` = your repo with its IDs, `:ref:refs/heads/main`. So: a pull request (subject `…:pull_request`), another branch (`…:ref:refs/heads/feature/x`), a fork, or any other repository gets **no** credentials at all.
- **Verification command:** the six results above match. Write one sentence in your notes: "if someone got code running in a `publish` job on `main`, the worst they could do is …".
- **Teardown command:** nothing to undo (the simulator changes nothing).
- **Cost note:** USD 0.

## 7. Debugging lab

- **Region:** `us-east-1`.
- **Scenario:** a teammate "tidied up" the `gha-deploy` trust policy by hand in the console, copying the subject from a blog post. The next run on `main` fails in `publish`, and nothing in the repo changed.
- **How to create the broken state:** with the "every new terminal" lines done:

```bash
bash ~/aws-devops-course/phases/phase-1/05-ci-publish-ecr/labs/debug-oidc/break.sh
```

  Then on GitHub (UI as of 2026-12-12): **Actions** → the latest **CI** run on `main` → **Re-run all jobs**.
- **Symptom you will see:** `test` and `image` pass; `publish` fails at **Get temporary AWS credentials** with an error containing `Not authorized to perform sts:AssumeRoleWithWebIdentity`.
- **Your task:**
  1. What does that error mean, and which of the two policies (trust or permissions) is involved? (Hint: did the job get as far as calling ECR?)
  2. Compare what GitHub sent with what the role accepts: the **Show the IDs…** step's log line, and `aws iam get-role --role-name gha-deploy --query 'Role.AssumeRolePolicyDocument.Statement[0].Condition' --output json`. Find the difference.
  3. Which tool from 1.4 shows you the difference *without* reading JSON by eye, and fixes it?
  4. Write one sentence: what was wrong, and which output proved it.
- **Done when:**

```bash
terraform -chdir=$HOME/aws-devops-platform/infra/bootstrap plan -detailed-exitcode >/dev/null; echo "plan exit: $?"   # expect: plan exit: 0
aws iam get-role --role-name gha-deploy --query 'Role.AssumeRolePolicyDocument.Statement[0].Condition.StringEquals' --output text | grep -cE '@[0-9]+/'   # expect: 1
```

  and **Re-run failed jobs** on that run turns `publish` green.
- **Teardown:** the fix *is* the teardown. Confirm nothing else drifted: the first "Done when" command (plan exit 0).

The diagnosis and model explanation are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. Why is an OIDC role better than an access key stored as a GitHub secret? Name three differences.
2. What do the `aud` and `sub` conditions each protect against?
3. Your repo was created in 2026. Why does its subject contain `@<number>` parts, and what fails if the trust policy leaves them out?
4. A pull request runs the same workflow. Why can't it get AWS credentials from `gha-deploy`? Name the two things that stop it.
5. Why is `ecr:GetAuthorizationToken` allowed on `*` while the push actions are limited to one ARN?
6. What does `permissions: id-token: write` on the `publish` job allow, and why is it set on that job only?
7. Given the image tag `sha-3f9c2a1b7d04`, how do you find the exact code inside it?
8. `publish` fails with `Not authorized to perform sts:AssumeRoleWithWebIdentity`. Is the problem in the trust policy or the permissions policy? What error would you expect if it were the other one?

## 9. Teardown

**Kept on purpose:** the OIDC provider, the `gha-deploy` role, the repository and its images, the `AWS_DEPLOY_ROLE_ARN` secret, the `publish` job and the **Show the IDs…** step in `ci.yml`, and `infra/bootstrap/terraform.tfvars` (public IDs). The next modules use them, and only the images cost anything (a few cents a month, capped by the lifecycle policy). Run this section only if you're stopping the course, **in this order**:

**1. Remove the `publish` job first** (otherwise every push to `main` fails at the credentials step once the role is gone): delete the `publish:` job from `.github/workflows/ci.yml` on a branch, open a pull request and merge it. Then, on GitHub (UI as of 2026-12-12): **Settings** → **Secrets and variables** → **Actions** → delete `AWS_DEPLOY_ROLE_ARN`; the list then shows no repository secrets.

**2. Was the OIDC provider imported from another project** (Lab 2's `EntityAlreadyExists` note)? Then tell Terraform to forget it *before* destroying, so another project's provider isn't deleted:

```bash
cd ~/aws-devops-platform/infra/bootstrap
terraform state rm aws_iam_openid_connect_provider.github     # ONLY if you imported it
```

**3. Delete the images, then everything Terraform manages:**

```bash
cd ~/aws-devops-platform/infra/bootstrap
export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
aws login --profile p0-admin          # if needed
eval "$(aws configure export-credentials --profile p0-admin --format env)"

aws ecr list-images --repository-name aws-devops-platform --query imageIds --output json > /tmp/adp-ids.json 2>/dev/null || echo '[]' > /tmp/adp-ids.json
[ "$(tr -d '[:space:]' < /tmp/adp-ids.json)" != "[]" ] && aws ecr batch-delete-image --repository-name aws-devops-platform --image-ids file:///tmp/adp-ids.json
rm -f /tmp/adp-ids.json

terraform destroy                     # read: 5 to destroy (4 if you ran step 2). Then: yes
```

**Confirm nothing is left** (after a destroy):

```bash
aws iam get-role --role-name gha-deploy 2>&1 | grep -c NoSuchEntity                                                   # expect: 1
aws ecr describe-repositories --repository-names aws-devops-platform 2>&1 | grep -c RepositoryNotFoundException       # expect: 1
aws iam list-open-id-connect-providers --query "OpenIDConnectProviderList[?contains(Arn,'token.actions.githubusercontent.com')].Arn" --output text   # expect: no output (unless it belongs to another project)
aws resourcegroupstaggingapi get-resources --tag-filters Key=course,Values=aws-devops-platform Key=phase,Values=1 \
  --query 'ResourceTagMappingList[].ResourceARN' --output json                                                        # expect: [] (rerun after a minute if it lags)
```

Also confirm the workflow no longer needs the role: `grep -c 'AWS_DEPLOY_ROLE_ARN' ~/aws-devops-platform/.github/workflows/ci.yml` (expect: `0`, on `main` after step 1's merge).

**If you didn't destroy (the normal case),** check what's stored, since images are the only thing that bills: `aws ecr describe-images --repository-name aws-devops-platform --query 'length(imageDetails)'` (expect: a small number, about 10 at most; the lifecycle policy runs in the background, so it can briefly be higher right after a push).

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-12-12. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** `us-east-1`.
- **Versions:** Terraform 1.17.2 · `hashicorp/aws` 6.75.0 (lock file from 1.4) · AWS CLI 2.33.14 · `aws-actions/configure-aws-credentials@v6` (v6.3.2, Node 24; inputs `role-to-assume`, `aws-region` checked in its `action.yml`) · `aws-actions/amazon-ecr-login@v2` (v2.2.1; output `registry`) · `actions/checkout@v7` · runner `ubuntu-24.04`.
- **Facts checked in docs (2026-12-12):** GitHub's immutable subject format and the 15 July 2026 cut-off (OIDC reference, "Immutable subject claims"); `github.repository_id` / `github.repository_owner_id` contexts; `id-token: write`; the provider's `thumbprint_list` being optional and unused for GitHub (aws provider docs for `aws_iam_openid_connect_provider`); ECR storage price (AWS price list).
- **Notes (author dry run, not a verification):** `terraform fmt -check` and `validate` passed on the reference files; `init` reused `hashicorp/aws` 6.75.0 from the lock file. Against a local **mock** of AWS (moto 5.2.7; provider override file used only for the dry run) with test IDs: `apply` created the provider, role and inline policy (the trust condition and the policy's `Sid`/`Resource` came out exactly as Lab 2 shows; the subject output was `repo:learner@12345678/aws-devops-platform@987654321:ref:refs/heads/main`), the next plan exited 0; the debugging lab's `break.sh` stripped the IDs, `terraform plan` showed the `sub` change as `~ update in-place` (1 to change), and `apply` restored it. `ci.yml` parses as YAML. **Not done:** any GitHub Actions run (so OIDC itself, the push and the job summary are unobserved), any real AWS call, the IAM policy simulator results in Lab 4 (the mock doesn't implement `simulate-principal-policy`), macOS, and a run by a human.
