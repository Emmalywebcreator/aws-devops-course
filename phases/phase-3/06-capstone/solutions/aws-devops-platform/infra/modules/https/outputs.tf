output "certificate_arn" {
  description = "The certificate, once ACM has issued it (the load balancer can only use an issued one)."
  value       = aws_acm_certificate_validation.app.certificate_arn
}

output "zone_id" {
  description = "The hosted zone, for the app's DNS record."
  value       = data.aws_route53_zone.this.zone_id
}

output "fqdn" {
  description = "The app's name: <env>.<domain_name>."
  value       = aws_acm_certificate.app.domain_name
}
