# Deployment Checklist

Use this checklist to ensure successful deployment and testing of the Payment Notification System.

## Pre-Deployment

- [ ] AWS CLI installed and configured
  ```bash
  aws --version
  aws sts get-caller-identity
  ```

- [ ] Terraform installed (>= 1.0)
  ```bash
  terraform --version
  ```

- [ ] Python 3.11+ installed (for local Lambda testing)
  ```bash
  python --version
  ```

## Configuration

- [ ] Copy example variables file
  ```bash
  cd terraform
  cp terraform.tfvars.example terraform.tfvars
  ```

- [ ] Update `terraform.tfvars` with:
  - [ ] Your AWS region
  - [ ] Your email address(es)
  - [ ] Optional: SMS phone numbers in E.164 format
  - [ ] Optional: Custom tags

- [ ] Review variable values
  ```bash
  cat terraform.tfvars
  ```

## Deployment

- [ ] Initialize Terraform
  ```bash
  cd terraform
  terraform init
  ```

- [ ] Validate configuration
  ```bash
  terraform validate
  ```

- [ ] Review execution plan
  ```bash
  terraform plan
  ```
  
  **Expected resources:** ~25-30 resources including:
  - 2 Lambda functions
  - 1 EventBridge bus
  - 1 EventBridge rule
  - 1 SNS topic
  - Multiple IAM roles/policies
  - CloudWatch log groups
  - DLQ (if enabled)

- [ ] Apply infrastructure
  ```bash
  terraform apply
  ```
  Type `yes` when prompted.

- [ ] Save outputs
  ```bash
  terraform output > ../deployment-outputs.txt
  ```

## Post-Deployment

- [ ] Confirm SNS email subscription(s)
  - Check inbox for "AWS Notification - Subscription Confirmation"
  - Click "Confirm subscription" link
  - Verify confirmation page loads

- [ ] (Optional) Confirm SMS subscription
  - Text message arrives automatically
  - Reply with confirmation if required

- [ ] Verify Lambda functions deployed
  ```bash
  aws lambda list-functions --query 'Functions[?contains(FunctionName, `payment-notification`)].FunctionName'
  ```

- [ ] Verify EventBridge bus created
  ```bash
  aws events list-event-buses --query 'EventBuses[?contains(Name, `payment`)].Name'
  ```

- [ ] Verify SNS topic created
  ```bash
  aws sns list-topics --query 'Topics[?contains(TopicArn, `payment`)].TopicArn'
  ```

## Testing

### Test 1: Direct Lambda Invocation

- [ ] Get Lambda function name
  ```bash
  cd terraform
  FUNCTION_NAME=$(terraform output -raw payment_processor_lambda_name)
  echo $FUNCTION_NAME
  ```

- [ ] Invoke with test payload
  ```bash
  aws lambda invoke \
    --function-name $FUNCTION_NAME \
    --payload file://../test-payloads/success-payment.json \
    --cli-binary-format raw-in-base64-out \
    response.json
  
  cat response.json
  ```

- [ ] Check response contains:
  - `statusCode: 200`
  - `payment_id` value
  - `status: "success"`
  - `event_published: true`

### Test 2: Lambda Function URL

- [ ] Get Function URL
  ```bash
  FUNCTION_URL=$(terraform output -raw payment_processor_function_url)
  echo $FUNCTION_URL
  ```

- [ ] Test with curl
  ```bash
  curl -X POST $FUNCTION_URL \
    -H "Content-Type: application/json" \
    -d @../test-payloads/large-payment.json
  ```

### Test 3: Verify Event Flow

- [ ] Check Payment Processor logs
  ```bash
  aws logs tail /aws/lambda/$FUNCTION_NAME --follow --format short
  ```
  Look for: "Event published to EventBridge"

- [ ] Check EventBridge metrics
  - Open AWS Console → EventBridge → Event buses
  - Select your custom bus
  - View "Monitoring" tab
  - Verify invocations count increases

- [ ] Check Notification Handler logs
  ```bash
  NOTIF_FUNCTION=$(terraform output -raw notification_handler_lambda_name)
  aws logs tail /aws/lambda/$NOTIF_FUNCTION --follow
  ```
  Look for: "SNS notification sent successfully"

### Test 4: Notification Delivery

- [ ] Check email inbox
  - Subject: "Payment SUCCESS: USD X.XX"
  - Body contains formatted payment details
  - All transaction information present

- [ ] (If SMS enabled) Check phone
  - Message received with payment summary
  - Contains payment ID and amount

## Validation Checklist

- [ ] **Lambda Functions**: Both functions show "Active" state
- [ ] **EventBridge Rule**: Shows "Enabled" status
- [ ] **SNS Subscriptions**: Show "Confirmed" status
- [ ] **CloudWatch Logs**: Both log groups have recent entries
- [ ] **Notifications**: Email/SMS received successfully
- [ ] **IAM Roles**: No permission errors in logs
- [ ] **Cost**: Review AWS Cost Explorer (should be ~$0 for testing)

## Monitoring Setup

- [ ] Create CloudWatch Dashboard (optional)
  - Lambda invocations
  - EventBridge matched events
  - SNS published messages
  - Error rates

- [ ] Set up billing alerts
  ```bash
  # Enable billing alerts in AWS Console
  # Set threshold (e.g., $1, $5, $10)
  ```

- [ ] Configure CloudWatch alarms (already created by Terraform)
  - [ ] Lambda errors alarm
  - [ ] SNS failed notifications
  - [ ] DLQ messages

## Troubleshooting

If issues occur:

1. **Check CloudWatch Logs**
   ```bash
   # Recent errors in Payment Processor
   aws logs filter-log-events \
     --log-group-name "/aws/lambda/$FUNCTION_NAME" \
     --filter-pattern "ERROR"
   ```

2. **Verify IAM Permissions**
   ```bash
   # Check role policies
   aws iam get-role-policy \
     --role-name payment-notification-payment-processor-role-dev \
     --policy-name payment-notification-payment-processor-policy
   ```

3. **Test EventBridge Pattern**
   - Go to EventBridge Console
   - Select your rule
   - Use "Send sample event" to test pattern matching

4. **Check DLQ for failed events**
   ```bash
   DLQ_URL=$(aws sqs list-queues --query 'QueueUrls[?contains(@, `payment-notification-dlq`)]' --output text)
   aws sqs receive-message --queue-url $DLQ_URL
   ```

## Cleanup (When Done)

- [ ] Destroy all resources
  ```bash
  cd terraform
  terraform destroy
  ```
  Type `yes` when prompted.

- [ ] Verify deletion
  ```bash
  aws lambda list-functions --query 'Functions[?contains(FunctionName, `payment`)].FunctionName'
  # Should return empty
  ```

- [ ] Check for lingering resources
  - CloudWatch Log Groups (may need manual deletion)
  - S3 buckets (if you configured remote state)

---

## Success Criteria ✅

Your deployment is successful when:

1. ✅ All Terraform resources created without errors
2. ✅ SNS subscriptions confirmed
3. ✅ Test payment triggers notification
4. ✅ Email received with formatted details
5. ✅ No errors in CloudWatch Logs
6. ✅ EventBridge rule shows matched events

## Notes

- First deployment: ~3-5 minutes
- SNS subscription confirmation: Must be done within 3 days
- CloudWatch Logs: Available immediately after first execution
- Costs: Minimal for testing (<$0.01 for typical testing)

---

**Need Help?** Check the README.md troubleshooting section or review CloudWatch Logs for detailed error messages.

