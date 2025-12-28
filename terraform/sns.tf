# SNS Topic for Payment Notifications
resource "aws_sns_topic" "payment_notifications" {
  name              = "${var.project_name}-notifications-${var.environment}"
  display_name      = "Payment Success Notifications"
  delivery_policy   = jsonencode({
    http = {
      defaultHealthyRetryPolicy = {
        minDelayTarget     = 20
        maxDelayTarget     = 20
        numRetries         = 3
        numMaxDelayRetries = 0
        numNoDelayRetries  = 0
        numMinDelayRetries = 0
        backoffFunction    = "linear"
      }
      disableSubscriptionOverrides = false
    }
  })

  tags = merge(
    var.tags,
    {
      Name = "${var.project_name}-notifications-topic"
    }
  )
}

# SNS Topic Policy
resource "aws_sns_topic_policy" "payment_notifications_policy" {
  arn = aws_sns_topic.payment_notifications.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
        Action = [
          "SNS:Publish"
        ]
        Resource = aws_sns_topic.payment_notifications.arn
        Condition = {
          ArnEquals = {
            "aws:SourceArn" = aws_lambda_function.notification_handler.arn
          }
        }
      }
    ]
  })
}

# Email Subscriptions
resource "aws_sns_topic_subscription" "email_subscriptions" {
  count     = length(var.email_subscriptions)
  topic_arn = aws_sns_topic.payment_notifications.arn
  protocol  = "email"
  endpoint  = var.email_subscriptions[count.index]
}

# SMS Subscriptions
resource "aws_sns_topic_subscription" "sms_subscriptions" {
  count     = length(var.sms_subscriptions)
  topic_arn = aws_sns_topic.payment_notifications.arn
  protocol  = "sms"
  endpoint  = var.sms_subscriptions[count.index]
}

# CloudWatch Alarms for SNS monitoring
resource "aws_cloudwatch_metric_alarm" "sns_failed_notifications" {
  alarm_name          = "${var.project_name}-sns-failed-notifications-${var.environment}"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "NumberOfNotificationsFailed"
  namespace           = "AWS/SNS"
  period              = 300
  statistic           = "Sum"
  threshold           = 0
  alarm_description   = "Alert when SNS notifications fail"
  treat_missing_data  = "notBreaching"

  dimensions = {
    TopicName = aws_sns_topic.payment_notifications.name
  }

  tags = merge(
    var.tags,
    {
      Name = "${var.project_name}-sns-failed-notifications-alarm"
    }
  )
}

# SNS Topic Subscription for Lambda DLQ (optional - get notified of DLQ messages)
resource "aws_sns_topic_subscription" "dlq_notification" {
  count     = var.enable_dlq && length(var.email_subscriptions) > 0 ? 1 : 0
  topic_arn = aws_sns_topic.payment_notifications.arn
  protocol  = "email"
  endpoint  = var.email_subscriptions[0]  # Use first email for DLQ notifications
  
  filter_policy = jsonencode({
    alert_type = ["dlq"]
  })
}

