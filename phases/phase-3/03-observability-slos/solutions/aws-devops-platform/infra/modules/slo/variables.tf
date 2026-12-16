variable "env" {
  description = "Environment name."
  type        = string
}

variable "alb_arn_suffix" {
  description = "The load balancer's ARN suffix (ecs-service output): the metrics' LoadBalancer dimension."
  type        = string
}

variable "alerts_topic_arn" {
  description = "SNS topic the pages go to (monitoring output, 2.8)."
  type        = string
}

variable "slo_target" {
  description = "Availability SLO: the share of requests that must not be 5xx (docs/slo.md, 2.7)."
  type        = number
  default     = 0.995
}

# Window lengths in seconds. Defaults are the SRE-workbook values; dev shortens the fast pair (lab mode).
variable "fast_long_seconds" {
  type    = number
  default = 3600 # 1 h
}

variable "fast_short_seconds" {
  type    = number
  default = 300 # 5 min
}

variable "slow_long_seconds" {
  type    = number
  default = 21600 # 6 h
}

variable "slow_short_seconds" {
  type    = number
  default = 1800 # 30 min
}
