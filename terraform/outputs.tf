output "event_bus_name" {
  description = "Name of the EventBridge event bus"
  value       = aws_cloudwatch_event_bus.payment_bus.name
}

output "event_bus_arn" {
  description = "ARN of the EventBridge event bus"
  value       = aws_cloudwatch_event_bus.payment_bus.arn
}

output "payment_processor_lambda_arn" {
  description = "ARN of the payment processor Lambda function"
  value       = aws_lambda_function.payment_processor.arn
}

output "payment_processor_lambda_name" {
  description = "Name of the payment processor Lambda function"
  value       = aws_lambda_function.payment_processor.function_name
}

output "notification_handler_lambda_arn" {
  description = "ARN of the notification handler Lambda function"
  value       = aws_lambda_function.notification_handler.arn
}

output "notification_handler_lambda_name" {
  description = "Name of the notification handler Lambda function"
  value       = aws_lambda_function.notification_handler.function_name
}

output "sns_topic_arn" {
  description = "ARN of the SNS topic for notifications"
  value       = aws_sns_topic.payment_notifications.arn
}

output "sns_topic_name" {
  description = "Name of the SNS topic"
  value       = aws_sns_topic.payment_notifications.name
}

output "eventbridge_rule_arn" {
  description = "ARN of the EventBridge rule"
  value       = aws_cloudwatch_event_rule.payment_success.arn
}

output "payment_processor_cloudwatch_log_group" {
  description = "CloudWatch Log Group for payment processor Lambda"
  value       = aws_cloudwatch_log_group.payment_processor.name
}

output "notification_handler_cloudwatch_log_group" {
  description = "CloudWatch Log Group for notification handler Lambda"
  value       = aws_cloudwatch_log_group.notification_handler.name
}

output "dlq_arn" {
  description = "ARN of the Dead Letter Queue (if enabled)"
  value       = var.enable_dlq ? aws_sqs_queue.dlq[0].arn : null
}

output "test_payment_command" {
  description = "AWS CLI command to test the payment processor Lambda"
  value       = <<-EOT
    aws lambda invoke \
      --function-name ${aws_lambda_function.payment_processor.function_name} \
      --payload '{"transaction_type":"authorize","amount":99.99,"currency":"USD","customer_email":"test@example.com"}' \
      --region ${var.aws_region} \
      response.json
  EOT
}

output "payment_processor_function_url" {
  description = "Function URL for direct invocation of payment processor"
  value       = aws_lambda_function_url.payment_processor.function_url
}

output "subscription_confirmation_note" {
  description = "Note about SNS subscription confirmation"
  value       = length(var.email_subscriptions) > 0 || length(var.sms_subscriptions) > 0 ? "⚠️  Important: Check your email/SMS for SNS subscription confirmation links!" : "No subscriptions configured. Add email_subscriptions or sms_subscriptions variables."
}

