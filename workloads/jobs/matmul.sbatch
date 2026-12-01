#!/usr/bin/env bash
#SBATCH --job-name=mpi-matmul
#SBATCH --partition=batch
#SBATCH --ntasks=4
#SBATCH --time=00:10:00
#SBATCH --output=/shared/logs/matmul-%j.out

set -euo pipefail

export PATH="/usr/lib64/openmpi/bin:${PATH}"
MATRIX_SIZE="${1:-512}"

echo "Running MPI matmul with ${SLURM_NTASKS:-1} tasks (N=${MATRIX_SIZE})"
env -u SLURM_JOB_ID -u SLURM_JOBID -u SLURM_NODELIST \
    mpirun --oversubscribe -np "${SLURM_NTASKS:-1}" /shared/bin/matmul "${MATRIX_SIZE}"
