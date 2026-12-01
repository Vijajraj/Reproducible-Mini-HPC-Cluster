# SPEC: Reproducible Mini HPC Cluster (Windows + WSL2)

Status: Draft v1
Audience: AI coding assistant and the author. Implement requirements one at a time and make the matching acceptance criteria pass before moving on.

---

## 1. Purpose

Build a small, fully automated, reproducible HPC environment that runs on a Windows laptop without Docker or a heavy hypervisor stack. It demonstrates practical HPC and Linux administration skills: a real Slurm scheduler, MPI workloads, daemonless containers, configuration management, and CI.

The project is a learning and portfolio artifact. It is not a performance-benchmarking platform for real clusters.

## 2. Goals

- G1. Stand up a working Slurm cluster (controller plus logical compute nodes) with accounting.
- G2. Run MPI workloads through Slurm and measure scaling.
- G3. Run the same workload in an Apptainer container.
- G4. Automate every setup step with Ansible so the environment can be rebuilt from scratch.
- G5. Validate the automation in CI on every push.
- G6. Document results and limitations honestly.

## 3. Non-goals

- No Docker, Docker Desktop, Kubernetes, or Hyper-V/VirtualBox requirement for the core path.
- No real interconnect (InfiniBand/RoCE) performance claims.
- No production hardening, multi-tenant security, or high availability.
- No Windows-native HPC schedulers.

## 4. Constraints

- Host: Windows 10/11 with WSL2 and systemd enabled.
- Guest OS: AlmaLinux 9 (RHEL-compatible), imported as a WSL2 distro.
- Languages: PowerShell (host automation), YAML (Ansible), C or Python (MPI workloads), Bash (job scripts).
- All tools must be open source and free.
- Everything must be reproducible from the repository plus public package repositories.

## 5. Architecture

```
Windows host
 |- PowerShell bootstrap  ->  creates/imports the WSL2 distro
 `- WSL2: AlmaLinux 9 (systemd)
     |- Ansible (runs locally against the distro)
     |- munge + slurmctld + slurmdbd (+ MariaDB)  [controller]
     |- N logical compute nodes (slurmd instances)
     |- OpenMPI
     |- Apptainer
     `- /shared  (job scripts, logs, results)
```

Design note on nodes: WSL2 distros share one virtual machine and one network identity, so separate distros cannot act as independent network nodes. The default topology therefore simulates N logical compute nodes on a single distro (see R3). Ansible roles must still be host-agnostic so the same roles can later be applied to real multi-host inventories.

## 6. Requirements

### R1. Host bootstrap
- R1.1 A PowerShell script checks prerequisites (WSL2 enabled, version, free disk) and exits with a clear message if any fail.
- R1.2 The script imports an AlmaLinux 9 root filesystem as a named WSL2 distro and enables systemd through `/etc/wsl.conf`.
- R1.3 The script is idempotent: running it again does not recreate or break an existing distro unless `-Force` is passed.
- R1.4 The script installs Ansible inside the distro and runs the main playbook.

### R2. Base system configuration (Ansible role `base`)
- R2.1 Install required packages, enable EPEL/CRB repositories as needed.
- R2.2 Create an `hpcuser` account and an `hpc` group with a shared directory `/shared` (mode 2775, setgid).
- R2.3 Configure `chrony`, hostname resolution, and SSH keys for `hpcuser`.
- R2.4 Role must pass `ansible-lint` with no errors and be idempotent (second run reports zero changes).

### R3. Slurm cluster (roles `munge`, `slurm`)
- R3.1 Install and configure Munge with a generated key.
- R3.2 Install and configure `slurmctld` and one or more `slurmd` instances.
- R3.3 Default topology: 3 logical compute nodes, 4 CPUs each, defined from an Ansible variable file (`group_vars/all.yml`).
- R3.4 Two partitions: `debug` (short time limit, default) and `batch`.
- R3.5 Accounting enabled with `slurmdbd` and MariaDB; `sacct` shows completed jobs.
- R3.6 Provide a simulated GPU resource (GRES) on one node for scheduling demos, and real GPU GRES configuration documented as optional when a CUDA-capable GPU is exposed to WSL2.
- R3.7 The multiple-`slurmd` approach and any required build flags are documented in the README.

### R4. MPI workloads (role `mpi`)
- R4.1 Install OpenMPI and build the example programs in `workloads/mpi/`.
- R4.2 Include at least: an MPI pi estimation program and an MPI matrix multiplication program.
- R4.3 Provide `sbatch` scripts that run each program with 1, 2, 4 and 8 tasks.
- R4.4 Provide a job array example and a dependency example (`--dependency=afterok`).

