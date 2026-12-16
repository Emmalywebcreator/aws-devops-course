mock_provider "aws" {
  mock_data "aws_route53_zone" {
    defaults = { zone_id = "Z0000000000TEST" }
  }
  mock_data "aws_ecr_repository" {
    defaults = { repository_url = "111122223333.dkr.ecr.us-east-1.amazonaws.com/aws-devops-platform" }
  }
  mock_data "aws_availability_zones" {
    defaults = { names = ["us-east-1a", "us-east-1b", "us-east-1c"] }
  }
  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" }
  }
}

variables {
  image_tag   = "sha-0123456789ab"
  alert_email = "you@example.com"
}

run "http_only_by_default" {
  command = plan
  assert {
    condition     = length(module.https) == 0 && length(aws_route53_record.app) == 0
    error_message = "no HTTPS resources without domain_name"
  }
}

run "https_with_a_domain" {
  command = plan
  variables {
    domain_name = "example.com"
  }
  # A mock knows nothing at plan time; the real provider knows the name part of the validation options.
  override_resource {
    target          = module.https[0].aws_acm_certificate.app
    override_during = plan
    values = {
      arn         = "arn:aws:acm:us-east-1:111122223333:certificate/test"
      domain_name = "dev.example.com"
      domain_validation_options = [{
        domain_name           = "dev.example.com"
        resource_record_name  = "_abc.dev.example.com."
        resource_record_type  = "CNAME"
        resource_record_value = "_xyz.acm-validations.aws."
      }]
    }
  }
  assert {
    condition     = length(module.https) == 1 && length(aws_route53_record.app) == 1
    error_message = "HTTPS resources expected with domain_name"
  }
  assert {
    condition     = module.https[0].fqdn == "dev.example.com"
    error_message = "certificate should be for dev.example.com"
  }
}
