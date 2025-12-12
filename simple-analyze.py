#!/usr/bin/env python3

import pandas as pd
import glob
import json
import os
import sys

def analyze_load_test_results(results_dir):
    """Analyze load test results and generate summary statistics."""

    print(f"📊 Analyzing results from: {results_dir}")

    # Find all user CSV files
    user_files = glob.glob(os.path.join(results_dir, "user_*.csv"))

    if not user_files:
        print("❌ No user result files found")
        return None

    # Combine all results
    df_list = []
    for file in user_files:
        df = pd.read_csv(file)
        df_list.append(df)

    combined_df = pd.concat(df_list, ignore_index=True)

    # Convert timestamp to datetime
    combined_df['timestamp'] = pd.to_datetime(combined_df['timestamp'], unit='s')

    # Basic statistics
    total_requests = len(combined_df)
    successful_requests = len(combined_df[combined_df['success'] == True])
    failed_requests = len(combined_df[combined_df['success'] == False])
    success_rate = (successful_requests / total_requests) * 100 if total_requests > 0 else 0

    # Response time statistics
    response_times = combined_df['response_time']
    avg_response_time = response_times.mean()
    median_response_time = response_times.median()
    p95_response_time = response_times.quantile(0.95)
    p99_response_time = response_times.quantile(0.99)
    min_response_time = response_times.min()
    max_response_time = response_times.max()

    # Calculate requests per second
    test_duration = (combined_df['timestamp'].max() - combined_df['timestamp'].min()).total_seconds()
    concurrent_users = len(user_files)
    requests_per_second = total_requests / test_duration if test_duration > 0 else 0

    # Endpoint breakdown
    endpoint_stats = combined_df.groupby('endpoint').agg({
        'response_time': ['mean', 'median', 'count'],
        'success': ['sum']
    }).round(2)

    # Create summary dictionary
    summary = {
        'total_requests': total_requests,
        'successful_requests': successful_requests,
        'failed_requests': failed_requests,
        'success_rate': round(success_rate, 2),
        'avg_response_time': round(avg_response_time, 2),
        'median_response_time': round(median_response_time, 2),
        'p95_response_time': round(p95_response_time, 2),
        'p99_response_time': round(p99_response_time, 2),
        'min_response_time': round(min_response_time, 2),
        'max_response_time': round(max_response_time, 2),
        'requests_per_second': round(requests_per_second, 2),
        'test_duration_seconds': round(test_duration, 2),
        'concurrent_users': concurrent_users,
        'endpoint_breakdown': endpoint_stats.to_dict()
    }

    return summary

def main():
    if len(sys.argv) != 2:
        print("Usage: python3 simple-analyze.py <results_directory>")
        sys.exit(1)

    results_dir = sys.argv[1]

    if not os.path.exists(results_dir):
        print(f"❌ Results directory not found: {results_dir}")
        sys.exit(1)

    # Analyze results
    summary = analyze_load_test_results(results_dir)

    if summary is None:
        sys.exit(1)

    # Save summary to JSON
    summary_file = os.path.join(results_dir, "summary.json")
    with open(summary_file, 'w') as f:
        json.dump(summary, f, indent=2, default=str)

    # Print summary to console
    print("\n📈 Load Test Summary")
    print("=" * 50)
    print(f"Total Requests: {summary['total_requests']}")
    print(f"Successful Requests: {summary['successful_requests']}")
    print(f"Failed Requests: {summary['failed_requests']}")
    print(f"Success Rate: {summary['success_rate']}%")
    print(f"Average Response Time: {summary['avg_response_time']}ms")
    print(f"Median Response Time: {summary['median_response_time']}ms")
    print(f"95th Percentile: {summary['p95_response_time']}ms")
    print(f"99th Percentile: {summary['p99_response_time']}ms")
    print(f"Requests/Second: {summary['requests_per_second']}")
    print(f"Test Duration: {summary['test_duration_seconds']}s")
    print(f"Concurrent Users: {summary['concurrent_users']}")
    print()
    print("Endpoint Breakdown:")
    try:
        for endpoint, stats in summary['endpoint_breakdown']['response_time']['mean'].items():
            count = summary['endpoint_breakdown']['response_time']['count'][endpoint]
            success_count = summary['endpoint_breakdown']['success']['sum'][endpoint]
            success_rate = (success_count / count) * 100 if count > 0 else 0
            print(f"  {endpoint}: {stats:.1f}ms avg, {count} requests, {success_rate:.1f}% success")
    except:
        print("  (Endpoint breakdown not available)")

    print(f"\n📄 Summary saved to: {summary_file}")

if __name__ == "__main__":
    main()
