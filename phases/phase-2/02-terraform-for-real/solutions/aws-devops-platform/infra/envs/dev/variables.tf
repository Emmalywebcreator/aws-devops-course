variable "region" {
  description = "AWS region."
  type        = string
  default     = "us-east-1"
}

variable "env" {
  description = "Environment name."
  type        = string
  default     = "dev"
}

variable "image_tag" {
  description = "Image tag to deploy, e.g. sha-0123456789ab (must exist in ECR)."
  type        = string
}

variable "desired_count" {
  description = "How many tasks to run."
  type        = number
  default     = 1
}
