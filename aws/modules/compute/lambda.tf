# lambda.tf

# =============================================================================
# Lambda - ECS & RDS Scheduled Start/Stop
# Stops ECS/RDS at 2:00 AM JST daily
# Starts weekdays at 18:00 JST (RDS 17:50 / ECS 18:00)
# Starts weekends at 8:00 AM JST (RDS 7:50 / ECS 8:00)
# =============================================================================

# =============================================================================
# IAM Role for Lambda
# =============================================================================
resource "aws_iam_role" "ecs_scheduler" {
  name = "n8n-${var.environment_tag}-iam-role-ecs-scheduler"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "sts:AssumeRole"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "n8n-${var.environment_tag}-iam-role-ecs-scheduler"
  }
}

resource "aws_iam_role_policy" "ecs_scheduler" {
  name = "n8n-${var.environment_tag}-iam-policy-ecs-scheduler"
  role = aws_iam_role.ecs_scheduler.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ecs:UpdateService",
          "ecs:DescribeServices"
        ]
        Resource = [aws_ecs_service.this.id]
      },
      {
        Effect = "Allow"
        Action = [
          "rds:StartDBInstance",
          "rds:StopDBInstance",
          "rds:DescribeDBInstances"
        ]
        Resource = [aws_db_instance.this.arn]
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = ["arn:aws:logs:*:*:*"]
      }
    ]
  })
}

# =============================================================================
# Lambda Function
# =============================================================================
data "archive_file" "ecs_scheduler" {
  type        = "zip"
  output_path = "${path.module}/lambda/ecs_scheduler.zip"

  source {
    content  = <<-PYTHON
import boto3
import os

ecs = boto3.client("ecs")
rds = boto3.client("rds")

def handler(event, context):
    action = event.get("action", "stop")
    target = event.get("target", "ecs")

    if target == "ecs":
        cluster = os.environ["ECS_CLUSTER"]
        service = os.environ["ECS_SERVICE"]
        desired_count = 1 if action == "start" else 0
        response = ecs.update_service(
            cluster=cluster,
            service=service,
            desiredCount=desired_count,
        )
        current = response["service"]["desiredCount"]
        msg = f"Updated ECS {service} desiredCount to {current}"

    elif target == "rds":
        db_id = os.environ["RDS_INSTANCE_ID"]
        try:
            if action == "start":
                rds.start_db_instance(DBInstanceIdentifier=db_id)
                msg = f"Started RDS instance {db_id}"
            else:
                rds.stop_db_instance(DBInstanceIdentifier=db_id)
                msg = f"Stopped RDS instance {db_id}"
        except rds.exceptions.InvalidDBInstanceStateFault as e:
            msg = f"RDS {db_id} already in desired state: {e}"
    else:
        msg = f"Unknown target: {target}"

    print(msg)
    return {"statusCode": 200, "body": msg}
PYTHON
    filename = "index.py"
  }
}

resource "aws_lambda_function" "ecs_scheduler" {
  function_name    = "n8n-${var.environment_tag}-lambda-ecs-scheduler"
  role             = aws_iam_role.ecs_scheduler.arn
  handler          = "index.handler"
  runtime          = "python3.13"
  timeout          = 30
  filename         = data.archive_file.ecs_scheduler.output_path
  source_code_hash = data.archive_file.ecs_scheduler.output_base64sha256

  environment {
    variables = {
      ECS_CLUSTER     = aws_ecs_cluster.this.name
      ECS_SERVICE     = aws_ecs_service.this.name
      RDS_INSTANCE_ID = aws_db_instance.this.identifier
    }
  }

  tags = {
    Name = "n8n-${var.environment_tag}-lambda-ecs-scheduler"
  }
}

resource "aws_cloudwatch_log_group" "ecs_scheduler" {
  name              = "/aws/lambda/n8n-${var.environment_tag}-lambda-ecs-scheduler"
  retention_in_days = 7

  tags = {
    Name = "n8n-${var.environment_tag}-lambda-ecs-scheduler-logs"
  }
}

# =============================================================================
# EventBridge Rules - Scheduled Start/Stop
# =============================================================================

# Stop at 2:00 AM JST (02:00 JST = 17:00 UTC)
resource "aws_cloudwatch_event_rule" "ecs_stop" {
  name                = "n8n-${var.environment_tag}-ecs-stop-schedule"
  description         = "Stop n8n ECS service at 2:00 AM JST"
  schedule_expression = "cron(0 17 * * ? *)"

  tags = {
    Name = "n8n-${var.environment_tag}-ecs-stop-schedule"
  }
}

resource "aws_cloudwatch_event_target" "ecs_stop" {
  rule = aws_cloudwatch_event_rule.ecs_stop.name
  arn  = aws_lambda_function.ecs_scheduler.arn

  input = jsonencode({
    action = "stop"
    target = "ecs"
  })
}

resource "aws_lambda_permission" "ecs_stop" {
  statement_id  = "AllowEventBridgeStop"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.ecs_scheduler.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.ecs_stop.arn
}

