terraform {
  # Any 1.17.x CLI; the course installs exactly 1.17.2.
  required_version = "~> 1.17.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.73" # 6.73 or newer 6.x; the exact version is recorded in .terraform.lock.hcl
    }
  }
}
