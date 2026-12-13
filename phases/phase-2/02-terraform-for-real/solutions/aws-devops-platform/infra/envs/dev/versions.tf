terraform {
  required_version = "~> 1.17.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.73"
    }
  }

  # Remote state: one shared, versioned file per environment, locked while anyone runs plan/apply.
  # The bucket name includes your account ID, so it's given at init time (see the module):
  #   terraform init -backend-config="bucket=tfstate-<account-id>-us-east-1"
  backend "s3" {
    key          = "envs/dev/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