# Start at 18:00 JST on weekdays (18:00 JST = 09:00 UTC)
resource "aws_cloudwatch_event_rule" "ecs_start" {
  name                = "n8n-${var.environment_tag}-ecs-start-schedule"
  description         = "Start n8n ECS service at 18:00 JST on weekdays"
  schedule_expression = "cron(0 9 ? * MON-FRI *)"
  state               = "DISABLED"

  tags = {
    Name = "n8n-${var.environment_tag}-ecs-start-schedule"
  }
}

resource "aws_cloudwatch_event_target" "ecs_start" {
  rule = aws_cloudwatch_event_rule.ecs_start.name
  arn  = aws_lambda_function.ecs_scheduler.arn

  input = jsonencode({
    action = "start"
    target = "ecs"
  })
}

resource "aws_lambda_permission" "ecs_start" {
  statement_id  = "AllowEventBridgeStart"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.ecs_scheduler.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.ecs_start.arn
}

# Start at 8:00 AM JST on weekends (08:00 JST = 23:00 UTC previous day → FRI,SAT)
resource "aws_cloudwatch_event_rule" "ecs_start_weekend" {
  name                = "n8n-${var.environment_tag}-ecs-start-weekend-schedule"
  description         = "Start n8n ECS service at 8:00 AM JST on weekends"
  schedule_expression = "cron(0 23 ? * FRI,SAT *)"
  state               = "DISABLED"

  tags = {
    Name = "n8n-${var.environment_tag}-ecs-start-weekend-schedule"
  }
}

resource "aws_cloudwatch_event_target" "ecs_start_weekend" {
  rule = aws_cloudwatch_event_rule.ecs_start_weekend.name
  arn  = aws_lambda_function.ecs_scheduler.arn

  input = jsonencode({
    action = "start"
    target = "ecs"
  })
}

resource "aws_lambda_permission" "ecs_start_weekend" {
  statement_id  = "AllowEventBridgeStartWeekend"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.ecs_scheduler.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.ecs_start_weekend.arn
}

# =============================================================================
# EventBridge Rules - RDS Scheduled Start/Stop
# =============================================================================

# Start RDS at 17:50 JST on weekdays (10 min before ECS) = 08:50 UTC
resource "aws_cloudwatch_event_rule" "rds_start" {
  name                = "n8n-${var.environment_tag}-rds-start-schedule"
  description         = "Start n8n RDS instance at 17:50 JST on weekdays (before ECS)"
  schedule_expression = "cron(50 8 ? * MON-FRI *)"
  state               = "DISABLED"

  tags = {
    Name = "n8n-${var.environment_tag}-rds-start-schedule"
  }
}

resource "aws_cloudwatch_event_target" "rds_start" {
  rule = aws_cloudwatch_event_rule.rds_start.name
  arn  = aws_lambda_function.ecs_scheduler.arn

  input = jsonencode({
    action = "start"
    target = "rds"
  })
}

resource "aws_lambda_permission" "rds_start" {
  statement_id  = "AllowEventBridgeRdsStart"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.ecs_scheduler.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.rds_start.arn
}

# Start RDS at 7:50 AM JST on weekends (10 min before ECS) = 22:50 UTC previous day → FRI,SAT
resource "aws_cloudwatch_event_rule" "rds_start_weekend" {
  name                = "n8n-${var.environment_tag}-rds-start-weekend-schedule"
  description         = "Start n8n RDS instance at 7:50 AM JST on weekends (before ECS)"
  schedule_expression = "cron(50 22 ? * FRI,SAT *)"
  state               = "DISABLED"

  tags = {
    Name = "n8n-${var.environment_tag}-rds-start-weekend-schedule"
  }
}

resource "aws_cloudwatch_event_target" "rds_start_weekend" {
  rule = aws_cloudwatch_event_rule.rds_start_weekend.name
  arn  = aws_lambda_function.ecs_scheduler.arn

  input = jsonencode({
    action = "start"
    target = "rds"
  })
}

resource "aws_lambda_permission" "rds_start_weekend" {
  statement_id  = "AllowEventBridgeRdsStartWeekend"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.ecs_scheduler.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.rds_start_weekend.arn
}

# Stop RDS at 2:05 AM JST (5 min after ECS stop) = 17:05 UTC
resource "aws_cloudwatch_event_rule" "rds_stop" {
  name                = "n8n-${var.environment_tag}-rds-stop-schedule"
  description         = "Stop n8n RDS instance at 2:05 AM JST (after ECS)"
  schedule_expression = "cron(5 17 * * ? *)"

  tags = {
    Name = "n8n-${var.environment_tag}-rds-stop-schedule"
  }
}

resource "aws_cloudwatch_event_target" "rds_stop" {
  rule = aws_cloudwatch_event_rule.rds_stop.name
  arn  = aws_lambda_function.ecs_scheduler.arn

  input = jsonencode({
    action = "stop"
    target = "rds"
  })
}

resource "aws_lambda_permission" "rds_stop" {
  statement_id  = "AllowEventBridgeRdsStop"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.ecs_scheduler.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.rds_stop.arn
}
