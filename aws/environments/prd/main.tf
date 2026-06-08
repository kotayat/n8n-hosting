# main.tf

module "domain" {
  source             = "../../modules/domain"
  public_domain_name = local.public_domain_name
}

module "network" {
  source             = "../../modules/network"
  environment_tag    = local.environment_tag
  vpc_cidr           = local.vpc_cidr
  availability_zones = local.availability_zones
}

module "compute" {
  source             = "../../modules/compute"
  environment_tag    = local.environment_tag
  availability_zones = local.availability_zones
  vpc_id             = module.network.vpc_id
  vpc_cidr_block     = local.vpc_cidr
  public_subnets     = module.network.public_subnets
  container_image    = "n8nio/n8n:2.15.0"
  desired_count      = 0
  enable_alb         = false
  public_domain_name = local.public_domain_name
  hosted_zone_id     = module.domain.zone_id

  # SES SMTP configuration
  ses_smtp_secret_arn = data.aws_secretsmanager_secret.ses_smtp.arn
  ses_from_email      = local.ses_from_email
}
