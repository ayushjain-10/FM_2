#!/bin/bash

# LocalStack Metrics Collection Script
# Collects system and application metrics during load testing

OUTPUT_DIR=${1:-"metrics/localstack/$(date +%Y%m%d_%H%M%S)"}
DURATION=${2:-300}  # 5 minutes default
INTERVAL=${3:-5}    # 5 second intervals

echo "📊 Collecting LocalStack metrics..."
echo "Output directory: $OUTPUT_DIR"
echo "Duration: $DURATION seconds"
echo "Interval: $INTERVAL seconds"

mkdir -p $OUTPUT_DIR

# Function to collect system metrics
collect_system_metrics() {
    local timestamp=$(date +%s)
    local output_file="$OUTPUT_DIR/system_metrics.csv"

    # Create header if file doesn't exist
    if [ ! -f "$output_file" ]; then
        echo "timestamp,cpu_user,cpu_system,cpu_idle,memory_used,memory_free,memory_total" > "$output_file"
    fi

    # Collect CPU and memory stats
    local cpu_stats=$(top -b -n 1 | grep "Cpu(s)" | awk '{print $2","$4","$8}')
    local mem_stats=$(free | grep Mem | awk '{print $3","$4","$2}')

    echo "$timestamp,$cpu_stats,$mem_stats" >> "$output_file"
}

# Function to collect Docker stats
collect_docker_stats() {
    local timestamp=$(date +%s)
    local output_file="$OUTPUT_DIR/docker_stats.csv"

    # Create header if file doesn't exist
    if [ ! -f "$output_file" ]; then
        echo "timestamp,container_name,cpu_percent,mem_usage,mem_percent,net_io,block_io" > "$output_file"
    fi

    # Collect Docker stats
    docker stats --no-stream --format "{{.Name}},{{.CPUPerc}},{{.MemUsage}},{{.MemPerc}},{{.NetIO}},{{.BlockIO}}" | \
    while IFS= read -r line; do
        echo "$timestamp,$line" >> "$output_file"
    done
}

# Function to collect application health metrics
collect_app_metrics() {
    local timestamp=$(date +%s)
    local output_file="$OUTPUT_DIR/app_health.csv"

    # Create header if file doesn't exist
    if [ ! -f "$output_file" ]; then
        echo "timestamp,response_time,status_code" > "$output_file"
    fi

    # Test health endpoint with timing
    local start_time=$(date +%s%N)
    local response=$(curl -s -w "%{http_code}" -o /dev/null http://localhost:8080/health)
    local end_time=$(date +%s%N)
    local response_time=$(( (end_time - start_time) / 1000000 ))  # Convert to milliseconds

    echo "$timestamp,$response_time,$response" >> "$output_file"
}

# Function to collect LocalStack service health
collect_localstack_health() {
    local timestamp=$(date +%s)
    local output_file="$OUTPUT_DIR/localstack_health.json"

    # Get LocalStack health status
    curl -s http://localhost:4566/_localstack/health > "$output_file"
}

# Main collection loop
echo "Starting metrics collection for $DURATION seconds..."

END_TIME=$(( $(date +%s) + DURATION ))

while [ $(date +%s) -lt $END_TIME ]; do
    collect_system_metrics
    collect_docker_stats
    collect_app_metrics

    # Collect LocalStack health every 30 seconds
    if [ $(( $(date +%s) % 30 )) -eq 0 ]; then
        collect_localstack_health
    fi

    sleep $INTERVAL
done

echo "✅ Metrics collection complete!"
echo "Results saved to: $OUTPUT_DIR"

# Generate summary
echo "Generating summary..."
python3 -c "
import pandas as pd
import json
import os

output_dir = '$OUTPUT_DIR'

# System metrics summary
if os.path.exists(f'{output_dir}/system_metrics.csv'):
    df = pd.read_csv(f'{output_dir}/system_metrics.csv')
    summary = {
        'cpu_user_avg': df['cpu_user'].mean(),
        'cpu_user_max': df['cpu_user'].max(),
        'memory_used_avg': df['memory_used'].mean() / 1024 / 1024,  # MB
        'memory_used_max': df['memory_used'].max() / 1024 / 1024,  # MB
        'samples': len(df)
    }
    with open(f'{output_dir}/summary.json', 'w') as f:
        json.dump(summary, f, indent=2)

print('Summary generated successfully')
" 2>/dev/null || echo "Python not available for summary generation"

echo "📁 Files created:"
ls -la $OUTPUT_DIR
