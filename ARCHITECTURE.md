# Architecture Documentation

## System Overview

This is a serverless, event-driven payment notification system built on AWS. It demonstrates modern cloud architecture patterns including:

- **Event-Driven Architecture**: Decoupled services communicating via events
- **Serverless Computing**: No server management, auto-scaling
- **Infrastructure as Code**: Fully reproducible via Terraform
- **Observability**: Comprehensive logging and monitoring

## Architecture Diagram

```mermaid
graph TB
    subgraph Client[Client Layer]
        API[API/Client Request]
    end
    
    subgraph Compute[Compute Layer]
        PaymentLambda[Payment Processor Lambda]
        NotificationLambda[Notification Handler Lambda]
    end
    
    subgraph EventProcessing[Event Processing Layer]
        EventBridge[EventBridge Custom Bus]
        EventRule[EventBridge Rule<br/>filter: status=success]
        DLQ[(Dead Letter Queue)]
    end
    
    subgraph Notification[Notification Layer]
        SNS[SNS Topic]
        Email[Email Protocol]
        SMS[SMS Protocol]
    end
    
    subgraph Monitoring[Monitoring & Logging]
        CloudWatch[CloudWatch Logs]
        Alarms[CloudWatch Alarms]
    end
    
    API --> PaymentLambda
    PaymentLambda -->|1. Put Event| EventBridge
    EventBridge -->|2. Evaluate| EventRule
    EventRule -->|3a. Match| NotificationLambda
    EventRule -->|3b. Failed| DLQ
    NotificationLambda -->|4. Publish| SNS
    SNS -->|5a. Deliver| Email
    SNS -->|5b. Deliver| SMS
    
    PaymentLambda -.-> CloudWatch
    NotificationLambda -.-> CloudWatch
    EventBridge -.-> CloudWatch
    CloudWatch -.-> Alarms
    
    style PaymentLambda fill:#FF9900
    style NotificationLambda fill:#FF9900
    style EventBridge fill:#E7157B
    style SNS fill:#DD344C
    style DLQ fill:#5294CF
```

## Component Details

### 1. Payment Processor Lambda

**Purpose**: Simulates payment processing and emits events

**Responsibilities**:
- Receive payment requests (authorize, capture, refund)
- Validate payment data
- Process payment logic (success/failure determination)
- Publish structured events to EventBridge
- Return response to caller

**Event Schema**:
```json
{
  "source": "payment.microservice",
  "detail-type": "Payment Transaction",
  "detail": {
    "payment_id": "pay_xxxxx",
    "transaction_type": "authorize|capture|refund",
    "amount": 99.99,
    "currency": "USD",
    "status": "success|failed",
    "customer": {
      "id": "cust_xxxxx",
      "email": "customer@example.com"
    },
    "timestamp": "2025-12-28T10:30:00Z",
    "metadata": {}
  }
}
```

**Triggers**:
- Direct Lambda invocation via AWS CLI/SDK
- Lambda Function URL (HTTP endpoint)
- API Gateway (can be added)

**Permissions**:
- `events:PutEvents` on custom EventBridge bus
- `logs:CreateLogStream`, `logs:PutLogEvents`

### 2. EventBridge

**Purpose**: Event routing and filtering hub

**Components**:

#### Custom Event Bus
- Name: `payment-event-bus-{environment}`
- Receives events from payment processor
- Isolated from default bus for security

#### Event Rule
- Name: `payment-success-rule-{environment}`
- Event Pattern:
  ```json
  {
    "source": ["payment.microservice"],
    "detail-type": ["Payment Transaction"],
    "detail": {
      "status": ["success"]
    }
  }
  ```
- **Only matches successful payments**
- Failed payments are ignored (not sent to notification Lambda)

#### Retry Policy
- Maximum event age: 1 hour
- Maximum retry attempts: 2
- Exponential backoff

#### Dead Letter Queue
- Captures events that fail after retries
- Retention: 14 days
- CloudWatch alarm when messages appear

### 3. Notification Handler Lambda

**Purpose**: Format and send notifications

**Responsibilities**:
- Receive successful payment events from EventBridge
- Extract payment details
- Format professional email message
- Format concise SMS message
- Publish to SNS with proper message structure
- Handle errors gracefully

**Message Formatting**:
- **Email**: Multi-line formatted text with payment details
- **SMS**: Concise summary with payment ID and amount
- **Message Attributes**: payment_id, status, amount for filtering

