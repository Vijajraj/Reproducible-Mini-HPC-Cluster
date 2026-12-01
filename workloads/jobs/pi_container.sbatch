#!/usr/bin/env bash
#SBATCH --job-name=mpi-pi-container
#SBATCH --partition=debug
#SBATCH --ntasks=4
#SBATCH --time=00:05:00
#SBATCH --output=/shared/logs/pi-container-%j.out

set -euo pipefail

export PATH="/usr/lib64/openmpi/bin:${PATH}"
SIF_IMAGE="${SIF_IMAGE:-/shared/containers/workload.sif}"
STEPS="${1:-100000000}"

if [ ! -f "${SIF_IMAGE}" ]; then
    echo "Error: SIF image not found at ${SIF_IMAGE}. Build it with:" >&2
    echo "  apptainer build ${SIF_IMAGE} /shared/containers/workload.def" >&2
    exit 1
fi

echo "Running containerized MPI pi with ${SLURM_NTASKS:-1} tasks (steps=${STEPS})"
env -u SLURM_JOB_ID -u SLURM_JOBID -u SLURM_NODELIST \
    mpirun --oversubscribe -np "${SLURM_NTASKS:-1}" apptainer exec "${SIF_IMAGE}" /opt/bin/pi "${STEPS}"
