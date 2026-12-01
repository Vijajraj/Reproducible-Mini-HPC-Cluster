# Reproducible Mini HPC Cluster (Windows + WSL2)

A small, automated, reproducible HPC environment that runs on a Windows 10/11 laptop **without Docker or a heavy hypervisor stack**. It provisions an AlmaLinux 9 WSL2 instance with systemd, configures a multi-node Slurm cluster with accounting, compiles and schedules OpenMPI workloads, runs rootless Apptainer containers, and validates everything in GitHub Actions CI.

> **Note:** This is a learning and portfolio project. All logical compute nodes run on a single host, so it is not a performance-benchmarking platform for real clusters.

---

## Architecture

```text
Windows 10/11 Host
 └─ PowerShell Bootstrap (bootstrap/Install-HpcCluster.ps1)
     └─ WSL2: AlmaLinux 9 (systemd enabled via /etc/wsl.conf)
         ├─ Ansible (runs locally via ansible/site.yml)
         ├─ Munge (auth/munge)
         ├─ Slurm Controller: slurmctld + slurmdbd + MariaDB
         ├─ 3 Logical Compute Nodes: slurmd@node01 (4 CPUs, gpu:1), node02 (4 CPUs), node03 (4 CPUs)
         ├─ OpenMPI + C workloads (/shared/bin/{pi,matmul})
         ├─ Apptainer (rootless .sif containers)
         └─ /shared (mode 2775 setgid: jobs, logs, binaries, containers)
```

### Multiple-`slurmd` Design Note

WSL2 distributions share a single Linux kernel and network namespace, so separate WSL2 distros cannot act as independent network nodes. Instead, this project simulates **3 logical compute nodes** (`node01`, `node02`, `node03`) on one AlmaLinux 9 distro using Slurm's `--enable-multiple-slurmd` support (enabled in EPEL 9 and Ubuntu Slurm packages):

- Each daemon runs via a parameterized systemd unit (`slurmd@.service`) with `ExecStart=/usr/sbin/slurmd -D -s -N %i`.
- `slurm.conf` uses `%n` substitutions (`SlurmdSpoolDir=/var/spool/slurm/d/%n`, `SlurmdPidFile=/run/slurm/slurmd-%n.pid`, `SlurmdLogFile=/var/log/slurm/slurmd-%n.log`) and distinct ports (`6818`, `6819`, `6820`).
- The Ansible roles remain host-agnostic (`hpc_controller` / `hpc_compute` groups), so the same playbook can target real multi-host inventories later.

---

## Prerequisites

- **OS:** Windows 10 (build 19041+) or Windows 11 with **WSL2** enabled (`wsl --install` and reboot if needed).
- **WSL version:** `0.67.6+` (for `systemd=true` support; update with `wsl --update`).
- **Disk space:** At least **10 GB** free on the target drive.
- **PowerShell:** PowerShell 5.1+ or PowerShell 7+.

---

## Quick Start

1. **Clone the repository** on Windows:
   ```powershell
   git clone https://github.com/Vijajraj/Reproducible-Mini-HPC-Cluster.git
   cd Reproducible-Mini-HPC-Cluster
   ```

2. **Run the bootstrap script** (idempotent — safe to re-run; pass `-Force` to recreate from scratch):
   ```powershell
   .\bootstrap\Install-HpcCluster.ps1
   ```
   This checks prerequisites, imports AlmaLinux 9 as `alma-hpc`, enables `systemd`, installs Ansible inside the distro, and runs `ansible/site.yml`.

3. **Enter the cluster and verify Slurm**:
   ```powershell
   wsl -d alma-hpc -u hpcuser
   sinfo
   ```
   Expected output shows `node01`, `node02`, and `node03` in `idle` state across `debug*` and `batch`.

4. **Verify Ansible idempotency**:
   ```bash
   cd /mnt/c/projects/Reproducible-Mini-HPC-Cluster/ansible
   sudo ansible-playbook -i inventory/hosts.yml site.yml
   ```
   The second run should report `changed=0`.

---

## Running Workloads

All job scripts and compiled binaries live under `/shared` (mode `2775`, setgid to group `hpc`).

### 1. Hello World & Accounting (`sacct`)
```bash
sbatch /shared/jobs/hello.sbatch
squeue
sacct -j <JOB_ID> --format=JobID,JobName,Partition,State,Elapsed
```

### 2. MPI Pi Estimation & Matrix Multiplication
```bash
# Pi estimation (default 4 tasks, debug partition)
sbatch /shared/jobs/pi.sbatch

# Matrix multiplication (override task count: 1, 2, 4, or 8)
sbatch --ntasks=8 /shared/jobs/matmul.sbatch
```

### 3. Job Arrays & Job Dependencies
```bash
# Job array (4 array tasks, 2 MPI ranks each)
sbatch /shared/jobs/array.sbatch

# Dependency chain (--dependency=afterok)
/shared/jobs/deps.sh
```

