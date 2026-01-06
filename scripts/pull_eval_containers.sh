#!/bin/bash
#SBATCH --job-name=pull-containers
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --time=01:00:00
#SBATCH --partition=hpc-low
#SBATCH --output=/mnt/data/evals/logs/pull-containers-%j.out
#SBATCH --error=/mnt/data/evals/logs/pull-containers-%j.err

# ============================================
# Pull NeMo Evaluator containers to shared storage
# ============================================
#
# Usage:
#   sbatch scripts/pull_eval_containers.sh
#
# This pulls containers as .sqsh files to /mnt/data/images/eval-containers/
# so all users can use them without re-pulling.

set -e

IMAGES_DIR="/mnt/data/images/eval-containers"
mkdir -p "$IMAGES_DIR"
chmod 755 "$IMAGES_DIR"
mkdir -p /mnt/data/evals/logs

echo "============================================"
echo "Pulling NeMo Evaluator containers"
echo "Destination: $IMAGES_DIR"
echo "============================================"

# All 18 NeMo Evaluator harness containers
CONTAINERS=(
    "nvcr.io/nvidia/eval-factory/bfcl:25.11"
    "nvcr.io/nvidia/eval-factory/bigcode-evaluation-harness:25.11"
    "nvcr.io/nvidia/eval-factory/garak:25.11"
    "nvcr.io/nvidia/eval-factory/genai-perf:25.11"
    "nvcr.io/nvidia/eval-factory/helm:25.11"
    "nvcr.io/nvidia/eval-factory/hle:25.11"
    "nvcr.io/nvidia/eval-factory/ifbench:25.11"
    "nvcr.io/nvidia/eval-factory/livecodebench:25.11"
    "nvcr.io/nvidia/eval-factory/lm-evaluation-harness:25.11"
    "nvcr.io/nvidia/eval-factory/mmath:25.11"
    "nvcr.io/nvidia/eval-factory/mtbench:25.11"
    "nvcr.io/nvidia/eval-factory/nemo_skills:25.11"
    "nvcr.io/nvidia/eval-factory/profbench:25.11"
    "nvcr.io/nvidia/eval-factory/safety-harness:25.11"
    "nvcr.io/nvidia/eval-factory/scicode:25.11"
    "nvcr.io/nvidia/eval-factory/simple-evals:25.11"
    "nvcr.io/nvidia/eval-factory/tooltalk:25.11"
    "nvcr.io/nvidia/eval-factory/vlmevalkit:25.11"
)

for IMAGE in "${CONTAINERS[@]}"; do
    # Convert image name to filename
    # nvcr.io/nvidia/eval-factory/lm-evaluation-harness:25.11 -> lm-evaluation-harness-25.11.sqsh
    BASENAME=$(echo "$IMAGE" | sed 's|.*/||' | tr ':' '-')
    OUTPUT="$IMAGES_DIR/${BASENAME}.sqsh"
    
    if [ -f "$OUTPUT" ]; then
        echo "✓ Already exists: $OUTPUT"
    else
        echo "Pulling: $IMAGE -> $OUTPUT"
        enroot import --output "$OUTPUT" "docker://$IMAGE"
        chmod 644 "$OUTPUT"
        echo "✓ Pulled: $OUTPUT"
    fi
done

echo ""
echo "============================================"
echo "Container pull complete!"
echo "============================================"
ls -lh "$IMAGES_DIR"/*.sqsh 2>/dev/null || echo "No sqsh files found"

echo ""
echo "Total size: $(du -sh "$IMAGES_DIR" | cut -f1)"
echo ""
echo "These containers are pre-cached for Pyxis/Enroot."
echo "NeMo Evaluator will use them via NGC references."