### R5. Scaling study
- R5.1 A script collects wall-clock times for each task count, with at least 3 repetitions per point.
- R5.2 A script generates a CSV and plots of speedup and parallel efficiency.
- R5.3 Results are committed under `results/` and summarized in the README with an explanation of where scaling flattens (Amdahl's law, communication overhead, shared CPU cores).
- R5.4 The README states that all nodes share one physical machine and what that means for interpreting the numbers.

### R6. Containers (role `apptainer`)
- R6.1 Install Apptainer in rootless mode.
- R6.2 Provide a definition file (`containers/workload.def`) that packages one workload (MPI or Python/NumPy or PyTorch CPU benchmark).
- R6.3 Run the containerized workload through Slurm and compare runtime against the native run.
- R6.4 Document how Apptainer differs from Docker (no daemon, runs as the invoking user, SIF image file).

### R7. GPU support (optional module)
- R7.1 If an NVIDIA GPU is exposed to WSL2, provide a CUDA test job submitted through Slurm.
- R7.2 If no GPU is available, the repo must still work end to end, and the simulated GRES from R3.6 is used.
- R7.3 AMD/ROCm is documented as notes only, not implemented.

### R8. Configuration-management extras (optional modules)
- R8.1 OpenPBS role that can replace Slurm, with a short comparison of commands and concepts (`sbatch` vs `qsub`, and so on).
- R8.2 One SaltStack masterless state that mirrors one Ansible role, with a short comparison.
- R8.3 Terraform is used only where it adds real value (for example a cloud GPU VM definition validated in CI). It is not required for the local cluster.

### R9. Observability (optional module)
- R9.1 Collect basic metrics (CPU, memory, job counts) and present them through Netdata or Prometheus plus Grafana.

### R10. CI/CD
- R10.1 GitHub Actions workflow triggers on push and pull request.
- R10.2 Lint stage: `yamllint`, `ansible-lint`, `shellcheck`, PSScriptAnalyzer for PowerShell, `terraform validate` if Terraform files exist.
- R10.3 Test stage: on an Ubuntu or Rocky runner, apply the Slurm and MPI roles to a single node and run a smoke `sbatch` job; the workflow fails if the job does not finish `COMPLETED`.
- R10.4 Artifacts: upload the smoke job output and, where practical, the scaling CSV.
- R10.5 CI does not require a GPU or WSL2.

### R11. Documentation
- R11.1 README includes: overview, architecture diagram, prerequisites, quick start, how to run each workload, results, limitations, and troubleshooting.
- R11.2 A short "Concepts" section explains Slurm scheduling, Munge, MPI, Apptainer vs Docker, and why scaling flattens, in the author's own words.
- R11.3 A "Limitations and next steps" section covers: single-host simulation, no real interconnect, SELinux/firewalld not exercised under WSL2, and what would change on real hardware.

## 7. Acceptance criteria

- AC1 (R1): Running the bootstrap script on a clean machine with WSL2 creates the distro; running it a second time makes no destructive changes.
- AC2 (R2): `ansible-playbook` second run reports `changed=0`.
- AC3 (R3): `sinfo` shows 3 nodes in `idle` state across the `debug` and `batch` partitions.
- AC4 (R3): `sbatch` hello-world job finishes `COMPLETED` and appears in `sacct`.
- AC5 (R4): The pi estimation job with 4 tasks produces a result within 0.01 of the true value of pi and completes `COMPLETED`.
- AC6 (R4): A job with `--dependency=afterok` does not start until its parent job completes successfully.
- AC7 (R5): `results/` contains CSV data and plots for 1, 2, 4, 8 tasks with 3 repetitions each, and the README table matches the CSV.
- AC8 (R6): The Apptainer image builds without root privileges, and the containerized job completes under Slurm with output matching the native run.
- AC9 (R7): With no GPU present, a job requesting the simulated GRES is scheduled only on the node that has it, and two jobs requesting the single simulated GPU never run concurrently.
- AC10 (R10): A pull request with an `ansible-lint` error fails CI; a clean push passes all stages and uploads the artifacts.
- AC11 (R11): A new reader can follow the README from a clean Windows machine to a completed MPI job without needing outside help.

## 8. Repository layout

```
hpc-mini-cluster/
|- SPEC.md
|- README.md
|- bootstrap/
|   `- Install-HpcCluster.ps1
|- ansible/
|   |- ansible.cfg
|   |- inventory/hosts.yml
|   |- group_vars/all.yml
|   |- site.yml
|   `- roles/ (base, munge, slurm, mpi, apptainer, [pbs], [gpu])
|- workloads/
|   |- mpi/ (pi.c, matmul.c, Makefile)
|   `- jobs/ (hello.sbatch, pi.sbatch, matmul.sbatch, array.sbatch, deps.sh)
|- containers/
|   `- workload.def
|- scaling/
|   |- run_scaling.sh
|   `- plot_scaling.py
|- results/
|- salt/            (optional)
|- terraform/       (optional)
|- docs/
|   `- architecture.png
`- .github/workflows/ci.yml
```

## 9. Working agreement for the AI assistant

1. Read this spec fully before writing code.
2. Implement one requirement at a time, in numeric order, and state which acceptance criteria the change should satisfy.
3. Do not invent requirements, tools, or results. If something is unclear or not achievable on WSL2, say so and propose options instead of guessing.
4. Do not fabricate benchmark numbers. Every number in the README must come from a real run recorded in `results/`.
5. Keep roles idempotent and lint-clean.
6. Prefer simple, readable code over clever code, and add comments only where intent is not obvious.
7. After each requirement, list what was verified and what remains unverified.

## 10. Definition of done

- All non-optional requirements (R1-R6, R10, R11) implemented.
- AC1-AC8, AC10 and AC11 pass; AC9 passes if R7 is implemented.
- Results and limitations are documented honestly.
- The author can explain every component and design choice without assistance.
