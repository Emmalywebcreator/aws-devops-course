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

variable "failure_flags" {
  description = "Failure flags for a drill (2.6): FAIL_HEALTH, SLOW_MS, ERROR_RATE. Empty = a normal release."
  type        = map(string)
  default     = {}
}

variable "require_approval" {
  description = "Pause each deployment for a person's approval after test traffic (2.6)."
  type        = bool
  default     = true
}

variable "alert_email" {
  description = "Where alarm emails go (2.8). Locally: export TF_VAR_alert_email=you@example.com. CI: the ALERT_EMAIL secret."
  type        = string
  sensitive   = true
}
