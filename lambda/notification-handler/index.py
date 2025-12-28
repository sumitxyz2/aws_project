import json
import boto3
import os
from datetime import datetime

# Initialize AWS clients
sns = boto3.client('sns')

# Get environment variables
SNS_TOPIC_ARN = os.environ.get('SNS_TOPIC_ARN')


def lambda_handler(event, context):
    """
    Notification Handler Lambda
    Triggered by EventBridge on successful payment events
    Sends formatted notifications via SNS
    """
    
    try:
        print(f"Received event: {json.dumps(event)}")
        
        # Extract payment details from EventBridge event
        detail = event.get('detail', {})
        
        payment_id = detail.get('payment_id')
        transaction_type = detail.get('transaction_type')
        amount = detail.get('amount')
        currency = detail.get('currency')
        status = detail.get('status')
        customer = detail.get('customer', {})
        timestamp = detail.get('timestamp')
        
        # Format the email message
        email_subject, email_body = format_email_message(
            payment_id=payment_id,
            transaction_type=transaction_type,
            amount=amount,
            currency=currency,
            status=status,
            customer=customer,
            timestamp=timestamp
        )
        
        # Format SMS message (shorter version)
        sms_message = format_sms_message(
            payment_id=payment_id,
            amount=amount,
            currency=currency,
            status=status
        )
        
        # Publish to SNS with message attributes for filtering
        response = sns.publish(
            TopicArn=SNS_TOPIC_ARN,
            Subject=email_subject,
            Message=json.dumps({
                'default': sms_message,
                'email': email_body,
                'sms': sms_message
            }),
            MessageStructure='json',
            MessageAttributes={
                'payment_id': {
                    'DataType': 'String',
                    'StringValue': payment_id
                },
                'status': {
                    'DataType': 'String',
                    'StringValue': status
                },
                'amount': {
                    'DataType': 'Number',
                    'StringValue': str(amount)
                }
            }
        )
        
        print(f"SNS notification sent successfully: {response['MessageId']}")
        
        return {
            'statusCode': 200,
            'body': json.dumps({
                'message': 'Notification sent successfully',
                'message_id': response['MessageId']
            })
        }
        
    except Exception as e:
        print(f"Error sending notification: {str(e)}")
        raise e


def format_email_message(payment_id, transaction_type, amount, currency, status, customer, timestamp):
    """
    Formats a professional HTML-style email message for payment notifications
    """
    
    subject = f"Payment {status.upper()}: {currency} {amount:.2f}"
    
    # Create formatted email body
    body = f"""
╔══════════════════════════════════════════════════════════════╗
║          PAYMENT NOTIFICATION - {status.upper()}                    
╚══════════════════════════════════════════════════════════════╝

Dear Valued Customer,

Your payment transaction has been processed successfully.

═══════════════════════════════════════════════════════════════
TRANSACTION DETAILS
═══════════════════════════════════════════════════════════════

Payment ID:          {payment_id}
Transaction Type:    {transaction_type.upper()}
Amount:              {currency} {amount:.2f}
Status:              {status.upper()}
Customer ID:         {customer.get('id', 'N/A')}
Customer Email:      {customer.get('email', 'N/A')}
Timestamp:           {timestamp}

═══════════════════════════════════════════════════════════════

✓ This is an automated notification from your Payment Service
✓ Please keep this confirmation for your records
✓ If you did not authorize this transaction, please contact support

═══════════════════════════════════════════════════════════════
NEED HELP?
═══════════════════════════════════════════════════════════════

Support Email: support@paymentservice.com
Support Phone: +1-800-PAYMENT
Business Hours: 24/7

═══════════════════════════════════════════════════════════════

Thank you for your business!

Best regards,
Payment Services Team

---
This is an automated message. Please do not reply to this email.
    """
    
    return subject, body.strip()


def format_sms_message(payment_id, amount, currency, status):
    """
    Formats a short SMS message for payment notifications
    """
    
    message = f"Payment {status.upper()}: {currency} {amount:.2f}\nID: {payment_id}\nThank you!"
    
    return message

