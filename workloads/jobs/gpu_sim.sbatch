#!/usr/bin/env bash
#SBATCH --job-name=gpu-sim-test
#SBATCH --partition=debug
#SBATCH --gres=gpu:1
#SBATCH --ntasks=1
#SBATCH --time=00:02:00
#SBATCH --output=/shared/logs/gpu_sim-%j.out

set -euo pipefail

echo "Job ${SLURM_JOB_ID:-unknown} running on nodelist: ${SLURM_JOB_NODELIST:-unknown}"
echo "Allocated GPUs (SLURM_JOB_GPUS): ${SLURM_JOB_GPUS:-none}"
echo "CUDA_VISIBLE_DEVICES: ${CUDA_VISIBLE_DEVICES:-unset}"
sleep 5
echo "Simulated GPU GRES test complete."
