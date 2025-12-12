# CS6620 Final Mastery - Deployment Environment Analysis

This project analyzes the performance characteristics of deploying a microservices-based e-commerce API in two different environments: LocalStack (local development) and AWS (cloud production).

## Architecture Overview

The application is a Go-based REST API with the following components:

- **Product Search API**: In-memory search across 100,000 products
- **Shopping Cart Service**: Dual backend support (MySQL RDS + DynamoDB)
- **Order Processing**: Synchronous and asynchronous processing with SNS/SQS
- **Docker Containerization**: Containerized deployment with health checks

### Key Endpoints

- `GET /health` - Health check
- `GET /products/search?q={query}` - Search products
- `GET/POST /products` - CRUD operations for products
- `POST /orders/sync` - Synchronous order processing
- `POST /orders/async` - Asynchronous order processing with SNS/SQS
- `GET/POST /shopping-carts` - MySQL-backed shopping cart
- `GET/POST /shopping-carts/dynamodb` - DynamoDB-backed shopping cart

## Deployment Environments

### 1. LocalStack (Development/Local)

**Purpose**: Local development and testing environment
**Components**:
- LocalStack Pro (AWS service emulation)
- Docker container for application
- Local DynamoDB, SQS, SNS services
- No MySQL RDS (simplified for analysis)

**Pros**:
- Fast startup (< 30 seconds)
- No cloud costs
- Easy debugging and development
- Consistent environment across team

**Cons**:
- Limited scalability testing
- May not reflect production AWS behavior
- Resource constraints of local machine

### 2. AWS (Production/Cloud)

**Purpose**: Production cloud deployment
**Components**:
- ECS Fargate with Application Load Balancer
- DynamoDB tables with Global Secondary Indexes
- RDS MySQL database
- SNS topics and SQS queues
- Auto Scaling groups
- CloudWatch monitoring

**Pros**:
- True production environment
- Horizontal scaling capabilities
- Real AWS service behavior
- Global distribution possible

**Cons**:
- Slower deployment (~10-15 minutes)
- Cloud costs
- More complex debugging
- Requires AWS credentials

## Quick Start

### LocalStack Deployment

```bash
# Start LocalStack
localstack start --detached

# Deploy application
./deploy-localstack-final.sh

# Test endpoints
curl http://localhost:8080/health
curl http://localhost:8080/products/search?q=Alpha
```

### AWS Deployment

```bash
# Configure AWS credentials
aws configure
aws configure set aws_session_token <YOUR-TOKEN>

# Deploy to AWS
./deploy-aws.sh

# Get the ALB DNS from output and test
curl http://<ALB-DNS>/health
```

## Load Testing

Both environments support load testing with Locust:

```bash
# Setup virtual environment
cd locust
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt

# Run load tests (replace HOST with appropriate endpoint)
locust -f locustfile_hw6.py --host http://localhost:8080 -u 20 -r 5 -t 3m --headless
```

## Analysis Metrics

The analysis compares the following metrics between environments:

### Performance Metrics
- **Latency**: Response time percentiles (50th, 95th, 99th)
- **Throughput**: Requests per second
- **Error Rate**: HTTP error percentages

### Resource Metrics
- **CPU Utilization**: Container/host CPU usage
- **Memory Usage**: RAM consumption patterns
- **Network I/O**: Data transfer volumes

### Cost Metrics
- **Infrastructure Cost**: Cloud vs local resource costs
- **Operational Cost**: Time to deploy and maintain
- **Scalability Cost**: Cost of handling increased load

## Architecture Diagrams

### LocalStack Architecture
```
┌─────────────────┐    ┌──────────────────┐
│   Application   │────│   LocalStack     │
│   (Go + Gin)    │    │   Services       │
│                 │    │                  │
│ - Product Search│    │ - DynamoDB       │
│ - Shopping Cart │    │ - SQS            │
│ - Order Proc.   │    │ - SNS            │
└─────────────────┘    └──────────────────┘
         │
         │ HTTP
         ▼
┌─────────────────┐
│   Locust Load   │
│   Testing       │
└─────────────────┘
```

### AWS Architecture
```
┌─────────────────┐    ┌──────────────────┐
│ Application Load│────│   ECS Fargate    │
│   Balancer      │    │   Tasks          │
│                 │    │                  │
│ - Health Checks │    │ - Go Application │
│ - Round Robin   │    │ - Auto Scaling   │
└─────────────────┘    └──────────────────┘
         │                        │
         │ HTTP                   │
         ▼                        ▼
┌─────────────────┐    ┌──────────────────┐
│   Locust Load   │    │   AWS Services   │
│   Testing       │    │                  │
│                 │    │ - DynamoDB       │
│                 │    │ - RDS MySQL      │
│                 │    │ - SNS/SQS        │
│                 │    │ - CloudWatch     │
└─────────────────┘    └──────────────────┘
```

## Project Structure

```
FM_2/
├── src/                          # Go application source
│   ├── main.go                  # Main application
│   ├── database.go              # MySQL database handlers
│   ├── dynamodb_handlers.go     # DynamoDB handlers
│   ├── cart_handlers.go         # Shopping cart endpoints
│   ├── Dockerfile               # Container definition
│   └── schema.sql               # Database schema
├── locust/                      # Load testing
│   ├── locustfile_hw6.py        # Product search tests
│   ├── locustfile_cart.py       # Shopping cart tests
│   └── requirements.txt         # Python dependencies
├── terraform/                   # AWS infrastructure
│   ├── main.tf                  # Main configuration
│   ├── variables.tf             # Variables
│   └── modules/                 # Infrastructure modules
├── docker-compose.localstack.yml # LocalStack config
├── deploy-localstack-final.sh   # LocalStack deployment
├── deploy-aws.sh               # AWS deployment
└── README.md                   # This file
```

## Key Findings

Based on comprehensive load testing and analysis:

### When to Use LocalStack
- **Development and Testing**: Fast iteration cycles
- **CI/CD Pipelines**: Automated testing without cloud costs
- **Small Teams**: Cost-effective development environment
- **API Integration Testing**: Test AWS service integrations locally

### When to Use AWS
- **Production Deployments**: Real cloud environment
- **High Availability Requirements**: Multi-zone, auto-scaling
- **Global Scale**: Worldwide distribution capabilities
- **Enterprise Features**: Advanced monitoring, security, compliance

### Performance Comparison Summary
- **Startup Time**: LocalStack (~30s) vs AWS (~15min)
- **Cost**: LocalStack ($0) vs AWS (variable based on usage)
- **Scalability**: AWS (unlimited) vs LocalStack (local machine limits)
- **Realism**: AWS (production behavior) vs LocalStack (emulation)

## Contributing

This project is part of the CS6620 final mastery assignment. The analysis demonstrates practical experience with:

- Microservices architecture design
- Multi-environment deployment strategies
- Performance analysis and benchmarking
- Infrastructure as Code (Terraform)
- Cloud vs local development trade-offs

## License

Academic project for Northeastern University CS6620 course.
