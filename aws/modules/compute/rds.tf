# rds.tf

# =============================================================================
# RDS Security Group - Allow access from ECS only
# =============================================================================
resource "aws_security_group" "rds" {
  name   = "n8n-${var.environment_tag}-sg-apne1-rds"
  vpc_id = var.vpc_id

  tags = {
    Name = "n8n-${var.environment_tag}-sg-apne1-rds"
  }
}

resource "aws_security_group_rule" "rds_from_ecs" {
  type                     = "ingress"
  from_port                = 5432
  to_port                  = 5432
  protocol                 = "tcp"
  security_group_id        = aws_security_group.rds.id
  source_security_group_id = aws_security_group.ecs.id
}

# =============================================================================
# DB Subnet Group (requires subnets in at least 2 AZs)
# =============================================================================
resource "aws_db_subnet_group" "this" {
  name       = "n8n-${var.environment_tag}-db-subnet-group-apne1"
  subnet_ids = [for s in var.public_subnets : s.id]

  tags = {
    Name = "n8n-${var.environment_tag}-db-subnet-group-apne1"
  }
}

# =============================================================================
# RDS PostgreSQL - db.t4g.micro (2 vCPU / 1 GB RAM)
# =============================================================================
resource "aws_db_instance" "this" {
  identifier     = "n8n-${var.environment_tag}-rds-apne1"
  engine         = "postgres"
  engine_version = "16"
  instance_class = "db.t4g.micro"

  allocated_storage     = 10
  max_allocated_storage = 50
  storage_type          = "gp3"

  db_name  = "n8n"
  username = "n8n"

  manage_master_user_password = true

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = false

  backup_retention_period = 1
  backup_window           = "12:00-13:00"
  maintenance_window      = "sun:13:00-sun:14:00"

  skip_final_snapshot = true

  tags = {
    Name = "n8n-${var.environment_tag}-rds-apne1"
  }
}
