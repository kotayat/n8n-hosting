# efs.tf

# =============================================================================
# EFS Security Group - Only allow ECS tasks
# =============================================================================
resource "aws_security_group" "efs" {
  name   = "n8n-${var.environment_tag}-sg-efs-apne1"
  vpc_id = var.vpc_id

  tags = {
    Name = "n8n-${var.environment_tag}-sg-efs-apne1"
  }
}

resource "aws_security_group_rule" "efs_from_ecs" {
  type                     = "ingress"
  from_port                = 2049
  to_port                  = 2049
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.ecs.id
  security_group_id        = aws_security_group.efs.id
}

# =============================================================================
# EFS File System - One Zone (single AZ, ~47% cheaper than Standard)
# =============================================================================
resource "aws_efs_file_system" "this" {
  creation_token         = "n8n-${var.environment_tag}-efs-apne1"
  availability_zone_name = var.availability_zones[0]

  tags = {
    Name = "n8n-${var.environment_tag}-efs-apne1"
  }
}

# Single mount target in the same AZ as EFS
resource "aws_efs_mount_target" "this" {
  file_system_id  = aws_efs_file_system.this.id
  subnet_id       = var.public_subnets[0].id
  security_groups = [aws_security_group.efs.id]
}

resource "aws_efs_access_point" "this" {
  file_system_id = aws_efs_file_system.this.id

  root_directory {
    path = "/n8n"
    creation_info {
      owner_gid   = 1000
      owner_uid   = 1000
      permissions = "777"
    }
  }

  tags = {
    Name = "n8n-${var.environment_tag}-efs-access-point-apne1"
  }
}
