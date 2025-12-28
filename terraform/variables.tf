variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "payment-notification"
}

variable "email_subscriptions" {
  description = "List of email addresses to subscribe to SNS notifications"
  type        = list(string)
  default     = []
  
  validation {
    condition     = alltrue([for email in var.email_subscriptions : can(regex("^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$", email))])
    error_message = "All email addresses must be valid email format."
  }
}

variable "sms_subscriptions" {
  description = "List of phone numbers to subscribe to SNS notifications (E.164 format: +1234567890)"
  type        = list(string)
  default     = []
  
  validation {
    condition     = alltrue([for phone in var.sms_subscriptions : can(regex("^\\+[1-9]\\d{1,14}$", phone))])
    error_message = "All phone numbers must be in E.164 format (e.g., +1234567890)."
  }
}

variable "lambda_runtime" {
  description = "Lambda function runtime"
  type        = string
  default     = "python3.11"
}

variable "lambda_timeout" {
  description = "Lambda function timeout in seconds"
  type        = number
  default     = 30
}

variable "lambda_memory_size" {
  description = "Lambda function memory size in MB"
  type        = number
  default     = 256
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention period in days"
  type        = number
  default     = 7
}

variable "enable_dlq" {
  description = "Enable Dead Letter Queue for failed events"
  type        = bool
  default     = true
}

variable "tags" {
  description = "Additional tags to apply to all resources"
  type        = map(string)
  default     = {}
}

