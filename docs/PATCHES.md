# Local Patches to NeMo Evaluator

This document tracks modifications made to the `3rd-party/Evaluator` submodule for our cluster environment.

## Editable Install from Submodule

We install `nemo-evaluator-launcher` and `nemo-evaluator` from the local submodule (not PyPI) to use our patches:

```toml
# pyproject.toml
[tool.uv.sources]
nemo-evaluator-launcher = { path = "3rd-party/Evaluator/packages/nemo-evaluator-launcher", editable = true }
nemo-evaluator = { path = "3rd-party/Evaluator/packages/nemo-evaluator", editable = true }
```

This means any changes to files in `3rd-party/Evaluator/packages/` are used immediately without reinstalling.

---

## Patch 1: Disable `--exclusive` Slurm Flag

**File:** `3rd-party/Evaluator/packages/nemo-evaluator-launcher/src/nemo_evaluator_launcher/executors/slurm/executor.py`

**Line:** 561

**Change:**
```python
# Before:
s += "#SBATCH --exclusive\n"

# After:
# s += "#SBATCH --exclusive\n"  # Disabled to allow GPU sharing on nodes
```

**Reason:**

The upstream code uses `--exclusive` which reserves entire nodes for each evaluation job. This is problematic because:

1. **Evaluation containers don't need GPUs** - they only make API calls to your vLLM server
2. **Each benchmark spawns a separate Slurm job** - 12 benchmarks = 12 exclusive node allocations
3. **On our cluster, nodes have 8 H100 GPUs** - reserving entire nodes for CPU-only work wastes GPU resources
4. **Blocks other users** - exclusive allocations prevent GPU sharing

**Impact:**

With this patch disabled:
- Eval jobs request only the resources they need (4 CPUs, 16GB RAM, 0 GPUs via `gres: "gpu:0"`)
- Multiple eval jobs can share a single node
- GPU resources remain available for other users
- No functional change to evaluation results

**Alternative:**

If you need to restore exclusive mode for some reason:
```bash
cd 3rd-party/Evaluator
git checkout packages/nemo-evaluator-launcher/src/nemo_evaluator_launcher/executors/slurm/executor.py
```

---

## Applying Patches After Submodule Update

If you update the Evaluator submodule, you may need to re-apply patches:

```bash
# After git submodule update
cd 3rd-party/Evaluator/packages/nemo-evaluator-launcher/src/nemo_evaluator_launcher/executors/slurm/

# Comment out the exclusive line
sed -i 's/s += "#SBATCH --exclusive\\n"/# s += "#SBATCH --exclusive\\n"  # Disabled to allow GPU sharing on nodes/' executor.py
```

Then reinstall the packages:

```bash
uv sync --reinstall-package nemo-evaluator-launcher --reinstall-package nemo-evaluator
```

