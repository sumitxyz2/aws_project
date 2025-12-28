import json
import boto3
import os
from datetime import datetime
from decimal import Decimal
import uuid

# Initialize AWS clients
eventbridge = boto3.client('events')

# Get environment variables
EVENT_BUS_NAME = os.environ.get('EVENT_BUS_NAME', 'payment-event-bus')


def lambda_handler(event, context):
    """
    Payment Processing Lambda Handler
    Simulates payment processing and publishes events to EventBridge
    """
    
    try:
        # Parse incoming request
        body = json.loads(event.get('body', '{}')) if isinstance(event.get('body'), str) else event
        
        # Extract payment details
        transaction_type = body.get('transaction_type', 'authorize')
        amount = float(body.get('amount', 0))
        currency = body.get('currency', 'USD')
        customer_email = body.get('customer_email', 'customer@example.com')
        customer_id = body.get('customer_id', f'cust_{uuid.uuid4().hex[:8]}')
        
        # Generate payment ID
        payment_id = f'pay_{uuid.uuid4().hex[:12]}'
        
        # Simulate payment processing logic
        payment_status = process_payment(amount, transaction_type)
        
        # Prepare event for EventBridge
        event_detail = {
            'payment_id': payment_id,
            'transaction_type': transaction_type,
            'amount': amount,
            'currency': currency,
            'status': payment_status,
            'customer': {
                'id': customer_id,
                'email': customer_email
            },
            'timestamp': datetime.utcnow().isoformat() + 'Z',
            'metadata': {
                'processing_time_ms': 150,
                'gateway': 'stripe-simulator'
            }
        }
        
        # Publish event to EventBridge
        response = eventbridge.put_events(
            Entries=[
                {
                    'Source': 'payment.microservice',
                    'DetailType': 'Payment Transaction',
                    'Detail': json.dumps(event_detail),
                    'EventBusName': EVENT_BUS_NAME
                }
            ]
        )
        
        print(f"Event published to EventBridge: {json.dumps(event_detail)}")
        print(f"EventBridge response: {response}")
        
        # Return response
        return {
            'statusCode': 200,
            'headers': {
                'Content-Type': 'application/json',
                'Access-Control-Allow-Origin': '*'
            },
            'body': json.dumps({
                'message': 'Payment processed successfully',
                'payment_id': payment_id,
                'status': payment_status,
                'amount': amount,
                'currency': currency,
                'event_published': response['FailedEntryCount'] == 0
            })
        }
        
    except Exception as e:
        print(f"Error processing payment: {str(e)}")
        return {
            'statusCode': 500,
            'headers': {
                'Content-Type': 'application/json'
            },
            'body': json.dumps({
                'message': 'Payment processing failed',
                'error': str(e)
            })
        }


def process_payment(amount, transaction_type):
    """
    Simulates payment processing logic
    Returns success or failure based on simple business rules
    """
    
    # Simple validation rules
    if amount <= 0:
        return 'failed'
    
    if amount > 10000:
        return 'failed'  # Simulating amount limit
    
    if transaction_type not in ['authorize', 'capture', 'refund']:
        return 'failed'
    
    # Simulate 95% success rate (for demo purposes)
    # In production, this would call actual payment gateway
    import random
    if random.random() < 0.95:
        return 'success'
    else:
        return 'failed'

