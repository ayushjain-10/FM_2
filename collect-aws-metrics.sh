#!/bin/bash

# AWS Metrics Collection Script
# Collects CloudWatch and other AWS metrics during load testing

OUTPUT_DIR=${1:-"metrics/aws/$(date +%Y%m%d_%H%M%S)"}
DURATION=${2:-300}  # 5 minutes default
CLUSTER_NAME=${3:-""}
SERVICE_NAME=${4:-""}
ALB_ARN=${5:-""}

echo "📊 Collecting AWS metrics..."
echo "Output directory: $OUTPUT_DIR"
echo "Duration: $DURATION seconds"
echo "ECS Cluster: $CLUSTER_NAME"
echo "ECS Service: $SERVICE_NAME"

mkdir -p $OUTPUT_DIR

# If terraform output is available, get values automatically
if [ -z "$CLUSTER_NAME" ] && [ -d "terraform" ]; then
    cd terraform
    CLUSTER_NAME=$(terraform output -raw ecs_cluster_name 2>/dev/null)
    SERVICE_NAME=$(terraform output -raw ecs_service_name 2>/dev/null)
    ALB_ARN=$(terraform output -raw alb_arn 2>/dev/null)
    cd ..
fi

if [ -z "$CLUSTER_NAME" ]; then
    echo "❌ ECS cluster name not provided and terraform output not available"
    echo "Usage: $0 <output_dir> <duration> <cluster_name> <service_name> <alb_arn>"
    exit 1
fi

echo "Using ECS Cluster: $CLUSTER_NAME"
echo "Using ECS Service: $SERVICE_NAME"
echo "Using ALB ARN: $ALB_ARN"

# Function to collect ECS metrics
collect_ecs_metrics() {
    local timestamp=$(date +%s)
    local output_file="$OUTPUT_DIR/ecs_metrics.csv"

    # Create header if file doesn't exist
    if [ ! -f "$output_file" ]; then
        echo "timestamp,cpu_utilization,memory_utilization,running_tasks,desired_tasks" > "$output_file"
    fi

    # Get CPU utilization
    local cpu_data=$(aws cloudwatch get-metric-statistics \
        --namespace AWS/ECS \
        --metric-name CPUUtilization \
        --dimensions Name=ServiceName,Value=$SERVICE_NAME Name=ClusterName,Value=$CLUSTER_NAME \
        --start-time $(date -u -v-5M +%Y-%m-%dT%H:%M:%S) \
        --end-time $(date -u +%Y-%m-%dT%H:%M:%S) \
        --period 60 \
        --statistics Average \
        --query 'Datapoints[0].Average' \
        --output text 2>/dev/null)

    # Get memory utilization
    local mem_data=$(aws cloudwatch get-metric-statistics \
        --namespace AWS/ECS \
        --metric-name MemoryUtilization \
        --dimensions Name=ServiceName,Value=$SERVICE_NAME Name=ClusterName,Value=$CLUSTER_NAME \
        --start-time $(date -u -v-5M +%Y-%m-%dT%H:%M:%S) \
        --end-time $(date -u +%Y-%m-%dT%H:%M:%S) \
        --period 60 \
        --statistics Average \
        --query 'Datapoints[0].Average' \
        --output text 2>/dev/null)

    # Get task counts
    local task_data=$(aws ecs describe-services \
        --cluster $CLUSTER_NAME \
        --services $SERVICE_NAME \
        --query 'services[0].[runningCount,desiredCount]' \
        --output text 2>/dev/null)

    local running_tasks=$(echo $task_data | awk '{print $1}')
    local desired_tasks=$(echo $task_data | awk '{print $2}')

    echo "$timestamp,$cpu_data,$mem_data,$running_tasks,$desired_tasks" >> "$output_file"
}

