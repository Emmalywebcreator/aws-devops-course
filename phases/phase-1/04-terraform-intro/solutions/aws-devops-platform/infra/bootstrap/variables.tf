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
