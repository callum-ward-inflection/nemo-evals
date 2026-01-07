# NeMo Evals

LLM evaluation using [NeMo Evaluator](https://github.com/NVIDIA-NeMo/Evaluator). Pre-configured YAML configs for running evaluations on our Slurm cluster.

## Quick Start

```bash
# 1. Clone with submodule
git clone --recurse-submodules <repo-url>
cd nemo-evals

# 2. Apply local patches (enables node-sharing for Slurm jobs)
cd 3rd-party/Evaluator && git apply ../../patches/slurm-node-sharing.patch && cd ../..

# 3. Install dependencies
uv sync

# 4. Set environment variables
export HF_TOKEN="hf_..."
export JUDGE_URL="http://YOUR_VLLM_IP:8000/v1"  # For judge-graded benchmarks
export COMPLETIONS_URL="http://YOUR_VLLM_IP:8000/v1/completions"  # For log-prob benchmarks

# 5. Run evaluations
uv run nemo-evaluator-launcher run \
    --config configs/eval_full_suite.yaml \
    -o target.api_endpoint.url=http://YOUR_VLLM_IP:8000/v1/chat/completions \
    -o target.api_endpoint.model_id=your-org/your-model

# 6. Check status
uv run nemo-evaluator-launcher status <invocation_id>
```

## Usage

### Direct Launcher (Recommended)

The `nemo-evaluator-launcher` is the primary interface. Use it with our pre-configured YAML files:

```bash
# List all available benchmarks
uv run nemo-evaluator-launcher ls tasks

# Run with config file and overrides
uv run nemo-evaluator-launcher run \
    --config configs/eval_full_suite.yaml \
    -o target.api_endpoint.url=http://10.0.8.178:8000/v1/chat/completions \
    -o target.api_endpoint.model_id=openai/gpt-oss-20b

# Quick test with limited samples
uv run nemo-evaluator-launcher run \
    --config configs/eval_full_suite.yaml \
    -o target.api_endpoint.url=http://10.0.8.178:8000/v1/chat/completions \
    -o target.api_endpoint.model_id=openai/gpt-oss-20b \
    -o ++evaluation.nemo_evaluator_config.config.params.limit_samples=10

# Check job status
uv run nemo-evaluator-launcher status <invocation_id>

# List recent runs
uv run nemo-evaluator-launcher ls runs --since 24h

# Kill jobs
uv run nemo-evaluator-launcher kill <invocation_id>
```

### Convenience Wrapper Script

For frequent use with a fixed vLLM server, `run_eval.sh` provides a simpler interface:

```bash
# Edit the script with your vLLM details
vim run_eval.sh
# Set: VLLM_HOST, VLLM_PORT, MODEL_ID

# Then run
./run_eval.sh                  # Run full suite
./run_eval.sh --limit 10       # Quick test
./run_eval.sh status           # Check progress
./run_eval.sh results          # View results
```

The wrapper script handles:
- Setting up environment variables (`JUDGE_URL`, `COMPLETIONS_URL`, `ADAPTER_PORT_*`)
- Checking vLLM connectivity before submitting jobs
- Providing simplified commands for common operations

## Configs

| Config | Benchmarks | Description |
|--------|------------|-------------|
| `eval_full_suite.yaml` | 20 | Comprehensive validated suite (includes log-prob benchmarks) |
| `eval_suite.yaml` | 8 | Minimal starter set (chat only) |
| `examples/` | - | Upstream reference configs |

For additional examples, see `3rd-party/Evaluator/packages/nemo-evaluator-launcher/examples/`.

## ✅ Validated Benchmarks

These 20 benchmarks have been tested and work with vLLM deployments:

| Category | Benchmarks |
|----------|------------|
| **Reasoning & Knowledge** | GPQA Diamond, BBH, MMLU-Pro, ARC Challenge (chat) |
| **Mathematics** | GSM8K, MATH-500, AIME 2024, AIME 2025, MGSM |
| **Code** | HumanEval, LiveCodeBench |
| **Instruction Following** | IFEval |
| **Safety** | BBQ (Bias Benchmark) |
| **Judge-Graded** | simple_evals.mmlu_pro, simple_evals.gpqa_diamond |
| **Classic NLP (log-prob)** | HellaSwag, WinoGrande, PIQA, ARC Challenge, TruthfulQA |

## Available Benchmarks

NeMo Evaluator supports **100+ benchmarks across 18 harnesses**:

| Container | Benchmarks |
|-----------|------------|
| **lm-evaluation-harness** | ARC, GSM8K, HumanEval, MBPP, MMLU, MMLU-Pro, GPQA, HellaSwag, IFEval, TruthfulQA, WinoGrande, BBH, AGIEval, and more |
| **simple-evals** | GPQA-D, MATH-500, AIME 24/25, HumanEval, MGSM, MMLU-Pro, HealthBench |
| **bigcode-evaluation-harness** | MBPP, MBPP+, HumanEval+, multiple languages |
| **livecodebench** | LiveCodeBench v1-v6, recent coding problems |
| **mtbench** | MT-Bench (multi-turn conversation) |
| **ifbench** | IFBench (instruction following) |
| **hle** | Humanity's Last Exam |
| **mmath** | Multilingual math (10 languages) |
| **safety-harness** | Aegis v2, WildGuard |
| **bfcl** | BFCL v2/v3 (function calling) |
| **garak** | Safety and vulnerability testing |
| **helm** | MedHelm (medical) |
| **vlmevalkit** | Vision-language benchmarks |

List all available tasks:
```bash
uv run nemo-evaluator-launcher ls tasks
```

## Config Design

### Adding Benchmarks

Add tasks to any config file:
```yaml
evaluation:
  tasks:
    - name: lm-evaluation-harness.gsm8k_cot_instruct
      env_vars:
        ADAPTER_PORT: ADAPTER_PORT_1   # Unique port per task
    
    - name: simple_evals.AIME_2025
      env_vars:
        ADAPTER_PORT: ADAPTER_PORT_2
      nemo_evaluator_config:
        config:
          params:
            extra:
              judge:                    # Judge config for graded benchmarks
                url: ${oc.env:JUDGE_URL}
                model_id: ${target.api_endpoint.model_id}
                api_key: JUDGE_API_KEY
```

### Endpoint Types

| Type | Endpoint | Benchmarks |
|------|----------|------------|
| Chat | `/v1/chat/completions` | GSM8K, HumanEval, IFEval, GPQA, most others |
| Completions | `/v1/completions` | HellaSwag, WinoGrande, TruthfulQA (log-prob) |

### Port Collisions

Each benchmark container runs an internal "adapter proxy" on a fixed port. When running multiple benchmarks concurrently on the same node, use unique `ADAPTER_PORT` env vars to avoid collisions:

```yaml
- name: benchmark_1
  env_vars:
    ADAPTER_PORT: ADAPTER_PORT_1  # References host env var

- name: benchmark_2
  env_vars:
    ADAPTER_PORT: ADAPTER_PORT_2  # Different port
```

The wrapper script exports these automatically (`ADAPTER_PORT_1=4001`, etc.).

## Resources & Scheduling

Each eval job requests: **4 CPUs, 16GB RAM, 0 GPUs**

- Jobs run on any available node
- Multiple jobs share nodes (won't block GPU users)
- `--exclusive` is disabled so Slurm packs jobs efficiently

## Prerequisites

### NGC Credentials (for container pulls)
```bash
mkdir -p ~/.config/enroot
echo "machine nvcr.io login \$oauthtoken password $NGC_API_KEY" > ~/.config/enroot/.credentials
chmod 600 ~/.config/enroot/.credentials
```

### HuggingFace Token
```bash
export HF_TOKEN="hf_..."  # Required for gated datasets like GPQA Diamond
```

### Pre-cached Resources

All resources are pre-cached in shared storage:

| Resource | Location |
|----------|----------|
| Containers (18) | `/mnt/data/images/eval-containers/` |
| HF Datasets | `/mnt/data/models/hf_model_dir/` |
| Results | `/mnt/data/evals/<model_id>/` |

To refresh containers:
```bash
sbatch scripts/pull_eval_containers.sh
```

## Project Structure

```
nemo-evals/
├── configs/
│   ├── eval_full_suite.yaml       # Full validated suite (20 benchmarks)
│   ├── eval_suite.yaml            # Minimal starter suite (8 benchmarks)
│   └── examples/                  # Upstream reference configs
├── patches/
│   └── slurm-node-sharing.patch   # Patch for Slurm node sharing
├── scripts/
│   ├── pull_eval_containers.sh
│   └── summarize_results.py
├── run_eval.sh                    # Convenience wrapper script
└── 3rd-party/Evaluator/           # NeMo Evaluator (submodule)
```

## Known Limitations

| Benchmark | Issue | Workaround |
|-----------|-------|------------|
| **MBPP+** | Requires `confirm_run_unsafe_code=True` | Add flag to config if needed |
| **MTBench** | Requires `API_KEY` env var, model-specific | Works with some models, not all |

## Local Patches

We use an **editable install** from `3rd-party/Evaluator` submodule with local patches.

### `patches/slurm-node-sharing.patch`

Enables efficient Slurm resource usage:
- **Adds `cpus_per_task` and `mem_per_cpu`** config options
- **Disables `--exclusive`** flag so eval jobs don't reserve entire GPU nodes

Apply after cloning:
```bash
cd 3rd-party/Evaluator && git apply ../../patches/slurm-node-sharing.patch
```

To check if patch is applied:
```bash
grep -q "cpus_per_task" 3rd-party/Evaluator/packages/nemo-evaluator-launcher/src/nemo_evaluator_launcher/executors/slurm/executor.py && echo "Patched" || echo "Not patched"
```

## Documentation

- [NeMo Evaluator Docs](https://docs.nvidia.com/nemo/evaluator/latest/)
- [Benchmark Catalog](https://docs.nvidia.com/nemo/evaluator/latest/evaluation/benchmarks/about.html)
- [Configuration Guide](https://docs.nvidia.com/nemo/evaluator/latest/libraries/nemo-evaluator-launcher/configuration/index.html)
