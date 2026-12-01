#!/usr/bin/env bash
#SBATCH --job-name=mpi-pi
#SBATCH --partition=debug
#SBATCH --ntasks=4
#SBATCH --time=00:05:00
#SBATCH --output=/shared/logs/pi-%j.out

set -euo pipefail

export PATH="/usr/lib64/openmpi/bin:${PATH}"
STEPS="${1:-100000000}"

echo "Running MPI pi estimation with ${SLURM_NTASKS:-1} tasks (steps=${STEPS})"
env -u SLURM_JOB_ID -u SLURM_JOBID -u SLURM_NODELIST \
    mpirun --oversubscribe -np "${SLURM_NTASKS:-1}" /shared/bin/pi "${STEPS}"
