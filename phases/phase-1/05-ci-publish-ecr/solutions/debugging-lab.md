# Solution · 1.5 debugging lab: "Not authorized to perform sts:AssumeRoleWithWebIdentity"

> Not linked from the module. Try it first.

## The cause

The teammate replaced the trust policy's subject with the **old** format, `repo:OWNER/REPO:ref:refs/heads/main`, without the numeric IDs. Your repo was created after 15 July 2026, so GitHub sends the **immutable** format, `repo:OWNER@OWNER-ID/REPO@REPO-ID:ref:refs/heads/main`. `StringEquals` needs an exact match; the two strings differ, so STS refuses to issue credentials.

## Diagnosis path

**1. Which policy?** The failure is at **Get temporary AWS credentials**, before any ECR call. `AssumeRoleWithWebIdentity` is the call that *becomes* the role, and the **trust policy** decides who may do that. A permissions-policy problem would come later, at the push, as an ECR `AccessDenied`… `not authorized to perform: ecr:PutImage` error, after the role was assumed successfully.

**2. What GitHub sent vs what the role accepts.** The **Show the IDs…** step prints `owner=you owner_id=12345678 repo_id=987654321`, so the token's subject is `repo:you@12345678/aws-devops-platform@987654321:ref:refs/heads/main`. The role now says:

```bash
aws iam get-role --role-name gha-deploy --query 'Role.AssumeRolePolicyDocument.Statement[0].Condition' --output json
```

```json
{ "StringEquals": {
    "token.actions.githubusercontent.com:aud": "sts.amazonaws.com",
    "token.actions.githubusercontent.com:sub": "repo:you/aws-devops-platform:ref:refs/heads/main" } }
```

The `@12345678` and `@987654321` are missing.

**3. Let Terraform show it.** This is drift (1.4 Lab 4): someone changed a Terraform-managed resource outside Terraform.

```bash
cd ~/aws-devops-platform/infra/bootstrap
terraform plan
```

The plan shows `~ update in-place` on `aws_iam_role.gha_deploy`, with the `assume_role_policy` diff: `"repo:you/aws-devops-platform:…"` → `"repo:you@12345678/aws-devops-platform@987654321:…"`.

## The fix

```bash
terraform apply          # 1 to change. Then: yes
```

Then on GitHub: the failed run → **Re-run failed jobs**. `publish` assumes the role and pushes.

**Not a fix:** loosening the condition to `StringLike` with wildcards (`repo:you*`, or `repo:*/aws-devops-platform:*`). It "works", but it would also accept tokens from other repositories whose names match, which is exactly what the immutable IDs exist to prevent. And editing the policy by hand again just moves the drift.

## Model explanation

The trust policy's `sub` condition had been changed by hand to the old `repo:OWNER/REPO:…` format, but this repo's tokens carry the immutable `repo:OWNER@ID/REPO@ID:…` subject, so STS refused `AssumeRoleWithWebIdentity` (the error came at the credentials step, and `terraform plan` showed the `assume_role_policy` drift); `terraform apply` restored the exact subject and the re-run published the image.
