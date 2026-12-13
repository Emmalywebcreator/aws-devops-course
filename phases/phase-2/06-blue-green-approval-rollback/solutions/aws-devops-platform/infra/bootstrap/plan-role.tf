# gha-plan: the role pull requests and the drift check use (2.4). It can READ everything Terraform needs to
# plan dev, and take the state lock. It can't change any resource, and it can't write the state.
#
# Why a second role: a pull request's workflow runs the code ON THAT BRANCH, before anyone has reviewed it.
# Anyone who can push a branch could change the workflow and run their own commands as this role. So it
# gets nothing that could change your account. gha-deploy stays main-only.

locals {
  # GitHub's subject for a workflow run triggered by a pull request (immutable form, as in github-oidc.tf).
  github_sub_pull_request = "repo:${var.github_owner}@${var.github_owner_id}/${var.github_repo}@${var.github_repo_id}:pull_request"
}

data "aws_iam_policy_document" "gha_plan_trust" {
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

    # Pull requests (the plan job) and main (the scheduled drift check), from this one repository.
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [local.github_sub_pull_request, local.github_sub_main]
    }
  }
}

resource "aws_iam_role" "gha_plan" {
  name                 = "gha-plan"
  description          = "Read-only Terraform plan for ${var.github_owner}/${var.github_repo}: pull requests and drift checks"
  assume_role_policy   = data.aws_iam_policy_document.gha_plan_trust.json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "gha_plan_dev" {
  statement {
    sid       = "StateBucketList"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.tfstate.arn]
  }
  # Read dev's state, but never write it: a plan doesn't change state.
  statement {
    sid       = "DevStateRead"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.tfstate.arn}/${local.dev_state_key}"]
  }
  # Take and release the lock, so a plan never reads the state while an apply is halfway through writing it.
  statement {
    sid       = "DevLock"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.tfstate.arn}/${local.dev_state_key}.tflock"]
  }
  statement {
    sid       = "ReadForPlan"
    actions   = local.terraform_read_actions
    resources = ["*"] # Describe/List calls don't support resource-level permissions
  }
}

resource "aws_iam_role_policy" "gha_plan_dev" {
  name   = "plan-dev"
  role   = aws_iam_role.gha_plan.id
  policy = data.aws_iam_policy_document.gha_plan_dev.json
}
