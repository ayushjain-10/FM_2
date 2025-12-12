#!/bin/bash

echo "🚀 Deploying application to LocalStack..."

# Build the application
echo "Building application..."
cd src
go build -o server .
cd ..

# Start LocalStack (assumes it's already running)
echo "Checking LocalStack status..."
curl -s http://localhost:4566/_localstack/health > /dev/null
if [ $? -ne 0 ]; then
    echo "❌ LocalStack is not running. Please start it with: localstack start --detached"
    exit 1
fi

# Set AWS environment for LocalStack
export AWS_ACCESS_KEY_ID=test
export AWS_SECRET_ACCESS_KEY=test
export AWS_DEFAULT_REGION=us-west-2
export AWS_ENDPOINT_URL=http://localhost:4566

# Create DynamoDB table
echo "Creating DynamoDB table..."
aws dynamodb create-table \
  --table-name shopping-cart \
  --attribute-definitions \
    AttributeName=customer_id,AttributeType=S \
    AttributeName=cart_id,AttributeType=S \
  --key-schema \
    AttributeName=customer_id,KeyType=HASH \
    AttributeName=cart_id,KeyType=RANGE \
  --billing-mode PAY_PER_REQUEST \
  --endpoint-url http://localhost:4566

# Add GSI for customer queries
echo "Adding CustomerIndex GSI..."
aws dynamodb update-table \
  --table-name shopping-cart \
  --attribute-definitions AttributeName=customer_id,AttributeType=S \
  --global-secondary-index-updates '[{"Create":{"IndexName":"CustomerIndex","KeySchema":[{"AttributeName":"customer_id","KeyType":"HASH"}],"Projection":{"ProjectionType":"ALL"}}}]' \
  --endpoint-url http://localhost:4566

# Create SNS topic
echo "Creating SNS topic..."
aws sns create-topic \
  --name order-processing-events \
  --endpoint-url http://localhost:4566

# Create SQS queue
echo "Creating SQS queue..."
aws sqs create-queue \
  --queue-name order-processing-queue \
  --endpoint-url http://localhost:4566

# Subscribe SQS to SNS
echo "Subscribing SQS to SNS..."
aws sns subscribe \
  --topic-arn arn:aws:sns:us-west-2:000000000000:order-processing-events \
  --protocol sqs \
  --notification-endpoint arn:aws:sqs:us-west-2:000000000000:order-processing-queue \
  --endpoint-url http://localhost:4566

# Start the application
echo "Starting application..."
cd src
AWS_ENDPOINT_URL=http://localhost:4566 AWS_REGION=us-west-2 USE_LOCALSTACK=true DYNAMODB_TABLE_NAME=shopping-cart ./server &
APP_PID=$!
cd ..

# Wait for app to start
sleep 3

# Test health
if curl -f http://localhost:8080/health > /dev/null 2>&1; then
    echo "✅ LocalStack deployment successful!"
    echo ""
    echo "Application endpoints:"
    echo "- Health: http://localhost:8080/health"
    echo "- Products: http://localhost:8080/products"
    echo "- Search: http://localhost:8080/products/search?q=Alpha"
    echo "- Shopping Cart (DynamoDB): http://localhost:8080/shopping-carts/dynamodb"
    echo ""
    echo "To run load tests:"
    echo "cd locust && python3 -m venv .venv && source .venv/bin/activate && pip install -r requirements.txt"
    echo "locust -f locustfile_hw6.py --host http://localhost:8080"
    echo ""
    echo "To stop: kill $APP_PID"
else
    echo "❌ Application failed to start"
    kill $APP_PID 2>/dev/null
    exit 1
fi
