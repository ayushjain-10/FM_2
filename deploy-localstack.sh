#!/bin/bash

echo "🚀 Deploying application to LocalStack..."

# Build the application
echo "Building application..."
cd src
go build -o server .
cd ..

# Start LocalStack and application
echo "Starting LocalStack and application..."
docker-compose -f docker-compose.localstack.yml up -d

# Wait for LocalStack to be ready
echo "Waiting for LocalStack to initialize..."
sleep 30

# Initialize LocalStack resources
echo "Initializing LocalStack resources..."
./init-localstack.sh

# Wait for application to be healthy
echo "Waiting for application to be ready..."
max_attempts=30
attempt=1
while [ $attempt -le $max_attempts ]; do
    if curl -f http://localhost:8080/health > /dev/null 2>&1; then
        echo "✅ Application is ready!"
        break
    fi
    echo "Waiting for application (attempt $attempt/$max_attempts)..."
    sleep 10
    ((attempt++))
done

if [ $attempt -gt $max_attempts ]; then
    echo "❌ Application failed to start"
    exit 1
fi

echo "🎉 LocalStack deployment complete!"
echo ""
echo "Application endpoints:"
echo "- Health: http://localhost:8080/health"
echo "- Products: http://localhost:8080/products"
echo "- Search: http://localhost:8080/products/search?q=Alpha"
echo "- Shopping Cart (MySQL): http://localhost:8080/shopping-carts"
echo "- Shopping Cart (DynamoDB): http://localhost:8080/shopping-carts/dynamodb"
echo ""
echo "To run load tests:"
echo "cd locust && python3 -m venv .venv && source .venv/bin/activate && pip install -r requirements.txt"
echo "locust -f locustfile_hw6.py --host http://localhost:8080"
echo ""
echo "To stop: docker-compose -f docker-compose.localstack.yml down"
