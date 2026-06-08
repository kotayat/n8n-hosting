# route53_zone.tf
resource "aws_route53_zone" "public" {
  name = var.public_domain_name

  tags = {
    Name = var.public_domain_name
  }
}