# NeMo Evals

LLM evaluation using [NeMo Evaluator](https://github.com/NVIDIA-NeMo/Evaluator). Wrapper for running evaluations on our Slurm cluster.

## Quick Start

```bash
# 1. Setup
git clone --recurse-submodules <repo-url>
cd nemo-evals
uv sync

# 2. Configure run_eval.sh with your vLLM server details
vim run_eval.sh

# 3. Run
export HF_TOKEN="hf_..."
./run_eval.sh                     # Run full suite
./run_eval.sh --limit 10          # Quick test
./run_eval.sh status              # Check progress
./run_eval.sh results             # View results
```

## Configuration

Edit `run_eval.sh`:
```bash
VLLM_HOST="10.0.8.178"            # Your vLLM server IP
VLLM_PORT="8000"
MODEL_ID="your-org/your-model"
```

## Supported Benchmarks

NeMo Evaluator supports **100+ benchmarks across 18 harnesses**. Our `configs/eval_suite.yaml` includes a starter set - add more as needed.

| Container | Benchmarks |
|-----------|------------|
| **lm-evaluation-harness** | ARC Challenge, GSM8K, HumanEval, MBPP, MMLU, MMLU-Pro, GPQA-D, HellaSwag, IFEval, TruthfulQA, WinoGrande, BBH, AGIEval, Frames, MUSR, and many more |
| **simple-evals** | GPQA-D, MATH-500, AIME 24/25, HumanEval, MGSM, MMLU-Pro, SimpleQA, HealthBench, BrowseComp |
| **bigcode-evaluation-harness** | MBPP, MBPP+, HumanEval, HumanEval+, Multiple languages (cpp, go, java, js, py, rs, etc.) |
| **livecodebench** | LiveCodeBench v1-v6, 0724_0125, 0824_0225 |
| **nemo-skills** | AIME 24/25, BFCL_v3, GPQA, HLE, LiveCodeBench, MMLU, MMLU-Pro |
| **mtbench** | MT-Bench (multi-turn conversation) |
| **ifbench** | IFBench (instruction following) |
| **hle** | Humanity's Last Exam |
| **mmath** | Multilingual math (EN, ZH, AR, ES, FR, JA, KO, PT, TH, VI) |
| **safety-harness** | Aegis v2, WildGuard |
| **bfcl** | BFCL v2/v3 (function calling) |
| **garak** | Safety and vulnerability testing |
| **helm** | MedHelm (medical) |
| **profbench** | Professional domains (PhD Physics/Chemistry, MBA Finance/Consulting) |
| **scicode** | Scientific research coding |
| **tooltalk** | Tool usage evaluation |
| **vlmevalkit** | Vision-language: AI2D, ChartQA, MMMU, MathVista, OCRBench, SlideVQA |
| **genai-perf** | Performance benchmarking |

List all available tasks:
```bash
uv run nemo-evaluator-launcher ls tasks
```

Add benchmarks to `configs/eval_suite.yaml`:
```yaml
tasks:
  - name: simple_evals.AIME_2025
  - name: livecodebench.livecodebench_0824_0225
  - name: mtbench.mtbench
  # ... add as many as needed
```

## Endpoint Types

Benchmarks use either **chat** or **completions** endpoints:

| Type | Endpoint | Use Case |
|------|----------|----------|
| Chat | `/v1/chat/completions` | Instruction-following, reasoning, generation |
| Completions | `/v1/completions` | Log-probability scoring (HellaSwag, WinoGrande, etc.) |

The config `configs/eval_suite.yaml` handles this automatically with per-task URL overrides.

## Resources & Scheduling

Each eval job requests: **4 CPUs, 16GB RAM, 0 GPUs**

- Jobs can run on **any available node** (overflow across nodes automatically)
- Multiple jobs **share nodes** - won't block GPU users
- With `--exclusive` disabled, Slurm packs jobs efficiently
- 20 benchmarks = 20 small jobs, distributed across available resources

## Project Structure

```
nemo-evals/
├── run_eval.sh                 # Main script - configure and run
├── configs/
│   ├── eval_suite.yaml         # Our evaluation suite config
│   └── examples/               # Upstream example configs
│       ├── local_basic.yaml
│       ├── local_vllm_logprobs.yaml
│       ├── slurm_vllm_basic.yaml
│       ├── slurm_nemotron_benchmarks.yaml
│       └── slurm_vllm_advanced_hf_caching.yaml
├── scripts/
│   ├── pull_eval_containers.sh
│   └── summarize_results.py
└── 3rd-party/Evaluator/        # NeMo Evaluator (submodule)
```

## Direct Usage

Skip the wrapper and use the launcher directly:

```bash
# List tasks
uv run nemo-evaluator-launcher ls tasks

# Run with config
uv run nemo-evaluator-launcher run --config configs/eval_suite.yaml \
    -o target.api_endpoint.url=http://10.0.8.178:8000/v1/chat/completions \
    -o target.api_endpoint.model_id=your-model

# Check status
uv run nemo-evaluator-launcher status <invocation_id>
```

## Prerequisites

- **NGC credentials** for container pulls
- **HuggingFace token** for gated datasets (GPQA Diamond)

```bash
# NGC setup (required for pulling containers)
mkdir -p ~/.config/enroot
echo "machine nvcr.io login \$oauthtoken password $NGC_API_KEY" > ~/.config/enroot/.credentials
chmod 600 ~/.config/enroot/.credentials
```

### Pre-cached Containers

All 18 harness containers are pre-cached in shared storage:

```
/mnt/data/images/eval-containers/
├── bfcl-25.11.sqsh
├── bigcode-evaluation-harness-25.11.sqsh
├── garak-25.11.sqsh
├── ... (18 containers, ~67GB total)
└── vlmevalkit-25.11.sqsh
```

To refresh or re-pull containers:
```bash
sbatch scripts/pull_eval_containers.sh
```

## Local Patches

We use an **editable install** from the `3rd-party/Evaluator` submodule (not PyPI) to apply local patches. See [docs/PATCHES.md](docs/PATCHES.md) for details.

**Summary:** Disabled `--exclusive` Slurm flag so eval jobs don't reserve entire GPU nodes for CPU-only work.

## Documentation

- [NeMo Evaluator Docs](https://docs.nvidia.com/nemo/evaluator/latest/)
- [Benchmark Catalog](https://docs.nvidia.com/nemo/evaluator/latest/evaluation/benchmarks/about.html)
- [Configuration Guide](https://docs.nvidia.com/nemo/evaluator/latest/libraries/nemo-evaluator-launcher/configuration/index.html)
- [docs/PATCHES.md](docs/PATCHES.md) - Local modifications to Evaluator
