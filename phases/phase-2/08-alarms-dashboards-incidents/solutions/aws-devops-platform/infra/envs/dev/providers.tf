provider "aws" {
  region = var.region

  default_tags {
    tags = {
      course     = "aws-devops-platform"
      phase      = "2"
      env        = var.env
      managed_by = "terraform"
    }
  }
}