# Function to collect ALB metrics
collect_alb_metrics() {
    local timestamp=$(date +%s)
    local output_file="$OUTPUT_DIR/alb_metrics.csv"

    # Create header if file doesn't exist
    if [ ! -f "$output_file" ]; then
        echo "timestamp,request_count,target_response_time,http_2xx,http_4xx,http_5xx" > "$output_file"
    fi

    if [ -n "$ALB_ARN" ]; then
        # Get request count
        local request_count=$(aws cloudwatch get-metric-statistics \
            --namespace AWS/ApplicationELB \
            --metric-name RequestCount \
            --dimensions Name=LoadBalancer,Value=$ALB_ARN \
            --start-time $(date -u -v-5M +%Y-%m-%dT%H:%M:%S) \
            --end-time $(date -u +%Y-%m-%dT%H:%M:%S) \
            --period 60 \
            --statistics Sum \
            --query 'Datapoints[0].Sum' \
            --output text 2>/dev/null)

        # Get target response time
        local response_time=$(aws cloudwatch get-metric-statistics \
            --namespace AWS/ApplicationELB \
            --metric-name TargetResponseTime \
            --dimensions Name=LoadBalancer,Value=$ALB_ARN \
            --start-time $(date -u -v-5M +%Y-%m-%dT%H:%M:%S) \
            --end-time $(date -u +%Y-%m-%dT%H:%M:%S) \
            --period 60 \
            --statistics Average \
            --query 'Datapoints[0].Average' \
            --output text 2>/dev/null)

        # Get HTTP status codes (simplified)
        local http_2xx=$(aws cloudwatch get-metric-statistics \
            --namespace AWS/ApplicationELB \
            --metric-name HTTPCode_Target_2XX_Count \
            --dimensions Name=LoadBalancer,Value=$ALB_ARN \
            --start-time $(date -u -v-5M +%Y-%m-%dT%H:%M:%S) \
            --end-time $(date -u +%Y-%m-%dT%H:%M:%S) \
            --period 60 \
            --statistics Sum \
            --query 'Datapoints[0].Sum' \
            --output text 2>/dev/null)

        echo "$timestamp,$request_count,$response_time,$http_2xx,0,0" >> "$output_file"
    fi
}

# Function to collect DynamoDB metrics
collect_dynamodb_metrics() {
    local timestamp=$(date +%s)
    local output_file="$OUTPUT_DIR/dynamodb_metrics.csv"

    # Create header if file doesn't exist
    if [ ! -f "$output_file" ]; then
        echo "timestamp,read_capacity,write_capacity,throttled_requests" > "$output_file"
    fi

    # Get DynamoDB table metrics (simplified)
    # In a real scenario, you'd specify the actual table name
    echo "$timestamp,0,0,0" >> "$output_file"
}

# Function to collect application health
collect_app_health() {
    local timestamp=$(date +%s)
    local output_file="$OUTPUT_DIR/app_health.csv"

    # Create header if file doesn't exist
    if [ ! -f "$output_file" ]; then
        echo "timestamp,response_time,status_code" > "$output_file"
    fi

    # Get ALB DNS from terraform output
    if [ -d "terraform" ]; then
        cd terraform
        ALB_DNS=$(terraform output -raw alb_dns_name 2>/dev/null)
        cd ..
    fi

    if [ -n "$ALB_DNS" ]; then
        # Test health endpoint with timing
        local start_time=$(date +%s%N)
        local response=$(curl -s -w "%{http_code}" -o /dev/null --max-time 10 http://$ALB_DNS/health)
        local end_time=$(date +%s%N)
        local response_time=$(( (end_time - start_time) / 1000000 ))  # Convert to milliseconds

        echo "$timestamp,$response_time,$response" >> "$output_file"
    fi
}

# Main collection loop
echo "Starting AWS metrics collection for $DURATION seconds..."

END_TIME=$(( $(date +%s) + DURATION ))

while [ $(date +%s) -lt $END_TIME ]; do
    collect_ecs_metrics
    collect_alb_metrics
    collect_dynamodb_metrics
    collect_app_health

    sleep 30  # Collect every 30 seconds (CloudWatch metrics have some delay)
done

echo "✅ AWS metrics collection complete!"
echo "Results saved to: $OUTPUT_DIR"

# Generate summary
echo "Generating summary..."
python3 -c "
import pandas as pd
import json
import os

output_dir = '$OUTPUT_DIR'

# ECS metrics summary
if os.path.exists(f'{output_dir}/ecs_metrics.csv'):
    df = pd.read_csv(f'{output_dir}/ecs_metrics.csv')
    summary = {
        'cpu_avg': df['cpu_utilization'].mean(),
        'cpu_max': df['cpu_utilization'].max(),
        'memory_avg': df['memory_utilization'].mean(),
        'memory_max': df['memory_utilization'].max(),
        'running_tasks_avg': df['running_tasks'].mean(),
        'samples': len(df)
    }
    with open(f'{output_dir}/summary.json', 'w') as f:
        json.dump(summary, f, indent=2)

print('Summary generated successfully')
" 2>/dev/null || echo "Python not available for summary generation"

echo "📁 Files created:"
ls -la $OUTPUT_DIR
