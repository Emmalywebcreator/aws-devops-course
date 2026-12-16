# HTTPS (3.6, optional track): a certificate for <env>.<domain>, proven with DNS records in your hosted zone.
# ACM public certificates are free and renew themselves while the validation records stay in place.

data "aws_route53_zone" "this" {
  name = var.domain_name # the hosted zone must already exist (Route 53 creates it when you register the domain there)
}

resource "aws_acm_certificate" "app" {
  domain_name       = "${var.env}.${var.domain_name}"
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true # a replacement certificate exists before the old one goes
  }
}

# ACM says "prove you control this name by creating this DNS record"; Terraform creates it.
resource "aws_route53_record" "validation" {
  for_each = {
    for o in aws_acm_certificate.app.domain_validation_options : o.domain_name => {
      name   = o.resource_record_name
      type   = o.resource_record_type
      record = o.resource_record_value
    }
  }
  zone_id         = data.aws_route53_zone.this.zone_id
  name            = each.value.name
  type            = each.value.type
  records         = [each.value.record]
  ttl             = 60
  allow_overwrite = true
}

# Waits (up to 75 minutes by default; usually 1–5) until ACM has seen the records and issued the certificate.
resource "aws_acm_certificate_validation" "app" {
  certificate_arn         = aws_acm_certificate.app.arn
  validation_record_fqdns = [for r in aws_route53_record.validation : r.fqdn]
}
