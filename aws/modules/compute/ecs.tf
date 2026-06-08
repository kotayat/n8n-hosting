# ecs.tf

# =============================================================================
# ECS Cluster
# =============================================================================
resource "aws_ecs_cluster" "this" {
  name = "n8n-${var.environment_tag}-ecs-cluster-apne1"

  setting {
    name  = "containerInsights"
    value = "disabled"
  }

  tags = {
    Name = "n8n-${var.environment_tag}-ecs-cluster-apne1"
  }
}

resource "aws_ecs_cluster_capacity_providers" "this" {
  cluster_name       = aws_ecs_cluster.this.name
  capacity_providers = ["FARGATE"]

  default_capacity_provider_strategy {
    base              = 1
    weight            = 100
    capacity_provider = "FARGATE"
  }
}

# =============================================================================
# CloudWatch Logs (3-day retention for cost savings)
# =============================================================================
resource "aws_cloudwatch_log_group" "this" {
  name              = "n8n-${var.environment_tag}-log-group-apne1"
  retention_in_days = 3

  tags = {
    Name = "n8n-${var.environment_tag}-log-group-apne1"
  }
}

# =============================================================================
# Task Definition - 1024 CPU / 4096 MEM, Docker Hub image
# =============================================================================
resource "aws_ecs_task_definition" "this" {
  family             = "n8n-${var.environment_tag}-ecs-task-apne1"
  task_role_arn      = aws_iam_role.taskrole.arn
  execution_role_arn = aws_iam_role.executionrole.arn

  container_definitions = jsonencode([
    {
      name      = "n8n"
      image     = var.container_image
      essential = true
      portMappings = [
        {
          containerPort = 5678
          hostPort      = 5678
          protocol      = "tcp"
        }
      ]
      mountPoints = [
        {
          sourceVolume  = "persistent"
          containerPath = "/home/node/.n8n"
          readOnly      = false
        }
      ]
      environment = [
        {
          name  = "WEBHOOK_URL"
          value = "https://${var.public_domain_name}/"
        },
        {
          name  = "DB_TYPE"
          value = "postgresdb"
        },
        {
          name  = "DB_POSTGRESDB_HOST"
          value = aws_db_instance.this.address
        },
        {
          name  = "DB_POSTGRESDB_PORT"
          value = "5432"
        },
        {
          name  = "DB_POSTGRESDB_DATABASE"
          value = "n8n"
        },
        {
          name  = "N8N_DEFAULT_BINARY_DATA_MODE"
          value = "filesystem"
        },
        {
          name  = "DB_POSTGRESDB_SSL_ENABLED"
          value = "true"
        },
        {
          name  = "DB_POSTGRESDB_SSL_REJECT_UNAUTHORIZED"
          value = "false"
        },
        {
          name  = "N8N_HOST"
          value = var.public_domain_name
        },
        {
          name  = "N8N_PORT"
          value = "5678"
        },
        {
          name  = "N8N_PROTOCOL"
          value = "https"
        },
        {
          name  = "N8N_EDITOR_BASE_URL"
          value = "https://${var.public_domain_name}/"
        },
        {
          name  = "N8N_FORCE_SSL"
          value = "true"
        },
        {
          name  = "N8N_TEMPLATES_ENABLED"
          value = "true"
        },
        {
          name  = "TRUST_PROXY"
          value = "true"
        },
        {
          name  = "N8N_SECURE_COOKIE"
          value = "true"
        },
        {
          name  = "N8N_COOKIES_SAME_SITE"
          value = "lax"
        },
        {
          name  = "N8N_SKIP_WEBHOOK_DEREGISTRATION_SHUTDOWN"
          value = "true"
        },
        {
          name  = "N8N_PROXY_HOPS"
          value = "1"
        },
        {
          name  = "EXECUTIONS_DATA_SAVE_MANUAL_EXECUTIONS"
          value = "true"
        },
        {
          name  = "N8N_PUSH_BACKEND"
          value = "websocket"
        },
        {
          name  = "N8N_EMAIL_MODE"
          value = "smtp"
        },
        {
          name  = "N8N_SMTP_HOST"
          value = var.ses_smtp_host
        },
        {
          name  = "N8N_SMTP_PORT"
          value = tostring(var.ses_smtp_port)
        },
        {
          name  = "N8N_SMTP_SSL"
          value = "false"
        },
        {
          name  = "N8N_SMTP_SENDER"
          value = var.ses_from_email
        }
      ]
      secrets = [
        {
          name      = "DB_POSTGRESDB_USER"
          valueFrom = "${aws_db_instance.this.master_user_secret[0].secret_arn}:username::"
        },
        {
          name      = "DB_POSTGRESDB_PASSWORD"
          valueFrom = "${aws_db_instance.this.master_user_secret[0].secret_arn}:password::"
        },
        {
          name      = "N8N_SMTP_USER"
          valueFrom = "${var.ses_smtp_secret_arn}:username::"
        },
        {
          name      = "N8N_SMTP_PASS"
          valueFrom = "${var.ses_smtp_secret_arn}:password::"
        }
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.this.name
          awslogs-region        = "ap-northeast-1"
          awslogs-stream-prefix = "n8n"
        }
      }
    }
  ])

  volume {
    name = "persistent"
    efs_volume_configuration {
      file_system_id          = aws_efs_file_system.this.id
      transit_encryption      = "ENABLED"
      transit_encryption_port = 2999
      authorization_config {
        access_point_id = aws_efs_access_point.this.id
        iam             = "ENABLED"
      }
    }
  }

  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = "1024"
  memory                   = "4096"

  tags = {
    Name = "n8n-${var.environment_tag}-ecs-task-apne1"
  }
}