**Permissions**:
- `sns:Publish` on payment notifications topic
- `logs:CreateLogStream`, `logs:PutLogEvents`

### 4. SNS Topic

**Purpose**: Multi-channel notification delivery

**Features**:
- Multi-protocol support (Email, SMS, HTTP, etc.)
- Message filtering capabilities
- Delivery retry with exponential backoff
- Subscription confirmation workflow

**Message Structure**:
```json
{
  "default": "Short SMS message",
  "email": "Detailed formatted email",
  "sms": "Short SMS message"
}
```

**Subscriptions**:
- Email: Requires confirmation via email link
- SMS: Auto-confirmed in most regions
- Extensible: Can add Lambda, SQS, HTTP endpoints

### 5. IAM Security

**Principle**: Least Privilege Access

**Payment Processor Role**:
- Assume role: Lambda service
- Permissions: PutEvents (EventBridge), CloudWatch Logs

**Notification Handler Role**:
- Assume role: Lambda service
- Permissions: SNS Publish, CloudWatch Logs

**EventBridge Role**:
- Assume role: EventBridge service
- Permissions: Invoke Lambda, SQS SendMessage (DLQ)

**SNS Topic Policy**:
- Only notification Lambda can publish
- Source ARN condition enforced

### 6. Monitoring & Observability

#### CloudWatch Logs
- **Payment Processor**: `/aws/lambda/payment-notification-payment-processor-{env}`
- **Notification Handler**: `/aws/lambda/payment-notification-notification-handler-{env}`
- Retention: Configurable (default 7 days)

#### CloudWatch Alarms
1. **Lambda Error Rate**: Alerts when errors exceed threshold
2. **SNS Failed Notifications**: Alerts on delivery failures
3. **DLQ Messages**: Alerts when events land in DLQ

#### Metrics
- Lambda invocations, duration, errors
- EventBridge matched/failed events
- SNS published/failed notifications
- SQS DLQ message count

## Data Flow

### Successful Payment Flow

```
1. Client → Payment Lambda
   POST {amount: 99.99, transaction_type: "authorize"}

2. Payment Lambda → EventBridge
   PutEvents({status: "success", ...})

3. EventBridge → Evaluates Rules
   Matches: status == "success"

4. EventBridge → Notification Lambda
   Invokes with event payload

5. Notification Lambda → Formats Message
   Email: Professional formatted text
   SMS: Concise summary

6. Notification Lambda → SNS
   Publish with message structure

7. SNS → Subscribers
   Email delivered to inbox
   SMS delivered to phone
```

### Failed Payment Flow

```
1. Client → Payment Lambda
   POST {amount: -10}  # Invalid

2. Payment Lambda → EventBridge
   PutEvents({status: "failed", ...})

3. EventBridge → Evaluates Rules
   No match: status != "success"

4. Event Discarded
   No further processing
   (Optional: Add rule for failed events)
```

### Error Handling Flow

```
1. EventBridge → Notification Lambda
   Invokes with event

2. Notification Lambda → Error Occurs
   (e.g., SNS service unavailable)

3. Lambda → Returns Error
   Exception raised

4. EventBridge → Retries
   Retry #1 after 20s
   Retry #2 after 40s

5. All Retries Failed → DLQ
   Event sent to Dead Letter Queue

6. DLQ → CloudWatch Alarm
   Alert triggered for investigation
```

## Scalability

### Auto-Scaling
- **Lambda**: Automatically scales to 1000 concurrent executions (default)
- **EventBridge**: Handles unlimited events per second
- **SNS**: Handles unlimited publish requests

### Performance
- **Latency**: Typical end-to-end < 1 second
- **Throughput**: Can handle 1000+ payments/second
- **Cost**: Pay-per-use, no idle costs

### Bottlenecks
- **SNS Email**: ~10 emails/second soft limit (can request increase)
- **SNS SMS**: Varies by country (~20/second in US)
- **Lambda Concurrency**: 1000 default (can request increase)

## Security Considerations

### In Transit
- ✅ All AWS service communication uses TLS 1.2+
- ✅ Lambda Function URL supports HTTPS only
- ✅ SNS email links are HTTPS

### At Rest
- ✅ CloudWatch Logs encrypted with AWS managed keys
- ✅ SQS DLQ encrypted with AWS managed keys
- ✅ Can enable customer-managed KMS keys

