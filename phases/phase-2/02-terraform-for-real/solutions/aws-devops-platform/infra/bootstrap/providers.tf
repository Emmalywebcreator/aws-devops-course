provider "aws" {
  region = var.region

  # Added to every resource this configuration creates, so you can always find them.
  default_tags {
    tags = {
      course     = "aws-devops-platform"
      phase      = "1"
      managed_by = "terraform"
    }
  }
}
