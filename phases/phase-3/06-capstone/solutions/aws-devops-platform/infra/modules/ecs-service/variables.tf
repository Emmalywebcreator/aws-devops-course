variable "env" {
  description = "Environment name, used in resource names (e.g. dev)."
  type        = string
}

variable "image_uri" {
  description = "Full image address, <registry>/<repo>:<tag>."
  type        = string
}

variable "desired_count" {
  description = "How many tasks the service keeps running."
  type        = number
  default     = 1
}

variable "cpu" {
  description = "Task CPU units (256 = 0.25 vCPU)."
  type        = number
  default     = 256
}

variable "memory" {
  description = "Task memory in MiB."
  type        = number
  default     = 512
}

variable "container_env" {
  description = "Plain environment variables for the container (not secrets)."
  type        = map(string)
  default     = {}
}

variable "container_secrets" {
  description = "Secret environment variables: name -> Secrets Manager secret ARN. The execution role may read exactly these."
  type        = map(string)
  default     = {}
}

variable "vpc_id" {
  description = "VPC to run in (from the network module)."
  type        = string
}

variable "public_subnet_ids" {
  description = "Two public subnets in two AZs (from the network module)."
  type        = list(string)
}

variable "test_listener_port" {
  description = "ALB port that reaches the NEW version during a blue/green deployment (2.6)."
  type        = number
  default     = 8080
}

variable "bake_time_minutes" {
  description = "Minutes the old version keeps running after users are moved to the new one (2.6)."
  type        = number
  default     = 5
}

variable "require_approval" {
  description = "Pause every deployment after test traffic until a person continues or rolls back (2.6)."
  type        = bool
  default     = true
}

variable "approval_timeout_minutes" {
  description = "Minutes to wait for that decision before rolling back by itself (2.6)."
  type        = number
  default     = 15
}

variable "enable_tracing" {
  description = "3.3: add the ADOT collector sidecar, let the task role write to X-Ray, and set OTEL_ENABLED=1."
  type        = bool
  default     = false
}

variable "certificate_arn" {
  description = "3.6 HTTPS track: an issued ACM certificate. Set: users come in on 443 and port 80 redirects. Empty: HTTP only, as before."
  type        = string
  default     = ""
}
