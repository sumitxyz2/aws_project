# Payment Microservice with EventBridge & SNS Notifications

A complete serverless payment notification system built on AWS using Lambda, EventBridge, and SNS. This project demonstrates event-driven architecture with Infrastructure as Code (Terraform).

## 🏗️ Architecture

```mermaid
flowchart TB
    Client[Client/API] --> PaymentLambda[Payment Processor Lambda]
    PaymentLambda -->|Publish Event| EventBridge[EventBridge Custom Bus]
    EventBridge -->|Filter: status=success| EventRule[EventBridge Rule]
    EventRule --> NotificationLambda[Notification Handler Lambda]
    NotificationLambda --> SNS[SNS Topic]
    SNS --> Email[📧 Email Subscribers]
    SNS --> SMS[📱 SMS Subscribers]
    EventRule -.->|Failed Events| DLQ[Dead Letter Queue]
    
    style PaymentLambda fill:#FF9900
    style NotificationLambda fill:#FF9900
    style EventBridge fill:#E7157B
    style SNS fill:#DD344C
    style DLQ fill:#5294CF
```

## 📋 Components

### 1. Payment Processor Lambda
- Simulates payment processing (authorize, capture, refund)
- Publishes structured events to custom EventBridge bus
- Includes payment validation and error handling
- Direct invocation via Lambda Function URL (for testing)

### 2. EventBridge Configuration
- **Custom Event Bus**: Dedicated bus for payment events
- **Event Rule**: Filters events where `status = "success"`
- **Dead Letter Queue**: Captures failed event processing
- **Retry Policy**: Automatic retries with exponential backoff

### 3. Notification Handler Lambda
- Triggered by EventBridge on successful payments
- Formats professional email notifications
- Creates concise SMS messages
- Publishes to SNS with message attributes

### 4. SNS Topic
- Multi-protocol support (Email, SMS)
- Message formatting for different protocols
- Subscription confirmation workflow
- Delivery retry policies

## 📁 Project Structure

```
event_notification_aws/
├── lambda/
│   ├── payment-processor/
│   │   ├── index.py              # Payment processing logic
│   │   └── requirements.txt      # Python dependencies
│   └── notification-handler/
│       ├── index.py              # Notification formatting & SNS publish
│       └── requirements.txt      # Python dependencies
├── terraform/
│   ├── main.tf                   # Provider configuration
│   ├── variables.tf              # Input variables
│   ├── outputs.tf                # Output values
│   ├── iam.tf                    # IAM roles and policies
│   ├── eventbridge.tf            # EventBridge bus, rules, DLQ
│   ├── lambda.tf                 # Lambda functions & monitoring
│   └── sns.tf                    # SNS topic & subscriptions
├── README.md                     # This file
└── .gitignore                    # Git ignore patterns
```

## 🚀 Getting Started

### Prerequisites