# =============================================================================
# ECS Security Group
# =============================================================================
resource "aws_security_group" "ecs" {
  name   = "n8n-${var.environment_tag}-sg-apne1-ecs"
  vpc_id = var.vpc_id

  tags = {
    Name = "n8n-${var.environment_tag}-sg-apne1-ecs"
  }
}

resource "aws_security_group_rule" "ecs_from_alb" {
  count = var.enable_alb ? 1 : 0

  type                     = "ingress"
  from_port                = 5678
  to_port                  = 5678
  protocol                 = "tcp"
  security_group_id        = aws_security_group.ecs.id
  source_security_group_id = aws_security_group.alb[0].id
}

resource "aws_security_group_rule" "ecs_egress" {
  type              = "egress"
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  security_group_id = aws_security_group.ecs.id
  cidr_blocks       = ["0.0.0.0/0"]
}

# =============================================================================
# ECS Service - Public subnet with public IP, single AZ (same as EFS)
# =============================================================================
resource "aws_ecs_service" "this" {
  name                   = "n8n-${var.environment_tag}-ecs-service-apne1"
  cluster                = aws_ecs_cluster.this.id
  task_definition        = aws_ecs_task_definition.this.id
  desired_count          = var.desired_count
  enable_execute_command = true

  capacity_provider_strategy {
    capacity_provider = "FARGATE"
    weight            = 100
    base              = 1
  }

  network_configuration {
    # Place tasks only in the first AZ (same as EFS One Zone)
    subnets          = [var.public_subnets[0].id]
    security_groups  = [aws_security_group.ecs.id]
    assign_public_ip = true
  }

  dynamic "load_balancer" {
    for_each = var.enable_alb ? [1] : []
    content {
      target_group_arn = aws_lb_target_group.this[0].arn
      container_name   = "n8n"
      container_port   = 5678
    }
  }

  force_new_deployment = true

  tags = {
    Name = "n8n-${var.environment_tag}-service-apne1"
  }
}

# =============================================================================
# IAM Roles
# =============================================================================
resource "aws_iam_role" "taskrole" {
  name = "n8n-${var.environment_tag}-iam-role-taskrole"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "sts:AssumeRole"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "taskrole" {
  name = "n8n-${var.environment_tag}-iam-policy-taskrole"
  role = aws_iam_role.taskrole.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ]
        Resource = ["arn:aws:logs:*:*:*"]
      },
      {
        Effect = "Allow"
        Action = [
          "elasticfilesystem:ClientMount",
          "elasticfilesystem:ClientWrite",
          "elasticfilesystem:ClientRootAccess"
        ]
        Resource = [aws_efs_file_system.this.arn]
      },
      {
        Effect = "Allow"
        Action = [
          "ssmmessages:CreateControlChannel",
          "ssmmessages:CreateDataChannel",
          "ssmmessages:OpenControlChannel",
          "ssmmessages:OpenDataChannel"
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_role_policy" "bedrock" {
  name = "n8n-${var.environment_tag}-iam-policy-bedrock"
  role = aws_iam_role.taskrole.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["bedrock:*"]
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_role" "executionrole" {
  name = "n8n-${var.environment_tag}-iam-role-executionrole"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "sts:AssumeRole"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "executionrole" {
  name = "n8n-${var.environment_tag}-iam-policy-executionrole"
  role = aws_iam_role.executionrole.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ]
        Resource = ["arn:aws:logs:*:*:*"]
      },
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = [
          aws_db_instance.this.master_user_secret[0].secret_arn,
          var.ses_smtp_secret_arn
        ]
      }
    ]
  })
}
