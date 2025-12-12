#!/bin/bash

# Simple load testing script using curl and parallel
# This provides basic load testing without requiring Locust setup

HOST=${1:-"http://localhost:8080"}
CONCURRENT_USERS=${2:-10}
DURATION=${3:-60}  # seconds
OUTPUT_DIR=${4:-"load_test_results/$(date +%Y%m%d_%H%M%S)"}

echo "🚀 Running simple load test..."
echo "Host: $HOST"
echo "Concurrent users: $CONCURRENT_USERS"
echo "Duration: $DURATION seconds"
echo "Output: $OUTPUT_DIR"

mkdir -p $OUTPUT_DIR

# Function to run a single user session
run_user_session() {
    local user_id=$1
    local results_file="$OUTPUT_DIR/user_${user_id}.csv"

    echo "timestamp,endpoint,response_time,status_code,success" > "$results_file"

    local end_time=$(( $(date +%s) + DURATION ))

    while [ $(date +%s) -lt $end_time ]; do
        # Test different endpoints with different probabilities
        local rand=$((RANDOM % 100))

        if [ $rand -lt 70 ]; then
            # 70% - Product search
            local start=$(date +%s%N)
            local response=$(curl -s -w "%{http_code}" -o /dev/null "$HOST/products/search?q=Alpha")
            local end=$(date +%s%N)
            local response_time=$(( (end - start) / 1000000 ))  # milliseconds
            local success=$([ "$response" = "200" ] && echo "true" || echo "false")
            echo "$(date +%s),search,$response_time,$response,$success" >> "$results_file"

        elif [ $rand -lt 85 ]; then
            # 15% - Get products
            local start=$(date +%s%N)
            local response=$(curl -s -w "%{http_code}" -o /dev/null "$HOST/products")
            local end=$(date +%s%N)
            local response_time=$(( (end - start) / 1000000 ))
            local success=$([ "$response" = "200" ] && echo "true" || echo "false")
            echo "$(date +%s),get_products,$response_time,$response,$success" >> "$results_file"

        elif [ $rand -lt 95 ]; then
            # 10% - Health check
            local start=$(date +%s%N)
            local response=$(curl -s -w "%{http_code}" -o /dev/null "$HOST/health")
            local end=$(date +%s%N)
            local response_time=$(( (end - start) / 1000000 ))
            local success=$([ "$response" = "200" ] && echo "true" || echo "false")
            echo "$(date +%s),health,$response_time,$response,$success" >> "$results_file"

        else
            # 5% - Get product by ID
            local product_id=$((RANDOM % 100000 + 1))
            local start=$(date +%s%N)
            local response=$(curl -s -w "%{http_code}" -o /dev/null "$HOST/products/$product_id")
            local end=$(date +%s%N)
            local response_time=$(( (end - start) / 1000000 ))
            local success=$([ "$response" = "200" ] && echo "true" || echo "false")
            echo "$(date +%s),get_product,$response_time,$response,$success" >> "$results_file"
        fi

        # Random delay between requests (100-500ms)
        local delay=$((RANDOM % 400 + 100))
        sleep $(echo "scale=3; $delay/1000" | bc 2>/dev/null || echo "0.2")
    done

    echo "User $user_id completed"
}

# Start background metric collection if script exists
if [ -f "../collect-localstack-metrics.sh" ]; then
    echo "Starting metrics collection..."
    ../collect-localstack-metrics.sh "$OUTPUT_DIR" "$DURATION" &
    METRICS_PID=$!
fi

# Start user sessions in parallel
echo "Starting $CONCURRENT_USERS user sessions..."
for i in $(seq 1 $CONCURRENT_USERS); do
    run_user_session $i &
    USER_PIDS="$USER_PIDS $!"
    # Stagger user starts slightly
    sleep 0.1
done

# Wait for all user sessions to complete
echo "Waiting for test completion..."
for pid in $USER_PIDS; do
    wait $pid
done

# Stop metrics collection
if [ -n "$METRICS_PID" ]; then
    kill $METRICS_PID 2>/dev/null
    wait $METRICS_PID 2>/dev/null
fi

# Generate summary report
echo "Generating summary report..."
python3 -c "
import pandas as pd
import glob
import json
import os

output_dir = '$OUTPUT_DIR'
all_files = glob.glob(f'{output_dir}/user_*.csv')

if all_files:
    # Combine all user results
    df_list = []
    for file in all_files:
        df = pd.read_csv(file)
        df_list.append(df)

    combined_df = pd.concat(df_list, ignore_index=True)

    # Calculate summary statistics
    summary = {
        'total_requests': len(combined_df),
        'successful_requests': len(combined_df[combined_df['success'] == True]),
        'failed_requests': len(combined_df[combined_df['success'] == False]),
        'success_rate': (len(combined_df[combined_df['success'] == True]) / len(combined_df)) * 100,
        'avg_response_time': combined_df['response_time'].mean(),
        'median_response_time': combined_df['response_time'].median(),
        '95th_percentile': combined_df['response_time'].quantile(0.95),
        '99th_percentile': combined_df['response_time'].quantile(0.99),
        'min_response_time': combined_df['response_time'].min(),
        'max_response_time': combined_df['response_time'].max(),
        'requests_per_second': len(combined_df) / ($DURATION * $CONCURRENT_USERS),
        'test_duration': $DURATION,
        'concurrent_users': $CONCURRENT_USERS
    }

    # Endpoint breakdown
    endpoint_stats = combined_df.groupby('endpoint').agg({
        'response_time': ['mean', 'median', 'count'],
        'success': 'sum'
    }).round(2)

    summary['endpoint_breakdown'] = endpoint_stats.to_dict()

    # Save summary
    with open(f'{output_dir}/summary.json', 'w') as f:
        json.dump(summary, f, indent=2, default=str)

    print('Summary report generated successfully')
    print(f'Total requests: {summary[\"total_requests\"]}')
    print(f'Success rate: {summary[\"success_rate\"]:.2f}%')
    print(f'Average response time: {summary[\"avg_response_time\"]:.2f}ms')
    print(f'95th percentile: {summary[\"95th_percentile\"]:.2f}ms')
    print(f'Requests/second: {summary[\"requests_per_second\"]:.2f}')

else:
    print('No result files found')
" 2>/dev/null || echo "Python analysis not available"

echo "✅ Load test complete!"
echo "Results saved to: $OUTPUT_DIR"
echo "📁 Files created:"
ls -la $OUTPUT_DIR
