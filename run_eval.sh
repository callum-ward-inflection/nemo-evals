#!/bin/bash
# ═══════════════════════════════════════════════════════════════════
#                    LLM Evaluation Runner
# ═══════════════════════════════════════════════════════════════════
#
# Runs comprehensive benchmark suite via Slurm. Each benchmark = 1 job:
#   - 4 CPUs, 16GB RAM, NO GPUs
#   - Multiple jobs share nodes (--exclusive is disabled)
#
# Usage:
#   ./run_eval.sh                     # Run all benchmarks
#   ./run_eval.sh --limit 10          # Quick test (10 samples each)
#   ./run_eval.sh status              # Check progress
#   ./run_eval.sh results             # View latest results
#
# ═══════════════════════════════════════════════════════════════════

# ═══════════════════════════════════════════════════════════════════
# CONFIGURATION - Update for your model
# ═══════════════════════════════════════════════════════════════════

VLLM_HOST="10.0.8.178"
VLLM_PORT="8000"
MODEL_ID="openai/gpt-oss-20b"

# Config file (eval_full_suite.yaml = 18 benchmarks, eval_suite.yaml = 8 benchmarks)
CONFIG_FILE="configs/eval_full_suite.yaml"

# ═══════════════════════════════════════════════════════════════════

set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

CHAT_URL="http://${VLLM_HOST}:${VLLM_PORT}/v1/chat/completions"
COMPLETIONS_URL="http://${VLLM_HOST}:${VLLM_PORT}/v1/completions"
JUDGE_URL="http://${VLLM_HOST}:${VLLM_PORT}/v1"
export COMPLETIONS_URL JUDGE_URL

# API keys (vLLM doesn't require auth, so we use dummy values)
export API_KEY=dummy
export JUDGE_API_KEY=dummy

# Unique adapter ports per benchmark to avoid port collisions on shared nodes
# Each benchmark container uses its own port for the internal adapter proxy
for i in {1..30}; do
    export "ADAPTER_PORT_$i=$((4000 + i))"
done

show_help() {
    cat << EOF
Usage: $0 [command] [options]

Commands:
  (none)        Run full benchmark suite
  status        Check job status
  results       View latest results
  kill          Cancel all jobs
  list          List recent runs

Options:
  --limit N     Limit each benchmark to N samples (for quick validation)

Config:
  vLLM:   $VLLM_HOST:$VLLM_PORT
  Model:  $MODEL_ID
  Config: $CONFIG_FILE

Each job requests: 4 CPUs, 16GB RAM, 0 GPUs
Jobs share nodes - won't block other users.
EOF
}

run_eval() {
    local LIMIT=""
    while [[ $# -gt 0 ]]; do
        case $1 in
            --limit) LIMIT="$2"; shift 2 ;;
            *) echo "Unknown: $1"; exit 1 ;;
        esac
    done
    
    # Count benchmarks in config
    NUM_BENCHMARKS=$(grep -c "^\s*- name:" "$CONFIG_FILE" 2>/dev/null || echo "?")
    
    echo "═══════════════════════════════════════════════════════════════"
    echo "Running LLM Evaluation"
    echo "═══════════════════════════════════════════════════════════════"
    echo "vLLM:   ${VLLM_HOST}:${VLLM_PORT}"
    echo "Model:  ${MODEL_ID}"
    echo "Config: ${CONFIG_FILE}"
    echo "Jobs:   ${NUM_BENCHMARKS} benchmarks (4 CPUs, 16GB each, no GPUs)"
    [[ -n "$LIMIT" ]] && echo "Limit:  $LIMIT samples/benchmark"
    echo "═══════════════════════════════════════════════════════════════"
    echo ""
    
    # Check vLLM
    if curl -s --connect-timeout 5 "http://${VLLM_HOST}:${VLLM_PORT}/v1/models" > /dev/null 2>&1; then
        echo "✓ vLLM reachable"
    else
        echo "⚠ vLLM not reachable - jobs will fail if server isn't running"
    fi
    echo ""
    
    CMD=(
        uv run nemo-evaluator-launcher run
        --config "$CONFIG_FILE"
        -o "target.api_endpoint.url=${CHAT_URL}"
        -o "target.api_endpoint.model_id=${MODEL_ID}"
    )
    [[ -n "$LIMIT" ]] && CMD+=(-o "++evaluation.nemo_evaluator_config.config.params.limit_samples=${LIMIT}")
    
    "${CMD[@]}"
}

check_status() {
    echo "=== Recent Runs ==="
    uv run nemo-evaluator-launcher ls runs --since 24h 2>/dev/null || echo "No runs"
    echo ""
    echo "=== Latest Status ==="
    LATEST=$(uv run nemo-evaluator-launcher ls runs --since 24h 2>/dev/null | tail -n +2 | head -1 | awk '{print $1}')
    [[ -n "$LATEST" ]] && uv run nemo-evaluator-launcher status "$LATEST" 2>/dev/null | tail -20 || echo "No active runs"
}

show_results() {
    RESULTS_DIR="/mnt/data/evals/${MODEL_ID}"
    [[ ! -d "$RESULTS_DIR" ]] && { echo "No results for ${MODEL_ID}"; exit 1; }
    
    LATEST=$(ls -t "$RESULTS_DIR" 2>/dev/null | head -1)
    echo "Latest: ${RESULTS_DIR}/${LATEST}"
    echo ""
    
    for yml in "${RESULTS_DIR}/${LATEST}"/*/artifacts/results.yml; do
        [[ -f "$yml" ]] || continue
        TASK=$(basename "$(dirname "$(dirname "$yml")")")
        SCORE=$(python3 -c "
import yaml
with open('$yml') as f:
    d = yaml.safe_load(f)
    try:
        for v in d.get('results',{}).get('groups',{}).values():
            s = v.get('metrics',{}).get('score',{}).get('scores',{}).get('micro',{}).get('value')
            if s: print(f'{s:.4f}'); break
    except: pass
" 2>/dev/null || echo "N/A")
        printf "%-45s %s\n" "$TASK" "$SCORE"
    done
}

kill_jobs() {
    echo "Killing recent runs..."
    uv run nemo-evaluator-launcher ls runs --since 24h 2>/dev/null | tail -n +2 | while read -r line; do
        ID=$(echo "$line" | awk '{print $1}')
        [[ -n "$ID" ]] && uv run nemo-evaluator-launcher kill "$ID" 2>/dev/null || true
    done
    echo "Done"
}

case "${1:-}" in
    ""|--limit) run_eval "$@" ;;
    status) check_status ;;
    results) show_results ;;
    kill) kill_jobs ;;
    list) uv run nemo-evaluator-launcher ls runs --since 7d ;;
    help|--help|-h) show_help ;;
    *) echo "Unknown: $1"; show_help; exit 1 ;;
esac
