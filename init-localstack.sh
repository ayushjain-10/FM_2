#!/bin/bash

# Wait for LocalStack to be ready
echo "Waiting for LocalStack to be ready..."
while ! curl -s http://localhost:4566/_localstack/health | grep -q '"dynamodb": "available"'; do
  echo "Waiting for LocalStack..."
  sleep 5
done

echo "LocalStack is ready. Initializing resources..."

# Set AWS CLI to use LocalStack
export AWS_ACCESS_KEY_ID=test
export AWS_SECRET_ACCESS_KEY=test
export AWS_DEFAULT_REGION=us-west-2
export AWS_ENDPOINT_URL=http://localhost:4566

# Configure AWS CLI to use LocalStack
aws configure set aws_access_key_id test
aws configure set aws_secret_access_key test
aws configure set region us-west-2

# Create DynamoDB table for shopping cart
echo "Creating DynamoDB table..."
aws dynamodb create-table \
  --table-name shopping-cart \
  --attribute-definitions \
    AttributeName=customer_id,AttributeType=S \
    AttributeName=id,AttributeType=S \
  --key-schema \
    AttributeName=customer_id,AttributeType=S \
    AttributeName=id,AttributeType=S \
  --billing-mode PAY_PER_REQUEST \
  --endpoint-url http://localhost:4566

# Create SNS topic for order processing
echo "Creating SNS topic..."
aws sns create-topic \
  --name order-processing-events \
  --endpoint-url http://localhost:4566

# Get SNS topic ARN
SNS_TOPIC_ARN=$(aws sns list-topics --endpoint-url http://localhost:4566 | jq -r '.Topics[0].TopicArn')

# Create SQS queue for order processing
echo "Creating SQS queue..."
aws sqs create-queue \
  --queue-name order-processing-queue \
  --endpoint-url http://localhost:4566

# Get SQS queue URL
SQS_QUEUE_URL=$(aws sqs get-queue-url --queue-name order-processing-queue --endpoint-url http://localhost:4566 | jq -r '.QueueUrl')

# Subscribe SQS queue to SNS topic
echo "Subscribing SQS queue to SNS topic..."
aws sns subscribe \
  --topic-arn $SNS_TOPIC_ARN \
  --protocol sqs \
  --notification-endpoint $SQS_QUEUE_URL \
  --endpoint-url http://localhost:4566

# Set SQS policy to allow SNS to send messages
SQS_ARN=$(aws sqs get-queue-attributes --queue-url $SQS_QUEUE_URL --attribute-names QueueArn --endpoint-url http://localhost:4566 | jq -r '.Attributes.QueueArn')

aws sqs set-queue-attributes \
  --queue-url $SQS_QUEUE_URL \
  --attributes '{
    "Policy": "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Principal\":{\"AWS\":\"*\"},\"Action\":\"SQS:SendMessage\",\"Resource\":\"'$SQS_ARN'\",\"Condition\":{\"ArnEquals\":{\"aws:SourceArn\":\"'$SNS_TOPIC_ARN'\"}}}]}" }' \
  --endpoint-url http://localhost:4566

# Create RDS MySQL instance in LocalStack
echo "Creating RDS MySQL instance..."
aws rds create-db-instance \
  --db-instance-identifier shopping-cart-db \
  --db-instance-class db.t3.micro \
  --engine mysql \
  --master-username root \
  --master-user-password password123 \
  --allocated-storage 20 \
  --endpoint-url http://localhost:4566

# Wait for RDS instance to be available
echo "Waiting for RDS instance to be available..."
aws rds wait db-instance-available \
  --db-instance-identifier shopping-cart-db \
  --endpoint-url http://localhost:4566

# Get RDS endpoint
RDS_ENDPOINT=$(aws rds describe-db-instances \
  --db-instance-identifier shopping-cart-db \
  --endpoint-url http://localhost:4566 | jq -r '.DBInstances[0].Endpoint.Address')

echo "RDS endpoint: $RDS_ENDPOINT"

# Create database and tables
echo "Creating database schema..."
mysql -h $RDS_ENDPOINT -P 4510 -u root -ppassword123 << 'EOF'
CREATE DATABASE IF NOT EXISTS shopping_cart;
USE shopping_cart;

CREATE TABLE IF NOT EXISTS carts (
    id VARCHAR(255) PRIMARY KEY,
    customer_id INT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS cart_items (
    id INT AUTO_INCREMENT PRIMARY KEY,
    cart_id VARCHAR(255) NOT NULL,
    product_id VARCHAR(255) NOT NULL,
    quantity INT NOT NULL,
    price DECIMAL(10,2) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (cart_id) REFERENCES carts(id) ON DELETE CASCADE
);

CREATE INDEX idx_cart_customer ON carts(customer_id);
CREATE INDEX idx_cart_items_cart ON cart_items(cart_id);
EOF

echo "LocalStack initialization complete!"
echo "Resources created:"
echo "- DynamoDB table: shopping-cart"
echo "- SNS topic: order-processing-events"
echo "- SQS queue: order-processing-queue"
echo "- RDS MySQL: shopping-cart-db"
echo "- Database: shopping_cart with tables: carts, cart_items"
