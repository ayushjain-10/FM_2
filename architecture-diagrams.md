# Architecture Diagrams

## LocalStack Deployment Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    LocalStack Environment                   │
│                    (~30 seconds startup)                    │
├─────────────────────────────────────────────────────────────┤
│  ┌─────────────────────────────────────────────────────┐    │
│  │                Application Container                │    │
│  │                                                     │    │
│  │  ┌─────────────────┐    ┌─────────────────────────┐ │    │
│  │  │   Gin HTTP      │────│    In-Memory Store      │ │    │
│  │  │   Server        │    │   (100K Products)       │ │    │
│  │  │   :8080         │    │                         │ │    │
│  │  └─────────────────┘    └─────────────────────────┘ │    │
│  │         │                       │                   │    │
│  │         └───────────────────────┼───────────────────┘    │
│  └─────────────────────────────────┼────────────────────────┘
│                                    │
│  ┌─────────────────────────────────┼────────────────────────┐
│  │          LocalStack Services    │                        │
│  │                                 │                        │
│  │  ┌─────────────┐  ┌────────────┐  ┌────────────┐         │
│  │  │ DynamoDB    │  │   SQS      │  │   SNS      │         │
│  │  │ (Shopping   │  │ (Async     │  │ (Order     │         │
│  │  │  Cart)      │  │  Processing│  │  Events)   │         │
│  │  └─────────────┘  └────────────┘  └────────────┘         │
│  │                                                           │
│  │  ┌─────────────────────────────────────────────────────┐ │
│  │  │                 Docker Bridge Network               │ │
│  │  └─────────────────────────────────────────────────────┘ │
│  └──────────────────────────────────────────────────────────┘
│
│  Key Characteristics:
│  • Single machine deployment
│  • No cloud infrastructure costs
│  • Fast iteration and debugging
│  • Limited to local machine resources
│  • No real AWS service behaviors
└─────────────────────────────────────────────────────────────┘

Client Load ──────────────────────────────────────────────────────┐
                                                                   │
  ┌─────────────────────────────────────────────────────────────┐  │
  │                      Load Testing                           │  │
  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐          │  │
  │  │  Locust     │  │  Custom     │  │  Simple     │          │  │
  │  │  Web UI     │  │  Scripts    │  │  curl-based │          │  │
  │  └─────────────┘  └─────────────┘  └─────────────┘          │  │
  │                                                             │  │
  │  Metrics Collected:                                        │  │
  │  • Response latency (avg: 10.24ms)                        │  │
  │  • Throughput (up to 50+ req/sec)                         │  │
  │  • Success rate (100%)                                    │  │
  │  • Local resource usage                                   │  │
  └─────────────────────────────────────────────────────────────┘  │
                                                                   │
  Performance Baseline:                                           │
  • 5 users × 30s = 466 requests                                │
  • 100% success rate                                           │
  • <25ms response times                                        │
  • Local machine CPU/memory limits                             │
  └───────────────────────────────────────────────────────────────┘
```

## AWS Production Deployment Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                  AWS Cloud Environment                      │
│                 (~10-15 minutes startup)                    │
├─────────────────────────────────────────────────────────────┤
│  ┌─────────────────────────────────────────────────────┐    │
│  │            Application Load Balancer                │    │
│  │                                                     │    │
│  │  ┌─────────────┐    ┌─────────────┐   ┌─────────────┐ │    │
│  │  │ Health      │    │ Round-robin │   │ Auto       │ │    │
│  │  │ Checks      │    │ Load        │   │ Scaling    │ │    │
│  │  │ (every 30s) │    │ Distribution│   │ (70% CPU)  │ │    │
│  │  └─────────────┘    └─────────────┘   └─────────────┘ │    │
│  └─────────────────────────────────────────────────────┘    │
│                              │                              │
│  ┌───────────────────────────┼────────────────────────────┐ │
│  │         ECS Fargate Tasks │                            │ │
│  │  ┌─────────────────────┐  │  ┌─────────────────────┐   │ │
│  │  │   Application       │  │  │   Application       │   │ │
│  │  │   Instance 1        │  │  │   Instance 2        │   │ │
│  │  │  ┌─────────────────┐│  │  │  ┌─────────────────┐│   │ │
│  │  │  │   Gin HTTP      ││  │  │  │   Gin HTTP      ││   │ │
│  │  │  │   Server        ││  │  │  │   Server        ││   │ │
│  │  │  │   :8080         ││  │  │  │   :8080         ││   │ │
│  │  │  └─────────────────┘│  │  │  └─────────────────┘│   │ │
│  │  │         │           │  │  │         │           │   │ │
│  │  └─────────────────────┘  │  └─────────────────────┘   │ │
│  └───────────────────────────┼────────────────────────────┘ │
│                              │                              │
│  ┌───────────────────────────┼────────────────────────────┐ │
│  │         AWS Managed Services │                          │ │
│  │  ┌─────────────┐  ┌────────────┐  ┌────────────┐        │ │
│  │  │ DynamoDB    │  │   SQS      │  │   SNS      │        │ │
│  │  │ (Shopping   │  │ (Async     │  │ (Order     │        │ │
│  │  │  Cart)      │  │  Processing│  │  Events)   │        │ │
│  │  │ Global Sec  │  │ Dead Letter│  │ Encrypted  │        │ │
│  │  │ Indexes     │  │ Queues     │  │ Messages   │        │ │
│  │  └─────────────┘  └────────────┘  └────────────┘        │ │
│  │                                                         │ │
│  │  ┌────────────────────────────────────────────────────┐ │ │
│  │  │              Virtual Private Cloud                │ │ │
│  │  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐ │ │ │
│  │  │  │ Subnet      │  │ Security    │  │ NAT         │ │ │
│  │  │  │ (us-west-2) │  │ Groups      │  │ Gateway     │ │ │
│  │  │  └─────────────┘  └─────────────┘  └─────────────┘ │ │ │
│  │  └────────────────────────────────────────────────────┘ │ │
│  └──────────────────────────────────────────────────────────┘ │
│                                                               │
│  Key Characteristics:                                        │
│  • Multi-AZ deployment                                       │
│  • Auto-scaling based on load                               │
│  • Real AWS service behaviors                               │
│  • Enterprise-grade reliability                             │
│  • Pay-per-use cost model                                   │
└───────────────────────────────────────────────────────────────┘

Client Load ──────────────────────────────────────────────────────┐
                                                                   │
  ┌─────────────────────────────────────────────────────────────┐  │
  │                      Load Testing                           │  │
  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐          │  │
  │  │  Locust     │  │  Custom     │  │  CloudWatch │          │  │
  │  │  Web UI     │  │  Scripts    │  │  Metrics    │          │  │
  │  └─────────────┘  └─────────────┘  └─────────────┘          │  │
  │                                                             │  │
  │  Metrics Collected:                                        │  │
  │  • CloudWatch monitoring                                   │  │
  │  • ALB target response times                               │  │
  │  • ECS CPU/memory utilization                              │  │
  │  • DynamoDB throttles and latency                          │  │
  │  • Geographic distribution                                │  │
  └─────────────────────────────────────────────────────────────┘  │
                                                                   │
  Expected Performance:                                           │
  • Horizontal scaling (2-4 instances)                          │
  • Higher baseline latency due to network                     │
  • True production load handling                              │
  • Cost visibility through AWS billing                        │
  └───────────────────────────────────────────────────────────────┘
```

## Comparative Architecture Analysis

### Deployment Time Comparison
```
LocalStack:     ████████░░░░░░░░░░  ~30 seconds
AWS:           ████████████████████ ~15 minutes
```

### Cost Structure Comparison
```
LocalStack:     ████░░░░░░░░░░░░░░░  ~$0 (local resources only)
AWS:           ████████████████████ Variable (based on usage)
```

### Scalability Comparison
```
LocalStack:     ████████░░░░░░░░░░░ Limited by local machine
AWS:           ████████████████████ Near-unlimited (pay for scale)
```

### Realism Comparison
```
LocalStack:     ██████████░░░░░░░░░ Good for development/testing
AWS:           ████████████████████ Production environment
```

### Development Velocity
```
LocalStack:     ████████████████████ Fast iteration cycles
AWS:           ██████████░░░░░░░░░░ Slower deployment cycles
```

## Service Interaction Diagrams

### Synchronous Request Flow (LocalStack)
```
Client → Gin Router → In-Memory Store → Response
   ↓         ↓            ↓            ↓
   •     Product Search   •            •
   •     Health Check     •            •
   •     Static Data      •            •
```

### Asynchronous Order Processing (Both Environments)
```
Client → Gin Router → SNS Topic → SQS Queue → Worker → Payment → Response
   ↓         ↓            ↓            ↓         ↓        ↓        ↓
   •     Order Submit     •        Order Event   •    Queue Poll   •
   •     202 Accepted     •        Fan-out       •    Process      •
   •     Background       •        Multiple      •    Complete     •
                         •        Workers       •                 •
```

### Shopping Cart Operations (Both Environments)
```
Client → Gin Router → DynamoDB Table → Response
   ↓         ↓            ↓            ↓
   •     CRUD Operations  •        NoSQL         •
   •     Session State    •        Storage       •
   •     Fast Access      •        Scales        •
```

## Key Architecture Decisions

### 1. Service Architecture
- **Microservices Pattern**: Separated concerns (search, cart, orders)
- **API Gateway**: Gin router provides unified interface
- **Event-Driven**: SNS/SQS for async order processing

### 2. Data Storage Strategy
- **In-Memory**: Product catalog (read-heavy, static)
- **DynamoDB**: Shopping carts (flexible schema, scales)
- **LocalStack**: Simulates AWS services for development

### 3. Deployment Strategy
- **Containerization**: Docker for consistent environments
- **Orchestration**: ECS Fargate (serverless containers)
- **Load Balancing**: ALB with health checks and auto-scaling

### 4. Observability
- **Health Checks**: Application and infrastructure monitoring
- **Metrics Collection**: Performance and resource monitoring
- **Load Testing**: Systematic performance validation

## Environment-Specific Optimizations

### LocalStack Optimizations
- **Reduced Complexity**: No RDS for simpler setup
- **Fast Startup**: Local services start quickly
- **Debug-Friendly**: Easy access to logs and data
- **Cost-Free**: No cloud resource consumption

### AWS Optimizations
- **High Availability**: Multi-AZ deployment
- **Auto-Scaling**: Automatic capacity adjustment
- **Security**: VPC, security groups, IAM roles
- **Monitoring**: CloudWatch comprehensive metrics

This architecture demonstrates practical deployment patterns for modern web applications, balancing development velocity with production requirements.
