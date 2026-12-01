#!/usr/bin/env bash
# Demonstrates Slurm job dependency (--dependency=afterok:<jobid>).
set -euo pipefail

mkdir -p /shared/logs

parent_id=$(sbatch --parsable /shared/jobs/hello.sbatch)
echo "Submitted parent job: ${parent_id}"

child_id=$(sbatch --parsable --dependency="afterok:${parent_id}" /shared/jobs/pi.sbatch)
echo "Submitted dependent job: ${child_id} (waiting for afterok:${parent_id})"

squeue -j "${parent_id},${child_id}" || true
