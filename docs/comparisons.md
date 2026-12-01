# Optional Modules: Comparisons & Notes

## 1. Slurm vs. OpenPBS (R8.1)

| Concept | Slurm | OpenPBS |
| :--- | :--- | :--- |
| Submit batch job | `sbatch job.sbatch` | `qsub job.pbs` |
| Interactive job | `srun --pty bash` | `qsub -I` |
| Queue / job status | `squeue` | `qstat` |
| Cancel job | `scancel <jobid>` | `qdel <jobid>` |
| Node / partition info | `sinfo` | `pbsnodes -a` / `qstat -q` |
| Accounting history | `sacct` | `tracejob` |
| Job dependency | `#SBATCH --dependency=afterok:<id>` | `#PBS -W depend=afterok:<id>` |

**Key conceptual difference:** Slurm uses a centralized controller (`slurmctld`) with Munge authentication and `cons_tres` consumable resource tracking, whereas OpenPBS splits responsibilities across `pbs_server`, `pbs_sched`, `pbs_comm`, and `pbs_mom` daemons.

---

## 2. Ansible vs. SaltStack (R8.2)

`salt/base.sls` mirrors `ansible/roles/base/tasks/main.yml` in masterless mode (`salt-call --local state.apply base`).

| Aspect | Ansible | SaltStack (Masterless) |
| :--- | :--- | :--- |
| Transport | Agentless (SSH or `local`) | Agent (`salt-minion`) or masterless `salt-call` |
| Language | YAML playbooks + Jinja2 | YAML SLS + Jinja2 (state compiler) |
| Ordering | Top-to-bottom task order | Dependency graph (`require:` / `watch:`) |
| Idempotency | Built into modules | Built into state modules (`pkg.installed`, `file.directory`) |

---

## 3. AMD/ROCm GPU Notes (R7.3)

AMD/ROCm is **not implemented** in this repository because WSL2 GPU passthrough for consumer workloads primarily targets NVIDIA CUDA (`/usr/lib/wsl/lib` + `/dev/dxg`). On bare-metal Linux with AMD Instinct/Radeon GPUs:
- Install `rocm-smi` and `hip` runtime packages.
- Configure `GresTypes=gpu` in `slurm.conf` and `AutoDetect=rsmi` (or `File=/dev/dri/renderD128`) in `gres.conf`.
- Export `ROCR_VISIBLE_DEVICES` instead of `CUDA_VISIBLE_DEVICES` in job scripts.
