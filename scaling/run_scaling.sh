#!/usr/bin/env bash
# Collects wall-clock times for MPI workloads across 1, 2, 4, 8 tasks (3 reps each)
# via Slurm (sbatch --wait) and writes results/scaling.csv.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUT_DIR="${REPO_ROOT}/results"
OUT_CSV="${OUT_DIR}/scaling.csv"

TASK_COUNTS=(1 2 4 8)
REPS="${REPS:-3}"
WORKLOADS=("pi" "matmul")

mkdir -p "${OUT_DIR}" /shared/logs

printf "workload,tasks,rep,job_id,elapsed_sec\n" > "${OUT_CSV}"

for workload in "${WORKLOADS[@]}"; do
    sbatch_file="/shared/jobs/${workload}.sbatch"
    if [ ! -f "${sbatch_file}" ]; then
        echo "Error: missing job script ${sbatch_file}" >&2
        exit 1
    fi

    for tasks in "${TASK_COUNTS[@]}"; do
        for rep in $(seq 1 "${REPS}"); do
            log_file="/shared/logs/scaling-${workload}-t${tasks}-r${rep}.out"
            rm -f "${log_file}"

            echo "Submitting ${workload} (tasks=${tasks}, rep=${rep}/${REPS})..."
            job_id=$(sbatch --parsable --wait --ntasks="${tasks}" --output="${log_file}" "${sbatch_file}")

            elapsed=$(grep -oE 'elapsed_sec=[0-9.]+' "${log_file}" | head -n1 | cut -d= -f2 || true)
            if [ -z "${elapsed}" ]; then
                echo "Warning: could not parse elapsed_sec from ${log_file}" >&2
                elapsed="NA"
            fi

            printf "%s,%s,%s,%s,%s\n" "${workload}" "${tasks}" "${rep}" "${job_id}" "${elapsed}" >> "${OUT_CSV}"
        done
    done
done

echo "Scaling data written to ${OUT_CSV}"
