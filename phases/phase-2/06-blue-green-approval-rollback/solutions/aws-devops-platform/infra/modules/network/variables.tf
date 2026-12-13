variable "env" {
  description = "Environment name, used in resource names (e.g. dev)."
  type        = string
}

variable "cidr_block" {
  description = "Address block for the VPC; the two public subnets are carved from it."
  type        = string
  default     = "10.0.0.0/16"
}
