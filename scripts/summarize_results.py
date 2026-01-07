#!/usr/bin/env python3
"""
Summarize NeMo Evaluator results into a readable table.

Usage:
    python scripts/summarize_results.py <invocation_dir>
    
Example:
    python scripts/summarize_results.py /mnt/data/evals/gpt-oss-20b/20260103_174740-5e1f51127175750c
"""

import sys
import yaml
from pathlib import Path

def extract_score(results: dict) -> tuple[str, float]:
    """Extract the main score from results."""
    if 'results' not in results:
        return "N/A", 0.0
    
    res = results['results']
    
    # Try different result structures
    if 'groups' in res:
        for group_name, group_data in res['groups'].items():
            if 'metrics' in group_data and 'score' in group_data['metrics']:
                score = group_data['metrics']['score']['scores']['micro']['value']
                return f"{score*100:.1f}%", score
    
    if 'tasks' in res:
        for task_name, task_data in res['tasks'].items():
            if 'metrics' in task_data and 'score' in task_data['metrics']:
                score = task_data['metrics']['score']['scores']['micro']['value']
                return f"{score*100:.1f}%", score
    
    # lm-evaluation-harness format
    if 'results' in res:
        for task_name, task_data in res['results'].items():
            for metric, value in task_data.items():
                if 'acc' in metric.lower() or 'score' in metric.lower():
                    if isinstance(value, (int, float)):
                        return f"{value*100:.1f}%", value
    
    return "See details", 0.0

def main():
    if len(sys.argv) < 2:
        print("Usage: python summarize_results.py <invocation_dir>")
        sys.exit(1)
    
    invocation_dir = Path(sys.argv[1])
    
    if not invocation_dir.exists():
        print(f"Directory not found: {invocation_dir}")
        sys.exit(1)
    
    print(f"\n{'='*60}")
    print(f"GPT-OSS-20B Evaluation Results")
    print(f"{'='*60}")
    print(f"Invocation: {invocation_dir.name}")
    print(f"{'='*60}\n")
    
    results = []
    
    for task_dir in sorted(invocation_dir.iterdir()):
        if not task_dir.is_dir():
            continue
        
        results_file = task_dir / "artifacts" / "results.yml"
        if not results_file.exists():
            results.append((task_dir.name, "PENDING", 0.0))
            continue
        
        try:
            with open(results_file) as f:
                data = yaml.safe_load(f)
            score_str, score_val = extract_score(data)
            results.append((task_dir.name, score_str, score_val))
        except Exception as e:
            results.append((task_dir.name, f"ERROR: {e}", 0.0))
    
    # Print table
    print(f"{'Benchmark':<50} {'Score':>10}")
    print(f"{'-'*50} {'-'*10}")
    
    for name, score, _ in sorted(results, key=lambda x: -x[2]):
        print(f"{name:<50} {score:>10}")
    
    print(f"\n{'='*60}")
    
    # Summary stats
    completed = [r for r in results if r[1] not in ["PENDING", "N/A"] and not r[1].startswith("ERROR")]
    if completed:
        avg_score = sum(r[2] for r in completed) / len(completed)
        print(f"Completed: {len(completed)}/{len(results)} benchmarks")
        print(f"Average Score: {avg_score*100:.1f}%")
    print(f"{'='*60}\n")

if __name__ == "__main__":
    main()








