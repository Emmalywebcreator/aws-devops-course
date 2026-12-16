# 3.6 recovery drill: a throwaway Terraform root whose only resource is free, used to practise restoring
# an older version of a state file from the versioned state bucket (2.2). Never point it at a real env.
#   terraform -chdir=<this folder> init -backend-config="bucket=tfstate-<account-id>-us-east-1"

terraform {
  required_version = "~> 1.17.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.73"
    }
  }

  backend "s3" {
    key          = "labs/state-drill/terraform.tfstate" # its own key: nowhere near envs/*
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = "us-east-1"
  default_tags {
    tags = { course = "aws-devops-platform", phase = "3", env = "state-drill", managed_by = "terraform" }
  }
}

variable "note" {
  description = "Any text: change it to make a new state version."
  type        = string
  default     = "first"
}

# A Standard-tier SSM parameter: free, created and deleted in seconds.
resource "aws_ssm_parameter" "drill" {
  name  = "/aws-devops-platform/state-drill"
  type  = "String"
  value = var.note
}

output "note" {
  value = aws_ssm_parameter.drill.value
}
