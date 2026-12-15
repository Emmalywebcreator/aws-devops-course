variable "env" {
  description = "Environment name, e.g. dev."
  type        = string
}

variable "alb_arn_suffix" {
  description = "The load balancer's ARN suffix (app/orders-dev-alb/...), the dimension ALB metrics use."
  type        = string
}

# Blue/green (2.6): users can be on either target group, and it changes with every release.
variable "target_group_arn_suffix" {
  description = "ARN suffix of the first target group (orders-<env>-tg)."
  type        = string
}

variable "alternate_target_group_arn_suffix" {
  description = "ARN suffix of the second target group (orders-<env>-tg-alt)."
  type        = string
}

variable "log_group_name" {
  description = "The app's log group (/ecs/orders-<env>), for the dashboard's error table."
  type        = string
}

variable "alert_email" {
  description = "Where alarm emails go. Set TF_VAR_alert_email locally and the ALERT_EMAIL secret in GitHub."
  type        = string
  sensitive   = true # keeps the address out of plan output (which CI posts in public run summaries)

  validation {
    condition     = can(regex("^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$", var.alert_email))
    error_message = "alert_email must be an email address (is TF_VAR_alert_email set?)."
  }
}
