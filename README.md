# NeMo Evals

LLM evaluation workspace using [NeMo Evaluator](https://github.com/NVIDIA-NeMo/Evaluator).

## Setup

```bash
# Clone with submodules
git clone --recurse-submodules <repo-url>

# Or if already cloned:
git submodule update --init --recursive

# Install dependencies
uv sync
```

## Quick Start

### 1. Start vLLM server

```bash
# Interactive
salloc --gres=gpu:4 --time=04:00:00
bash scripts/start_vllm_gpt_oss_20b.sh

# Or batch
sbatch scripts/start_vllm_gpt_oss_20b.sh
```

### 2. Run evaluations

```bash
# Quick sanity check (~15-30 min)
nemo-evaluator-launcher run --config configs/gpt_oss_20b_quick.yaml \
    -o target.api_endpoint.url=http://<compute-node>:8000/v1/chat/completions

# Full academic suite (~2-4 hours)
nemo-evaluator-launcher run --config configs/gpt_oss_20b_eval.yaml \
    -o target.api_endpoint.url=http://<compute-node>:8000/v1/chat/completions
```

### 3. Check results

```bash
nemo-evaluator-launcher ls runs --since 4h
nemo-evaluator-launcher status <job_id>
```

## Project Structure

```
nemo-evals/
├── configs/              # Evaluation configs
├── scripts/              # vLLM launch scripts
├── 3rd-party/
│   └── Evaluator/        # NeMo Evaluator (submodule) - for reference/docs
├── pyproject.toml        # Dependencies
└── README.md
```

## Reference

- [NeMo Evaluator Docs](https://docs.nvidia.com/nemo/evaluator/latest/)
- [Available Benchmarks](./3rd-party/Evaluator/README.md)

