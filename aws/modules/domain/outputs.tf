# outputs.tf
output "zone_id" {
  description = "The ID of the Route53 hosted zone"
  value       = aws_route53_zone.public.zone_id
}
