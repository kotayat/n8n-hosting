# locals.tf

data "aws_availability_zones" "available" {}

data "aws_secretsmanager_secret" "ses_smtp" {
  name = "n8n-${local.environment_tag}-ses-smtp-credentials"
}

locals {
  environment_tag    = "prd"
  vpc_cidr           = "10.0.0.0/20"
  availability_zones = slice(data.aws_availability_zones.available.names, 0, 2)

  # !! REQUIRED: Change these values to your own domain and email !!
  public_domain_name = "n8n.example.com"     # Your n8n domain
  ses_from_email     = "noreply@example.com" # Email address for n8n notifications
}