- **AWS Account** with appropriate permissions
- **AWS CLI** configured with credentials
- **Terraform** >= 1.0 (Install from [terraform.io](https://www.terraform.io/downloads))
- **Python** 3.11+ (for local testing)

### Installation Steps

#### 1. Clone or Navigate to Project Directory

```bash
cd event_notification_aws
```

#### 2. Configure Variables

Create a `terraform.tfvars` file in the `terraform/` directory:

```hcl
# terraform/terraform.tfvars

aws_region  = "us-east-1"
environment = "dev"

# Add your email addresses for notifications
email_subscriptions = [
  "your-email@example.com",
  "team@example.com"
]

# Optional: Add SMS subscriptions (E.164 format)
sms_subscriptions = [
  "+1234567890"
]

# Optional: Custom tags
tags = {
  Team       = "DevOps"
  CostCenter = "Engineering"
}
```

#### 3. Initialize Terraform

```bash
cd terraform
terraform init
```

This will:
- Download required provider plugins (AWS, Archive)
- Initialize the backend
- Prepare the working directory

#### 4. Review the Execution Plan

```bash
terraform plan
```

This shows you:
- Resources to be created
- IAM roles and policies
- Estimated costs

#### 5. Deploy Infrastructure

```bash
terraform apply
```

Type `yes` when prompted to create resources.

**Deployment typically takes 2-3 minutes.**

#### 6. Confirm SNS Subscriptions

After deployment:
- Check your email inbox for SNS subscription confirmation
- Click the "Confirm subscription" link in each email
- SMS subscriptions are automatically confirmed

**⚠️ Important:** Notifications won't work until subscriptions are confirmed!

## 🧪 Testing

### Method 1: Using AWS CLI

```bash
# Get the Lambda function URL from Terraform outputs
terraform output payment_processor_lambda_name

# Invoke the payment processor
aws lambda invoke \
  --function-name payment-notification-payment-processor-dev \
  --payload '{
    "transaction_type": "authorize",
    "amount": 99.99,
    "currency": "USD",
    "customer_email": "customer@example.com",
    "customer_id": "cust_12345"
  }' \
  --region us-east-1 \
  response.json

# View the response
cat response.json
```

### Method 2: Using Lambda Function URL

```bash
# Get the Function URL
FUNCTION_URL=$(terraform output -raw payment_processor_function_url 2>/dev/null || \
  aws lambda get-function-url-config \
    --function-name payment-notification-payment-processor-dev \
    --query 'FunctionUrl' --output text)

# Test with curl
curl -X POST $FUNCTION_URL \
  -H "Content-Type: application/json" \
  -d '{
    "transaction_type": "authorize",
    "amount": 149.99,
    "currency": "USD",
    "customer_email": "test@example.com"
  }'
```

### Method 3: Using AWS Console

1. Go to **AWS Lambda Console**
2. Find `payment-notification-payment-processor-dev`
3. Click **Test** tab
4. Create test event with JSON payload:

```json
{
  "transaction_type": "capture",
  "amount": 250.00,
  "currency": "USD",
  "customer_email": "console-test@example.com",
  "customer_id": "cust_console_001"
}
```

5. Click **Test** button

### Expected Flow

1. **Payment Processor** processes the payment → publishes event to EventBridge
2. **EventBridge Rule** filters for `status: "success"`
3. **Notification Lambda** receives event → formats message
4. **SNS** sends notifications to all subscribers
5. **You receive** formatted email and/or SMS

## 📧 Sample Notification

### Email Format

```
╔══════════════════════════════════════════════════════════════╗
║          PAYMENT NOTIFICATION - SUCCESS                    
╚══════════════════════════════════════════════════════════════╝

Dear Valued Customer,

Your payment transaction has been processed successfully.

═══════════════════════════════════════════════════════════════
TRANSACTION DETAILS
═══════════════════════════════════════════════════════════════

Payment ID:          pay_a1b2c3d4e5f6
Transaction Type:    AUTHORIZE
Amount:              USD 99.99
Status:              SUCCESS
Customer ID:         cust_12345
Customer Email:      customer@example.com
Timestamp:           2025-12-28T10:30:00Z

═══════════════════════════════════════════════════════════════
```

### SMS Format

```
Payment SUCCESS: USD 99.99
ID: pay_a1b2c3d4e5f6
Thank you!
```

## 📊 Monitoring & Logs

### CloudWatch Logs

View logs for debugging:

```bash
# Payment Processor logs
aws logs tail /aws/lambda/payment-notification-payment-processor-dev --follow

# Notification Handler logs
aws logs tail /aws/lambda/payment-notification-notification-handler-dev --follow
```

### CloudWatch Alarms

The system includes pre-configured alarms:
- Lambda error rate monitoring
- SNS failed notification alerts
- Dead Letter Queue message alerts

### EventBridge Metrics

Monitor in AWS Console:
- EventBridge → Event buses → payment-notification-event-bus-dev
- View: Invocations, Failed invocations, Throttled events

## 🔒 Security Features

✅ **IAM Least Privilege**: Each Lambda has minimal required permissions  
✅ **Resource-based Policies**: SNS topic only accessible by notification Lambda  
✅ **Event Filtering**: EventBridge filters events before Lambda invocation  
✅ **Encryption**: All data encrypted at rest (AWS managed keys)  
✅ **CloudWatch Logging**: Full audit trail of all operations  
✅ **VPC Support**: Can be configured for VPC deployment (update Lambda config)

## 🎛️ Configuration Options

### Terraform Variables

| Variable | Description | Default | Required |
|----------|-------------|---------|----------|
| `aws_region` | AWS region | `us-east-1` | No |
| `environment` | Environment name | `dev` | No |
| `email_subscriptions` | List of emails | `[]` | Yes* |
| `sms_subscriptions` | List of phone numbers | `[]` | Yes* |
| `lambda_runtime` | Python runtime | `python3.11` | No |
| `lambda_timeout` | Timeout in seconds | `30` | No |
| `lambda_memory_size` | Memory in MB | `256` | No |
| `enable_dlq` | Enable Dead Letter Queue | `true` | No |
| `log_retention_days` | Log retention period | `7` | No |

*At least one subscription type required for notifications

## 📤 Outputs

After successful deployment, Terraform provides:

```bash
# View all outputs
terraform output

# Specific outputs
terraform output event_bus_arn
terraform output sns_topic_arn
terraform output payment_processor_lambda_name
```

## 🧹 Cleanup

To destroy all resources:

```bash
cd terraform
terraform destroy
```

Type `yes` when prompted.

**Note:** This will delete:
- All Lambda functions
- EventBridge rules and custom bus
- SNS topic and subscriptions
- IAM roles and policies
- CloudWatch log groups
- Dead Letter Queue

## 🔧 Troubleshooting

### Issue: Not receiving notifications

**Solutions:**
1. Confirm SNS subscriptions (check email/SMS)
2. Verify Lambda execution: `aws logs tail /aws/lambda/payment-notification-notification-handler-dev`
3. Check EventBridge rule is enabled
4. Ensure payment status is `"success"`

### Issue: Permission denied errors

**Solutions:**
1. Verify AWS CLI credentials: `aws sts get-caller-identity`
2. Check IAM policies in `terraform/iam.tf`
3. Review CloudWatch logs for specific permission errors

### Issue: Terraform apply fails

**Solutions:**
1. Run `terraform init -upgrade`
2. Check AWS service quotas (Lambda concurrent executions, SNS topics)
3. Verify unique resource names (no conflicts in region)

### Issue: Events not reaching EventBridge

**Solutions:**
1. Check Payment Lambda logs for event publishing
2. Verify EventBridge custom bus exists
3. Test event pattern matching in EventBridge console

## 📚 Additional Resources

- [AWS Lambda Documentation](https://docs.aws.amazon.com/lambda/)
- [Amazon EventBridge Documentation](https://docs.aws.amazon.com/eventbridge/)
- [Amazon SNS Documentation](https://docs.aws.amazon.com/sns/)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)

## 🤝 Contributing

To extend this system:

1. **Add new event types**: Update EventBridge rules in `terraform/eventbridge.tf`
2. **Custom notification templates**: Modify `lambda/notification-handler/index.py`
3. **Additional integrations**: Add new SNS subscriptions or Lambda targets
4. **Multi-region**: Duplicate Terraform modules with different regions

## 📝 License

This project is provided as-is for educational and development purposes.

## 💡 Use Cases

- **E-commerce platforms**: Payment confirmation notifications
- **SaaS applications**: Subscription payment alerts
- **Financial services**: Transaction notifications
- **Event-driven microservices**: Decoupled service communication
- **Audit & compliance**: Payment event logging and notifications

---

**Built with ❤️ using AWS Serverless & Terraform**

For questions or issues, check CloudWatch Logs first, then review the architecture diagram.

