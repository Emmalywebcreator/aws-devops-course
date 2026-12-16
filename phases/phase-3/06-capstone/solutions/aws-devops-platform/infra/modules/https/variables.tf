variable "env" {
  description = "Environment name: the certificate is for <env>.<domain_name>."
  type        = string
}

variable "domain_name" {
  description = "Your domain, e.g. example.com. Its Route 53 hosted zone must already exist."
  type        = string
}
