#!/usr/bin/env bash
# Exports Slurm queue and node metrics in Prometheus textfile format.
set -euo pipefail

OUT_DIR="/var/lib/node_exporter/textfile_collector"
OUT_FILE="${OUT_DIR}/slurm.prom"
TMP_FILE="${OUT_FILE}.tmp"

mkdir -p "${OUT_DIR}"

running_jobs=$(squeue -h -t RUNNING | wc -l || echo 0)
pending_jobs=$(squeue -h -t PENDING | wc -l || echo 0)
idle_nodes=$(sinfo -h -t idle -o "%D" | awk '{s+=$1} END {print s+0}' || echo 0)

cat > "${TMP_FILE}" <<EOF
# HELP slurm_jobs_running Number of currently running Slurm jobs
# TYPE slurm_jobs_running gauge
slurm_jobs_running ${running_jobs}
# HELP slurm_jobs_pending Number of currently pending Slurm jobs
# TYPE slurm_jobs_pending gauge
slurm_jobs_pending ${pending_jobs}
# HELP slurm_nodes_idle Number of idle Slurm nodes
# TYPE slurm_nodes_idle gauge
slurm_nodes_idle ${idle_nodes}
EOF

mv "${TMP_FILE}" "${OUT_FILE}"
