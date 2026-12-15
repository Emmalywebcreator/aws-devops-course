# What CI may do when it deploys dev (the gha-deploy role from 1.5 already pushes images).
# Rule: CI may ROLL OUT the app (new task definition, update the service) and read everything Terraform
# refreshes. It may NOT create, change or delete infrastructure: a change to the network, the load balancer,
# security groups or roles is applied by a person, and fails in CI with AccessDenied.

locals {
  dev_state_key = "envs/dev/terraform.tfstate"

  # Everything Terraform reads when it refreshes the dev environment. Shared by gha-deploy and gha-plan (2.4).
  terraform_read_actions = [
    "ec2:Describe*",
    "elasticloadbalancing:Describe*",
    "ecs:Describe*",
    "ecs:List*",
    "logs:DescribeLogGroups",
    "logs:ListTagsForResource",
    "logs:ListTagsLogGroup",
    "iam:GetRole",
    "iam:GetRolePolicy",
    "iam:ListRolePolicies",
    "iam:ListAttachedRolePolicies",
    "iam:ListRoleTags",
    "ecr:DescribeRepositories",
    "ecr:DescribeImages", # the aws_ecr_repository data source lists the repository's images
    "ecr:ListTagsForResource",
    "cloudwatch:DescribeAlarms", # the deploy alarm (2.6)
    "cloudwatch:ListTagsForResource",
    "cloudwatch:GetDashboard", # monitoring (2.8): the dashboard...
    "sns:GetTopicAttributes",  # ...the alerts topic...
    "sns:ListTagsForResource",
    "sns:GetSubscriptionAttributes", # ...and its email subscription
  ]
}

data "aws_iam_policy_document" "gha_deploy_dev" {
  # Terraform state: read and write dev's state, and create/delete its lock object.
  statement {
    sid       = "StateBucketList"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.tfstate.arn]
  }
  statement {
    sid       = "DevStateAndLock"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.tfstate.arn}/${local.dev_state_key}", "${aws_s3_bucket.tfstate.arn}/${local.dev_state_key}.tflock"]
  }

  # Refresh: read every kind of resource the dev environment contains.
  statement {
    sid       = "ReadForPlan"
    actions   = local.terraform_read_actions
    resources = ["*"] # Describe/List calls don't support resource-level permissions
  }

  # Roll out: register a new task definition (with its tags) and retire the old one.
  statement {
    sid       = "TaskDefinitions"
    actions   = ["ecs:RegisterTaskDefinition", "ecs:DeregisterTaskDefinition", "ecs:TagResource"]
    resources = ["*"] # RegisterTaskDefinition doesn't support resource-level permissions
  }
  # …and point the one dev service at it.
  statement {
    sid       = "UpdateDevService"
    actions   = ["ecs:UpdateService"]
    resources = ["arn:aws:ecs:${var.region}:${data.aws_caller_identity.current.account_id}:service/orders-dev/orders-api"]
  }
  # A task definition names two roles; registering it means handing them to ECS (PassRole), and only to ECS.
  statement {
    sid     = "PassDevTaskRolesToEcs"
    actions = ["iam:PassRole"]
    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/orders-dev-task-exec",
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/orders-dev-task",
    ]
    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["ecs-tasks.amazonaws.com"]
    }
  }
}

# Blue/green (2.6): the service names an infrastructure role that ECS uses to move traffic. Updating the
# service hands that role to ECS, so it needs PassRole too, and only to ECS itself.
data "aws_iam_policy_document" "gha_deploy_dev_bluegreen" {
  source_policy_documents = [data.aws_iam_policy_document.gha_deploy_dev.json]
  statement {
    sid       = "PassDevInfraRoleToEcs"
    actions   = ["iam:PassRole"]
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/orders-dev-ecs-infra"]
    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["ecs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role_policy" "gha_deploy_dev" {
  name   = "deploy-dev"
  role   = aws_iam_role.gha_deploy.id
  policy = data.aws_iam_policy_document.gha_deploy_dev_bluegreen.json
}
