# route53_record.tf

# ACM certificate validation records
resource "aws_route53_record" "cert_validation_alb" {
  for_each = var.enable_alb ? {
    for dvo in aws_acm_certificate.this[0].domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  } : {}

  allow_overwrite = true
  name            = each.value.name
  records         = [each.value.record]
  ttl             = 60
  type            = each.value.type
  zone_id         = var.hosted_zone_id
}

# DNS record: domain -> ALB (direct, no CloudFront)
resource "aws_route53_record" "alb" {
  count = var.enable_alb ? 1 : 0

  zone_id = var.hosted_zone_id
  name    = var.public_domain_name
  type    = "A"

  alias {
    name                   = aws_lb.this[0].dns_name
    zone_id                = aws_lb.this[0].zone_id
    evaluate_target_health = true
  }
}
