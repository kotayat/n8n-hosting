# outputs.tf
output "alb_dns_name" {
  description = "The DNS name of the ALB"
  value       = var.enable_alb ? aws_lb.this[0].dns_name : null
}

output "lambda_function_name" {
  description = "The name of the Lambda scheduler function"
  value       = aws_lambda_function.ecs_scheduler.function_name
}

output "rds_instance_id" {
  description = "The RDS instance identifier"
  value       = aws_db_instance.this.identifier
}
