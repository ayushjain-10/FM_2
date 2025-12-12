#!/usr/bin/env python3

import pandas as pd
import glob
import json
import os
import sys
import matplotlib.pyplot as plt
import seaborn as sns
from pathlib import Path

def analyze_load_test_results(results_dir):
    """Analyze load test results and generate summary statistics and charts."""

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
        'response_time': ['mean', 'median', 'count', 'min', 'max'],
        'success': ['sum', 'count']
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

    return summary, combined_df

def generate_charts(summary, df, output_dir):
    """Generate basic charts from the analysis."""

    try:
        # Set style
        plt.style.use('default')
        sns.set_palette("husl")

        # Create charts directory
        charts_dir = os.path.join(output_dir, "charts")
        os.makedirs(charts_dir, exist_ok=True)

        # 1. Response time distribution
        plt.figure(figsize=(10, 6))
        plt.hist(df['response_time'], bins=50, alpha=0.7, edgecolor='black')
        plt.xlabel('Response Time (ms)')
        plt.ylabel('Frequency')
        plt.title('Response Time Distribution')
        plt.grid(True, alpha=0.3)
        plt.savefig(os.path.join(charts_dir, 'response_time_distribution.png'), dpi=150, bbox_inches='tight')
        plt.close()

        # 2. Response time by endpoint
        plt.figure(figsize=(12, 6))
        endpoint_means = df.groupby('endpoint')['response_time'].mean().sort_values()
        endpoint_means.plot(kind='bar', color='skyblue', edgecolor='black')
        plt.xlabel('Endpoint')
        plt.ylabel('Average Response Time (ms)')
        plt.title('Average Response Time by Endpoint')
        plt.xticks(rotation=45, ha='right')
        plt.grid(True, alpha=0.3, axis='y')
        plt.tight_layout()
        plt.savefig(os.path.join(charts_dir, 'response_time_by_endpoint.png'), dpi=150, bbox_inches='tight')
        plt.close()

        # 3. Success rate by endpoint
        plt.figure(figsize=(12, 6))
        success_rates = df.groupby('endpoint')['success'].mean() * 100
        success_rates.sort_values().plot(kind='bar', color='lightgreen', edgecolor='black')
        plt.xlabel('Endpoint')
        plt.ylabel('Success Rate (%)')
        plt.title('Success Rate by Endpoint')
        plt.xticks(rotation=45, ha='right')
        plt.ylim(0, 100)
        plt.grid(True, alpha=0.3, axis='y')
        plt.tight_layout()
        plt.savefig(os.path.join(charts_dir, 'success_rate_by_endpoint.png'), dpi=150, bbox_inches='tight')
        plt.close()

        # 4. Requests over time
        plt.figure(figsize=(14, 6))
        df.set_index('timestamp').resample('1S').size().plot(color='purple', linewidth=2)
        plt.xlabel('Time')
        plt.ylabel('Requests per Second')
        plt.title('Request Rate Over Time')
        plt.grid(True, alpha=0.3)
        plt.tight_layout()
        plt.savefig(os.path.join(charts_dir, 'requests_over_time.png'), dpi=150, bbox_inches='tight')
        plt.close()

        print(f"✅ Charts saved to: {charts_dir}")

    except ImportError as e:
        print(f"⚠️  Chart generation skipped (missing dependencies): {e}")
    except Exception as e:
        print(f"⚠️  Chart generation failed: {e}")

def main():
    if len(sys.argv) != 2:
        print("Usage: python3 analyze-results.py <results_directory>")
        sys.exit(1)

    results_dir = sys.argv[1]

    if not os.path.exists(results_dir):
        print(f"❌ Results directory not found: {results_dir}")
        sys.exit(1)

    # Analyze results
    summary, df = analyze_load_test_results(results_dir)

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
    for endpoint, stats in summary['endpoint_breakdown']['response_time']['mean'].items():
        count = summary['endpoint_breakdown']['response_time']['count'][endpoint]
        success_count = summary['endpoint_breakdown']['success']['sum'][endpoint]
        success_rate = (success_count / count) * 100 if count > 0 else 0
        print(f"  {endpoint}: {stats:.1f}ms avg, {count} requests, {success_rate:.1f}% success")

    print(f"\n📄 Summary saved to: {summary_file}")

    # Generate charts
    generate_charts(summary, df, results_dir)

if __name__ == "__main__":
    main()
