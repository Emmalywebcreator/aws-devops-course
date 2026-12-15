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
