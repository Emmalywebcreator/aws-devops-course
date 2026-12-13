# Solution · 2.4 debugging lab: "the plan job can't get AWS credentials"

> Not linked from the module. Try it first.

## The cause

The teammate removed the `…:pull_request` subject from `gha-plan`'s trust policy, leaving only `…:ref:refs/heads/main` (like `gha-deploy`). A workflow started by a pull request gets a token whose subject ends in `:pull_request`, not in a branch ref. STS compares that subject with the trust policy, finds no match, and refuses. The drift check runs on `main`, so its token still matches: same role, two subjects, one of them gone.

## Diagnosis path

**1. Read the failing step.** It's **Get temporary AWS credentials**, before any Terraform: `Not authorized to perform sts:AssumeRoleWithWebIdentity`. That's a *trust* problem (who may assume the role), not a *permissions* problem (what the role may do): with a permissions problem, the credentials step would pass and Terraform would fail later with `AccessDenied`.

**2. What the token says.** From 1.5: the subject has the repo's names and IDs, then the trigger. On `main`: `…:ref:refs/heads/main`. From a pull request: `…:pull_request`.

**3. What the trust policy accepts now:**

```bash
aws iam get-role --role-name gha-plan --query 'Role.AssumeRolePolicyDocument.Statement[0].Condition' --output json
#   "token.actions.githubusercontent.com:sub": "repo:<you>@<id>/aws-devops-platform@<id>:ref:refs/heads/main"
```

Only one subject, and no `:pull_request`.

**4. Compare with the code** (drift, 1.4 and the concepts):

```bash
terraform -chdir=infra/bootstrap plan
#   ~ resource "aws_iam_role" "gha_plan" {
#       ~ assume_role_policy = jsonencode( … + "repo:…:pull_request" … )
#   Plan: 0 to add, 1 to change, 0 to destroy.
```

## The fix

```bash
terraform -chdir=infra/bootstrap apply        # restores both subjects, exactly as plan-role.tf says
```

Then **Re-run failed jobs** on the pull request: `plan` gets credentials and runs.

**Not fixes:**
- Using `StringLike` with `repo:…:*`: it works, and it lets **any** trigger in the repo assume the role, including other branches and future event types. Name the subjects you mean.
- Switching the plan job to `AWS_DEPLOY_ROLE_ARN`: it fails the same way (deploy is `main`-only), and if you "fixed" that too, unreviewed branches could deploy.
- Editing the trust policy back in the console: works today, drift tomorrow.

## Model explanation

`gha-plan`'s trust policy had lost its `:pull_request` subject (changed by hand), so STS refused the pull request's token (`Not authorized to perform sts:AssumeRoleWithWebIdentity` at the credentials step; `aws iam get-role` showed only the `main` subject and `terraform plan` on `bootstrap` showed the missing one); `terraform apply` restored it and the re-run planned.
