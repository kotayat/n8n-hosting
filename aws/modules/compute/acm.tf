# acm.tf
resource "aws_acm_certificate" "this" {
  count = var.enable_alb ? 1 : 0

  domain_name       = var.public_domain_name
  key_algorithm     = "RSA_2048"
  validation_method = "DNS"

  tags = {
    Name = var.public_domain_name
  }
}

resource "aws_acm_certificate_validation" "cert" {
  count = var.enable_alb ? 1 : 0

  certificate_arn         = aws_acm_certificate.this[0].arn
  validation_record_fqdns = [for record in aws_route53_record.cert_validation_alb : record.fqdn]

  timeouts {
    create = "30m"
  }
}
