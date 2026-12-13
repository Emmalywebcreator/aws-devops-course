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
