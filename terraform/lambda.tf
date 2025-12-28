# Archive payment processor Lambda code
data "archive_file" "payment_processor" {
  type        = "zip"
  source_dir  = "${path.module}/../lambda/payment-processor"
  output_path = "${path.module}/lambda-packages/payment-processor.zip"
}

# Archive notification handler Lambda code
data "archive_file" "notification_handler" {
  type        = "zip"
  source_dir  = "${path.module}/../lambda/notification-handler"
  output_path = "${path.module}/lambda-packages/notification-handler.zip"
}

# CloudWatch Log Group for Payment Processor Lambda
resource "aws_cloudwatch_log_group" "payment_processor" {
  name              = "/aws/lambda/${var.project_name}-payment-processor-${var.environment}"
  retention_in_days = var.log_retention_days

  tags = merge(
    var.tags,
    {
      Name = "${var.project_name}-payment-processor-logs"
    }
  )
}

# CloudWatch Log Group for Notification Handler Lambda
resource "aws_cloudwatch_log_group" "notification_handler" {
  name              = "/aws/lambda/${var.project_name}-notification-handler-${var.environment}"
  retention_in_days = var.log_retention_days

  tags = merge(
    var.tags,
    {
      Name = "${var.project_name}-notification-handler-logs"
    }
  )
}

# Payment Processor Lambda Function
resource "aws_lambda_function" "payment_processor" {
  filename         = data.archive_file.payment_processor.output_path
  function_name    = "${var.project_name}-payment-processor-${var.environment}"
  role            = aws_iam_role.payment_processor_role.arn
  handler         = "index.lambda_handler"
  source_code_hash = data.archive_file.payment_processor.output_base64sha256
  runtime         = var.lambda_runtime
  timeout         = var.lambda_timeout
  memory_size     = var.lambda_memory_size

  environment {
    variables = {
      EVENT_BUS_NAME = aws_cloudwatch_event_bus.payment_bus.name
      ENVIRONMENT    = var.environment
      LOG_LEVEL      = "INFO"
    }
  }

  depends_on = [
    aws_cloudwatch_log_group.payment_processor,
    aws_iam_role_policy.payment_processor_policy
  ]

  tags = merge(
    var.tags,
    {
      Name = "${var.project_name}-payment-processor"
    }
  )
}

# Notification Handler Lambda Function
resource "aws_lambda_function" "notification_handler" {
  filename         = data.archive_file.notification_handler.output_path
  function_name    = "${var.project_name}-notification-handler-${var.environment}"
  role            = aws_iam_role.notification_handler_role.arn
  handler         = "index.lambda_handler"
  source_code_hash = data.archive_file.notification_handler.output_base64sha256
  runtime         = var.lambda_runtime
  timeout         = var.lambda_timeout
  memory_size     = var.lambda_memory_size

  environment {
    variables = {
      SNS_TOPIC_ARN = aws_sns_topic.payment_notifications.arn
      ENVIRONMENT   = var.environment
      LOG_LEVEL     = "INFO"
    }
  }

  depends_on = [
    aws_cloudwatch_log_group.notification_handler,
    aws_iam_role_policy.notification_handler_policy
  ]

  tags = merge(
    var.tags,
    {
      Name = "${var.project_name}-notification-handler"
    }
  )
}

# Lambda Permission for EventBridge to invoke Notification Handler
resource "aws_lambda_permission" "allow_eventbridge" {
  statement_id  = "AllowExecutionFromEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.notification_handler.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.payment_success.arn
}

# Lambda Function URL for Payment Processor (optional - for direct testing)
resource "aws_lambda_function_url" "payment_processor" {
  function_name      = aws_lambda_function.payment_processor.function_name
  authorization_type = "NONE"  # Change to "AWS_IAM" for production

  cors {
    allow_credentials = true
    allow_origins     = ["*"]
    allow_methods     = ["POST", "GET"]
    allow_headers     = ["content-type", "x-amz-date", "authorization", "x-api-key"]
    max_age           = 86400
  }
}

# CloudWatch Alarms for Lambda monitoring
resource "aws_cloudwatch_metric_alarm" "payment_processor_errors" {
  alarm_name          = "${var.project_name}-payment-processor-errors-${var.environment}"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 300
  statistic           = "Sum"
  threshold           = 5
  alarm_description   = "Alert when payment processor has too many errors"
  treat_missing_data  = "notBreaching"

  dimensions = {
    FunctionName = aws_lambda_function.payment_processor.function_name
  }

  tags = merge(
    var.tags,
    {
      Name = "${var.project_name}-payment-processor-errors-alarm"
    }
  )
}

resource "aws_cloudwatch_metric_alarm" "notification_handler_errors" {
  alarm_name          = "${var.project_name}-notification-handler-errors-${var.environment}"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 300
  statistic           = "Sum"
  threshold           = 5
  alarm_description   = "Alert when notification handler has too many errors"
  treat_missing_data  = "notBreaching"

  dimensions = {
    FunctionName = aws_lambda_function.notification_handler.function_name
  }

  tags = merge(
    var.tags,
    {
      Name = "${var.project_name}-notification-handler-errors-alarm"
    }
  )
}

