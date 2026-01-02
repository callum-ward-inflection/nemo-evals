#!/bin/bash
#SBATCH --job-name=vllm-gpt-oss-20b
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=1
#SBATCH --gres=gpu:4                  # 4 GPUs for 20B model (adjust if needed)
#SBATCH --time=04:00:00               # 4 hours
#SBATCH --output=/mnt/data/evals/logs/vllm-%j.out
#SBATCH --error=/mnt/data/evals/logs/vllm-%j.err
# Add your account/partition as needed:
# #SBATCH --account=your-account
# #SBATCH --partition=gpu

# ============================================
# vLLM Server for GPT-OSS-20B Evaluation
# ============================================
#
# Option 1: Submit as Slurm job
#   sbatch scripts/start_vllm_gpt_oss_20b.sh
#
# Option 2: Run interactively (get allocation first)
#   salloc --gres=gpu:4 --time=04:00:00
#   bash scripts/start_vllm_gpt_oss_20b.sh
#
# After server starts, run evaluations from login node:
#   nemo-evaluator-launcher run --config configs/gpt_oss_20b_quick.yaml \
#       -o target.api_endpoint.url=http://<compute-node>:8000/v1/chat/completions

set -e

# Create log directory
mkdir -p /mnt/data/evals/logs

# Set HuggingFace cache to use your pre-downloaded models
export HF_HOME=/mnt/data/models/hf_model_dir
export TRANSFORMERS_CACHE=/mnt/data/models/hf_model_dir
export HF_DATASETS_CACHE=/mnt/data/models/hf_model_dir/datasets

# Model config
MODEL_ID="openai/gpt-oss-20b"
PORT=8000
TP_SIZE=4   # Tensor parallelism - adjust based on GPU count

echo "============================================"
echo "Starting vLLM server"
echo "Model: $MODEL_ID"
echo "Port: $PORT"
echo "Tensor Parallel: $TP_SIZE GPUs"
echo "Node: $(hostname)"
echo "============================================"

# Check if vllm is available
if ! command -v vllm &> /dev/null; then
    echo "vLLM not found. Installing..."
    if command -v uv &> /dev/null; then
        uv pip install vllm
    else
        pip install vllm --quiet
    fi
fi

# Start vLLM server
vllm serve "$MODEL_ID" \
    --port $PORT \
    --tensor-parallel-size $TP_SIZE \
    --served-model-name "$MODEL_ID" \
    --trust-remote-code \
    --gpu-memory-utilization 0.90 \
    --max-model-len 4096

# Note: The server runs in foreground. 
# Use Ctrl+C or scancel to stop.

