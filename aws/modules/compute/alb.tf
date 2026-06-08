# alb.tf

# =============================================================================
# Application Load Balancer (spans 2 AZs as required)
# =============================================================================
resource "aws_lb" "this" {
  count = var.enable_alb ? 1 : 0

  name                       = "n8n-${var.environment_tag}-alb-apne1"
  internal                   = false
  load_balancer_type         = "application"
  security_groups            = [aws_security_group.alb[0].id]
  subnets                    = [for subnet in var.public_subnets : subnet.id]
  enable_deletion_protection = false
  idle_timeout               = 300

  tags = {
    Name = "n8n-${var.environment_tag}-alb-apne1"
  }
}

# =============================================================================
# Target Group (health check interval 60s to reduce LCU cost)
# =============================================================================
resource "aws_lb_target_group" "this" {
  count = var.enable_alb ? 1 : 0

  name                 = "n8n-${var.environment_tag}-tg"
  port                 = 5678
  deregistration_delay = 30
  protocol             = "HTTP"
  target_type          = "ip"
  vpc_id               = var.vpc_id

  stickiness {
    type            = "lb_cookie"
    cookie_duration = 86400
    enabled         = true
  }

  health_check {
    healthy_threshold   = 2
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 60
    path                = "/healthz"
    port                = "5678"
    matcher             = "200"
  }

  tags = {
    Name = "n8n-${var.environment_tag}-tg-apne1"
  }
}

# =============================================================================
# Listeners (HTTPS + HTTP redirect, no path-based rules needed)
# =============================================================================
resource "aws_lb_listener" "https" {
  count = var.enable_alb ? 1 : 0

  load_balancer_arn = aws_lb.this[0].arn
  port              = "443"
  protocol          = "HTTPS"
  ssl_policy        = var.ssl_policy
  certificate_arn   = aws_acm_certificate.this[0].arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.this[0].arn
  }

  tags = {
    Name = "n8n-${var.environment_tag}-https-listener-apne1"
  }

  depends_on = [aws_acm_certificate_validation.cert]
}

resource "aws_lb_listener" "http" {
  count = var.enable_alb ? 1 : 0

  load_balancer_arn = aws_lb.this[0].arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type = "redirect"
    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }

  tags = {
    Name = "n8n-${var.environment_tag}-http-listener-apne1"
  }
}

# =============================================================================
# ALB Security Group - Open to internet (n8n built-in auth protects access)
# =============================================================================
resource "aws_security_group" "alb" {
  count = var.enable_alb ? 1 : 0

  name   = "n8n-${var.environment_tag}-sg-apne1-alb"
  vpc_id = var.vpc_id

  tags = {
    Name = "n8n-${var.environment_tag}-sg-apne1-alb"
  }
}

resource "aws_security_group_rule" "alb_ingress_https" {
  count = var.enable_alb ? 1 : 0

  type              = "ingress"
  from_port         = 443
  to_port           = 443
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.alb[0].id
}

resource "aws_security_group_rule" "alb_ingress_http" {
  count = var.enable_alb ? 1 : 0

  type              = "ingress"
  from_port         = 80
  to_port           = 80
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.alb[0].id
}

resource "aws_security_group_rule" "alb_to_ecs" {
  count = var.enable_alb ? 1 : 0

  description              = "To ECS n8n application"
  type                     = "egress"
  from_port                = 5678
  to_port                  = 5678
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.ecs.id
  security_group_id        = aws_security_group.alb[0].id
}
