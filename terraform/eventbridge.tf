# Custom EventBridge Event Bus for Payment Events
resource "aws_cloudwatch_event_bus" "payment_bus" {
  name = "${var.project_name}-event-bus-${var.environment}"

  tags = merge(
    var.tags,
    {
      Name = "${var.project_name}-event-bus"
    }
  )
}

# EventBridge Rule to filter successful payment events
resource "aws_cloudwatch_event_rule" "payment_success" {
  name           = "${var.project_name}-success-rule-${var.environment}"
  description    = "Captures successful payment events from payment microservice"
  event_bus_name = aws_cloudwatch_event_bus.payment_bus.name

  event_pattern = jsonencode({
    source      = ["payment.microservice"]
    detail-type = ["Payment Transaction"]
    detail = {
      status = ["success"]
    }
  })

  tags = merge(
    var.tags,
    {
      Name = "${var.project_name}-success-rule"
    }
  )
}

# EventBridge Target - Notification Handler Lambda
resource "aws_cloudwatch_event_target" "notification_lambda" {
  rule           = aws_cloudwatch_event_rule.payment_success.name
  event_bus_name = aws_cloudwatch_event_bus.payment_bus.name
  target_id      = "NotificationHandlerLambda"
  arn            = aws_lambda_function.notification_handler.arn

  # Retry policy for failed invocations
  retry_policy {
    maximum_event_age       = 3600  # 1 hour
    maximum_retry_attempts  = 2
  }

  # Dead Letter Queue for failed events (if enabled)
  dynamic "dead_letter_config" {
    for_each = var.enable_dlq ? [1] : []
    content {
      arn = aws_sqs_queue.dlq[0].arn
    }
  }
}

# Dead Letter Queue for failed events
resource "aws_sqs_queue" "dlq" {
  count = var.enable_dlq ? 1 : 0

  name                      = "${var.project_name}-dlq-${var.environment}"
  message_retention_seconds = 1209600  # 14 days
  
  tags = merge(
    var.tags,
    {
      Name = "${var.project_name}-dlq"
    }
  )
}

# SQS Queue Policy for EventBridge to send messages to DLQ
resource "aws_sqs_queue_policy" "dlq_policy" {
  count = var.enable_dlq ? 1 : 0

  queue_url = aws_sqs_queue.dlq[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "events.amazonaws.com"
        }
        Action = "sqs:SendMessage"
        Resource = aws_sqs_queue.dlq[0].arn
        Condition = {
          ArnEquals = {
            "aws:SourceArn" = aws_cloudwatch_event_rule.payment_success.arn
          }
        }
      }
    ]
  })
}

# CloudWatch alarm for DLQ messages (optional monitoring)
resource "aws_cloudwatch_metric_alarm" "dlq_alarm" {
  count = var.enable_dlq ? 1 : 0

  alarm_name          = "${var.project_name}-dlq-messages-${var.environment}"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "ApproximateNumberOfMessagesVisible"
  namespace           = "AWS/SQS"
  period              = 300  # 5 minutes
  statistic           = "Average"
  threshold           = 0
  alarm_description   = "Alert when messages appear in DLQ"
  treat_missing_data  = "notBreaching"

  dimensions = {
    QueueName = aws_sqs_queue.dlq[0].name
  }

  tags = merge(
    var.tags,
    {
      Name = "${var.project_name}-dlq-alarm"
    }
  )
}

