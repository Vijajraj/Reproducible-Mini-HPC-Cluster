#!/usr/bin/env bash
#SBATCH --job-name=hello-hpc
#SBATCH --partition=debug
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --time=00:02:00
#SBATCH --output=/shared/logs/hello-%j.out

set -euo pipefail

echo "Hello from Mini HPC Cluster"
echo "Job ID: ${SLURM_JOB_ID:-unknown}"
echo "Node: $(hostname) (Slurm nodelist: ${SLURM_JOB_NODELIST:-unknown})"
echo "Date: $(date -Is)"
