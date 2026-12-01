#!/usr/bin/env bash
#SBATCH --job-name=pi-array
#SBATCH --partition=debug
#SBATCH --array=1-4
#SBATCH --ntasks=2
#SBATCH --time=00:05:00
#SBATCH --output=/shared/logs/array-%A_%a.out

set -euo pipefail

export PATH="/usr/lib64/openmpi/bin:${PATH}"
STEPS=$((SLURM_ARRAY_TASK_ID * 25000000))

echo "Array task ${SLURM_ARRAY_TASK_ID} running pi with ${STEPS} steps"
env -u SLURM_JOB_ID -u SLURM_JOBID -u SLURM_NODELIST \
    mpirun --oversubscribe -np "${SLURM_NTASKS:-2}" /shared/bin/pi "${STEPS}"