### 4. Simulated GPU GRES Scheduling
`node01` is configured with 1 simulated GPU (`Gres=gpu:1` in `slurm.conf` and `gres.conf`). Two jobs requesting `--gres=gpu:1` will never run concurrently:
```bash
sbatch /shared/jobs/gpu_sim.sbatch
sbatch /shared/jobs/gpu_sim.sbatch
squeue
```
If a real NVIDIA GPU is exposed to WSL2 (`/dev/nvidia0`), Ansible automatically points `gres.conf` to `/dev/nvidia0` instead of the simulated device file. AMD/ROCm is not implemented here.

### 5. Rootless Apptainer Container
Build the `.sif` image as `hpcuser` (no root required) and submit it through Slurm:
```bash
apptainer build /shared/containers/workload.sif /shared/containers/workload.def
sbatch /shared/jobs/pi_container.sbatch
```
Compare the `elapsed_sec` in `/shared/logs/pi-container-<JOB_ID>.out` against the native run in `/shared/logs/pi-<JOB_ID>.out`.

---

## Scaling Study & Results

Run the automated scaling sweep (1, 2, 4, 8 tasks with 3 repetitions each) and generate the summary CSV and plots:
```bash
./scaling/run_scaling.sh
python3 ./scaling/plot_scaling.py
```
This writes `results/scaling.csv`, `results/scaling_summary.csv`, and `results/scaling_plots.png`.

> **Measured Results (`results/scaling_summary.csv`):** Generated on this Windows + WSL2 host (`alma-hpc`, 3 repetitions per point).

| Workload | Tasks | Mean (s) | Std (s) | Speedup ($T_1 / T_p$) | Efficiency (%) |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `pi` | 1 | 0.183642 | 0.001918 | 1.000 | 100.0 |
| `pi` | 2 | 0.096117 | 0.009124 | 1.911 | 95.5 |
| `pi` | 4 | 0.064303 | 0.004414 | 2.856 | 71.4 |
| `pi` | 8 | 0.071032 | 0.008397 | 2.585 | 32.3 |
| `matmul` | 1 | 0.121175 | 0.002308 | 1.000 | 100.0 |
| `matmul` | 2 | 0.083163 | 0.017934 | 1.457 | 72.9 |
| `matmul` | 4 | 0.062044 | 0.007116 | 1.953 | 48.8 |
| `matmul` | 8 | 0.131963 | 0.071985 | 0.918 | 11.5 |

![Scaling Plots](results/scaling_plots.png)

### Interpreting the Numbers on WSL2
Because `node01`–`node03` are logical daemons sharing **one physical machine**, increasing MPI tasks beyond the host's physical core count causes OS-level CPU contention. Even before saturation, scaling flattens due to:
1. **Amdahl's Law:** Serial setup, `MPI_Init`, and result collection do not speed up with more ranks.
2. **Communication Overhead:** Collective operations (`MPI_Reduce`, `MPI_Scatter`, `MPI_Bcast`, `MPI_Gather`) add synchronization cost as rank count grows.
3. **Shared Memory Bandwidth & Cores:** All ranks compete for the same host memory bus and CPU cache hierarchy.

---

## Concepts

- **Slurm:** A workload manager consisting of a central controller (`slurmctld`), node daemons (`slurmd`), and an accounting daemon (`slurmdbd` backed by MariaDB). Users submit jobs to partitions (`debug`, `batch`) via `sbatch`, and Slurm schedules them using backfill and consumable-resource tracking (`cons_tres`).
- **Munge:** An authentication service that creates and verifies cryptographically signed credentials using a shared secret key (`/etc/munge/munge.key`), allowing Slurm daemons to trust user identities without root-owned network sockets.
- **MPI (OpenMPI):** Message Passing Interface for distributed-memory parallelism. Each rank has its own address space and exchanges data explicitly via collectives (`MPI_Reduce`, `MPI_Bcast`, `MPI_Scatter`, `MPI_Gather`).
- **Apptainer vs. Docker:** Apptainer (formerly Singularity) is designed for HPC: it has **no background daemon**, runs **as the invoking user** (preventing privilege escalation), and packages environments into a **single immutable `.sif` file** that integrates naturally with Slurm and MPI.

---

## Limitations and Next Steps

- **Single-host simulation:** All 3 logical nodes share one WSL2 VM, CPU, and RAM.
- **No real interconnect:** Communication goes over loopback/shared memory rather than InfiniBand or RoCE.
- **SELinux & firewalld:** Not exercised under WSL2's default kernel/init setup.
- **Moving to real hardware:** Update `ansible/inventory/hosts.yml` with real controller/compute IPs, mount a shared NFS export at `/shared`, distribute `/etc/munge/munge.key` across nodes, and enable `firewalld` + SELinux enforcing mode.

---

## Troubleshooting

| Symptom | Likely Cause | Fix |
| :--- | :--- | :--- |
| `System has not been booted with systemd` | `/etc/wsl.conf` missing or WSL not restarted | Run `wsl --terminate alma-hpc` and reopen the distro |
| Nodes stuck in `drain` or `down` | `slurmd` port conflict or stale state | Check `scontrol show node`, then `sudo scontrol update NodeName=node01 State=RESUME` |
| `sacct` says accounting disabled | `slurmdbd` or `mariadb` not running | `sudo systemctl status mariadb slurmdbd` and re-run `ansible-playbook` |
| `mpicc: command not found` | OpenMPI bin dir not on `PATH` | `source /etc/profile.d/openmpi.sh` |
