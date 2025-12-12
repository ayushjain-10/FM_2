#!/bin/bash

echo "🚀 Deploying application to AWS..."

# Check AWS credentials
if ! aws sts get-caller-identity > /dev/null 2>&1; then
    echo "❌ AWS credentials not configured. Please run:"
    echo "aws configure"
    echo "And set your session token with:"
    echo "aws configure set aws_session_token <YOUR-TOKEN>"
    exit 1
fi

# Build the application
echo "Building application..."
cd src
go build -o server .
cd ..

# Initialize and apply Terraform
echo "Initializing Terraform..."
cd terraform
terraform init -upgrade

echo "Applying Terraform infrastructure..."
terraform apply -auto-approve

# Get ECR repository URL
echo "Getting ECR repository URL..."
REPO_URL=$(terraform output -raw ecr_repository_url)
AWS_REGION=$(terraform output -raw region)

# Login to ECR
echo "Logging in to ECR..."
aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $REPO_URL

# Build and push Docker image
echo "Building and pushing Docker image..."
cd ../src
docker build -t fm2-analysis:latest .
docker tag fm2-analysis:latest $REPO_URL:latest
docker push $REPO_URL:latest
cd ../terraform

# Force new ECS deployment
echo "Deploying to ECS..."
aws ecs update-service \
  --cluster $(terraform output -raw ecs_cluster_name) \
  --service $(terraform output -raw ecs_service_name) \
  --force-new-deployment

# Wait for deployment to complete
echo "Waiting for deployment to complete..."
aws ecs wait services-stable \
  --cluster $(terraform output -raw ecs_cluster_name) \
  --services $(terraform output -raw ecs_service_name)

# Get ALB DNS name
ALB_DNS=$(terraform output -raw alb_dns_name)
cd ..

echo "✅ AWS deployment successful!"
echo ""
echo "Application endpoints:"
echo "- ALB DNS: http://$ALB_DNS"
echo "- Health: http://$ALB_DNS/health"
echo "- Products: http://$ALB_DNS/products"
echo "- Search: http://$ALB_DNS/products/search?q=Alpha"
echo "- Shopping Cart (MySQL): http://$ALB_DNS/shopping-carts"
echo "- Shopping Cart (DynamoDB): http://$ALB_DNS/shopping-carts/dynamodb"
echo ""
echo "To run load tests:"
echo "cd locust && python3 -m venv .venv && source .venv/bin/activate && pip install -r requirements.txt"
echo "locust -f locustfile_hw6.py --host http://$ALB_DNS"
echo ""
echo "To destroy infrastructure:"
echo "cd terraform && terraform destroy -auto-approve"
