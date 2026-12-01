#!/usr/bin/env bash
#SBATCH --job-name=cuda-test
#SBATCH --partition=debug
#SBATCH --gres=gpu:1
#SBATCH --ntasks=1
#SBATCH --time=00:05:00
#SBATCH --output=/shared/logs/cuda-%j.out

set -euo pipefail

echo "Node: $(hostname) (Slurm nodelist: ${SLURM_JOB_NODELIST:-unknown})"
echo "CUDA_VISIBLE_DEVICES: ${CUDA_VISIBLE_DEVICES:-unset}"

if command -v nvidia-smi >/dev/null 2>&1; then
    nvidia-smi
else
    echo "nvidia-smi not found; running on simulated GPU GRES (${SLURM_JOB_GPUS:-none})."
fi
