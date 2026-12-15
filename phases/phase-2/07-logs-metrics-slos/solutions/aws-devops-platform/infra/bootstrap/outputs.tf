output "repository_name" {
  description = "Name of the ECR repository."
  value       = aws_ecr_repository.app.name
}

output "repository_url" {
  description = "Address to tag and push images to: <account>.dkr.ecr.<region>.amazonaws.com/<name>."
  value       = aws_ecr_repository.app.repository_url
}

output "deploy_role_arn" {
  description = "ARN of the role GitHub Actions assumes; store it as the repo secret AWS_DEPLOY_ROLE_ARN."
  value       = aws_iam_role.gha_deploy.arn
}

output "github_oidc_subject" {
  description = "The exact subject the trust policy accepts."
  value       = local.github_sub_main
}

output "state_bucket" {
  description = "S3 bucket holding every environment's Terraform state."
  value       = aws_s3_bucket.tfstate.bucket
}

output "plan_role_arn" {
  description = "ARN of the read-only role for pull-request plans and drift checks; store it as the repo secret AWS_PLAN_ROLE_ARN."
  value       = aws_iam_role.gha_plan.arn
}