### Access Control
- ✅ IAM roles with minimal permissions
- ✅ Resource-based policies on SNS topic
- ✅ EventBridge rule targets specific Lambda only
- ✅ No public access to Lambda (except Function URL)

### Compliance
- ✅ CloudWatch Logs provide audit trail
- ✅ All events are immutable and timestamped
- ✅ SNS delivery logs can be enabled
- ✅ VPC deployment supported (requires NAT Gateway)

## Cost Analysis

### Per-Transaction Cost (Approximate)

**Assumptions**: 
- 1000 transactions/day
- 30 days/month
- 2 email subscriptions
- Average Lambda execution: 200ms

| Service | Unit Cost | Usage | Monthly Cost |
|---------|-----------|-------|--------------|
| Lambda (Payment) | $0.20/1M requests | 30K invocations | $0.01 |
| Lambda (Notification) | $0.20/1M requests | 30K invocations | $0.01 |
| Lambda (Compute) | $0.0000166667/GB-second | 1.5K GB-seconds | $0.03 |
| EventBridge | $1.00/1M events | 30K events | $0.03 |
| SNS (Email) | $2.00/100K emails | 60K emails | $1.20 |
| CloudWatch Logs | $0.50/GB | 0.1 GB | $0.05 |
| **Total** | | | **~$1.33/month** |

**Free Tier** (first 12 months):
- Lambda: 1M requests + 400K GB-seconds free
- SNS: 1000 email notifications free
- CloudWatch: 5GB logs free
- EventBridge: Not in free tier

### Cost Optimization
- Use log retention policies (7 days vs 30 days)
- Filter events at EventBridge (reduce Lambda invocations)
- Batch SNS notifications (if real-time not required)
- Use reserved concurrency to prevent runaway costs

## Deployment Strategies

### Environments

**Development**:
```hcl
environment = "dev"
log_retention_days = 7
enable_dlq = true
lambda_memory_size = 256
```

**Production**:
```hcl
environment = "prod"
log_retention_days = 30
enable_dlq = true
lambda_memory_size = 512
# Add VPC configuration
# Enable X-Ray tracing
# Use reserved concurrency
```

### Multi-Region
To deploy in multiple regions:
1. Duplicate Terraform workspace
2. Change `aws_region` variable
3. Update resource naming to include region
4. Consider Route53 for global endpoint

### CI/CD Integration
```yaml
# Example GitHub Actions
- terraform init
- terraform plan
- terraform apply -auto-approve  # Only on main branch
```

## Extensions & Customization

### Add More Event Types
```hcl
# New rule for failed payments
resource "aws_cloudwatch_event_rule" "payment_failed" {
  event_pattern = jsonencode({
    detail = {
      status = ["failed"]
    }
  })
}
```

### Add API Gateway
```hcl
# REST API for payment processing
resource "aws_api_gateway_rest_api" "payment_api" {
  name = "payment-api"
}
```

### Add DynamoDB for State
```hcl
# Store payment records
resource "aws_dynamodb_table" "payments" {
  name = "payments"
  hash_key = "payment_id"
}
```

### Add Step Functions for Workflow
```hcl
# Multi-step payment processing
resource "aws_sfn_state_machine" "payment_workflow" {
  # Orchestrate authorization → capture → notification
}
```

## Troubleshooting Guide

### Event Not Reaching Lambda

**Check**:
1. EventBridge rule is enabled
2. Event matches rule pattern exactly
3. Lambda has proper permissions
4. Check CloudWatch Logs for rule execution

**Debug**:
```bash
# Enable rule debugging
aws events put-events --entries file://test-event.json
```

### Notification Not Delivered

**Check**:
1. SNS subscriptions confirmed
2. Lambda successfully invoked
3. SNS publish succeeded (check logs)
4. Email not in spam folder

**Debug**:
```bash
# Test SNS directly
aws sns publish \
  --topic-arn $TOPIC_ARN \
  --message "Test"
```

### High Costs

**Investigate**:
1. Check Lambda invocation count (throttling/loops?)
2. Check SNS publish count (duplicate sends?)
3. Review CloudWatch Logs size
4. Check for DLQ message accumulation

---

**Architecture Version**: 1.0  
**Last Updated**: December 2025  
**Terraform Version**: >= 1.0  
**AWS Provider**: ~> 5.0

