#!/usr/bin/env python3

import csv
import json
import os
import sys
import glob
from collections import defaultdict
import statistics

def analyze_load_test_results(results_dir):
    """Analyze load test results using only built-in Python."""

    print(f"📊 Analyzing results from: {results_dir}")

    # Find all user CSV files
    user_files = glob.glob(os.path.join(results_dir, "user_*.csv"))

    if not user_files:
        print("❌ No user result files found")
        return None

    # Combine all results
    all_data = []
    for file in user_files:
        with open(file, 'r') as f:
            reader = csv.DictReader(f)
            for row in reader:
                # Convert types
                row['response_time'] = float(row['response_time'])
                row['status_code'] = int(row['status_code'])
                row['success'] = row['success'].lower() == 'true'
                row['timestamp'] = int(row['timestamp'])
                all_data.append(row)

    if not all_data:
        print("❌ No data found in result files")
        return None

    # Basic statistics
    total_requests = len(all_data)
    successful_requests = sum(1 for r in all_data if r['success'])
    failed_requests = total_requests - successful_requests
    success_rate = (successful_requests / total_requests) * 100 if total_requests > 0 else 0

    # Response time statistics
    response_times = [r['response_time'] for r in all_data]
    avg_response_time = statistics.mean(response_times)
    median_response_time = statistics.median(response_times)
    response_times_sorted = sorted(response_times)
    p95_index = int(len(response_times_sorted) * 0.95)
    p99_index = int(len(response_times_sorted) * 0.99)
    p95_response_time = response_times_sorted[min(p95_index, len(response_times_sorted)-1)]
    p99_response_time = response_times_sorted[min(p99_index, len(response_times_sorted)-1)]
    min_response_time = min(response_times)
    max_response_time = max(response_times)

    # Calculate test duration and requests per second
    timestamps = [r['timestamp'] for r in all_data]
    test_duration = max(timestamps) - min(timestamps) if timestamps else 0
    concurrent_users = len(user_files)
    requests_per_second = total_requests / test_duration if test_duration > 0 else 0

    # Endpoint breakdown
    endpoint_data = defaultdict(lambda: {'times': [], 'successes': 0, 'total': 0})

    for row in all_data:
        endpoint = row['endpoint']
        endpoint_data[endpoint]['times'].append(row['response_time'])
        endpoint_data[endpoint]['total'] += 1
        if row['success']:
            endpoint_data[endpoint]['successes'] += 1

    endpoint_breakdown = {}
    for endpoint, data in endpoint_data.items():
        times = data['times']
        endpoint_breakdown[endpoint] = {
            'count': data['total'],
            'success_count': data['successes'],
            'success_rate': (data['successes'] / data['total']) * 100 if data['total'] > 0 else 0,
            'avg_response_time': statistics.mean(times) if times else 0,
            'median_response_time': statistics.median(times) if times else 0,
            'min_response_time': min(times) if times else 0,
            'max_response_time': max(times) if times else 0
        }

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
        'test_duration_seconds': test_duration,
        'concurrent_users': concurrent_users,
        'endpoint_breakdown': endpoint_breakdown
    }

    return summary

def main():
    if len(sys.argv) != 2:
        print("Usage: python3 basic-analyze.py <results_directory>")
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
        json.dump(summary, f, indent=2)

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
    for endpoint, stats in summary['endpoint_breakdown'].items():
        print(f"  {endpoint}: {stats['avg_response_time']:.1f}ms avg, {stats['count']} requests, {stats['success_rate']:.1f}% success")

    print(f"\n📄 Summary saved to: {summary_file}")

if __name__ == "__main__":
    main()
