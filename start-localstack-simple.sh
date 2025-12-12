#!/bin/bash

echo "🚀 Starting LocalStack..."

# Start LocalStack only
docker-compose -f docker-compose.localstack.yml up -d localstack

# Wait for LocalStack
echo "Waiting for LocalStack..."
sleep 20

# Initialize resources
echo "Initializing AWS resources..."
./init-localstack.sh

# Now start the app
echo "Starting application..."
docker-compose -f docker-compose.localstack.yml up -d app

# Wait for app
echo "Waiting for application..."
sleep 10

# Test
curl -f http://localhost:8080/health

if [ $? -eq 0 ]; then
    echo "✅ LocalStack deployment successful!"
else
    echo "❌ Application not ready yet"
fi
