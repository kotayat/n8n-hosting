# variables.tf
variable "environment_tag" {
  description = "Environment tag to identify resources"
  type        = string
}

variable "availability_zones" {
  description = "List of availability zones to use"
  type        = list(string)
}

variable "vpc_id" {
  description = "The ID of the VPC"
  type        = string
}

variable "vpc_cidr_block" {
  description = "The CIDR block of the VPC"
  type        = string
}

variable "public_subnets" {
  description = "List of public subnets for ALB and ECS"
  type = list(object({
    id = string
  }))
}

variable "desired_count" {
  type        = number
  description = "Desired count of n8n tasks"
  default     = 1
}

variable "enable_alb" {
  type        = bool
  description = "Enable ALB and related resources (ACM, Route53 records)"
  default     = true
}

variable "container_image" {
  type        = string
  description = "Container image to use for n8n (Docker Hub)"
  default     = "n8nio/n8n:latest"
}

variable "ssl_policy" {
  type        = string
  description = "The name of the SSL policy to use for the HTTPS Listener on the ALB"
  default     = "ELBSecurityPolicy-TLS13-1-2-2021-06"
}

variable "public_domain_name" {
  description = "The public domain name for the application"
  type        = string
}

variable "hosted_zone_id" {
  description = "The Route53 Hosted Zone ID for the public domain"
  type        = string
}

# =============================================================================
# SES SMTP Configuration
# =============================================================================
variable "ses_smtp_secret_arn" {
  description = "ARN of the Secrets Manager secret containing SES SMTP credentials (username/password)"
  type        = string
}

variable "ses_from_email" {
  description = "The sender email address for n8n notifications (must be SES verified)"
  type        = string
}

variable "ses_smtp_host" {
  description = "SES SMTP endpoint hostname"
  type        = string
  default     = "email-smtp.ap-northeast-1.amazonaws.com"
}

variable "ses_smtp_port" {
  description = "SES SMTP port (587 for STARTTLS)"
  type        = number
  default     = 587
}
