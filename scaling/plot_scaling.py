#!/usr/bin/env python3
"""Generate speedup and parallel efficiency summary + plots from results/scaling.csv."""

import argparse
import csv
from collections import defaultdict
from pathlib import Path
import statistics


def load_results(csv_path: Path) -> dict[str, dict[int, list[float]]]:
    data: dict[str, dict[int, list[float]]] = defaultdict(lambda: defaultdict(list))
    with csv_path.open("r", encoding="utf-8", newline="") as handle:
        reader = csv.DictReader(handle)
        for row in reader:
            if row["elapsed_sec"] == "NA":
                continue
            workload = row["workload"].strip()
            tasks = int(row["tasks"])
            elapsed = float(row["elapsed_sec"])
            data[workload][tasks].append(elapsed)
    return data


def compute_metrics(data: dict[str, dict[int, list[float]]]) -> list[dict[str, float | int | str]]:
    rows = []
    for workload, task_map in sorted(data.items()):
        if 1 not in task_map:
            raise ValueError(f"Baseline (tasks=1) missing for workload '{workload}'")
        t1_mean = statistics.mean(task_map[1])
        for tasks in sorted(task_map.keys()):
            times = task_map[tasks]
            mean_t = statistics.mean(times)
            std_t = statistics.stdev(times) if len(times) > 1 else 0.0
            speedup = t1_mean / mean_t
            efficiency = (speedup / tasks) * 100.0
            rows.append({
                "workload": workload,
                "tasks": tasks,
                "mean_sec": mean_t,
                "std_sec": std_t,
                "speedup": speedup,
                "efficiency_pct": efficiency,
            })
    return rows


def write_summary(summary_rows: list[dict[str, float | int | str]], out_csv: Path) -> None:
    with out_csv.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(
            handle,
            fieldnames=["workload", "tasks", "mean_sec", "std_sec", "speedup", "efficiency_pct"],
        )
        writer.writeheader()
        for row in summary_rows:
            writer.writerow({
                "workload": row["workload"],
                "tasks": row["tasks"],
                "mean_sec": f"{row['mean_sec']:.6f}",
                "std_sec": f"{row['std_sec']:.6f}",
                "speedup": f"{row['speedup']:.3f}",
                "efficiency_pct": f"{row['efficiency_pct']:.1f}",
            })


def plot_metrics(summary_rows: list[dict[str, float | int | str]], out_dir: Path) -> None:
    import matplotlib.pyplot as plt

    by_workload: dict[str, list[dict[str, float | int | str]]] = defaultdict(list)
    for row in summary_rows:
        by_workload[str(row["workload"])].append(row)

    fig, axes = plt.subplots(1, 2, figsize=(11, 4.5))
    ax_speedup, ax_eff = axes

    all_tasks = sorted({int(r["tasks"]) for r in summary_rows})
    ax_speedup.plot(all_tasks, all_tasks, "k--", alpha=0.5, label="Ideal")

    for workload, rows in sorted(by_workload.items()):
        rows.sort(key=lambda r: int(r["tasks"]))
        tasks = [int(r["tasks"]) for r in rows]
        speedup = [float(r["speedup"]) for r in rows]
        eff = [float(r["efficiency_pct"]) for r in rows]
        ax_speedup.plot(tasks, speedup, marker="o", label=workload)
        ax_eff.plot(tasks, eff, marker="s", label=workload)

    ax_speedup.set_title("Speedup vs. MPI Tasks (Single-Host WSL2)")
    ax_speedup.set_xlabel("MPI Tasks")
    ax_speedup.set_ylabel("Speedup (T1 / Tp)")
    ax_speedup.set_xticks(all_tasks)
    ax_speedup.grid(True, linestyle=":", alpha=0.6)
    ax_speedup.legend()

    ax_eff.set_title("Parallel Efficiency vs. MPI Tasks")
    ax_eff.set_xlabel("MPI Tasks")
    ax_eff.set_ylabel("Efficiency (%)")
    ax_eff.set_xticks(all_tasks)
    ax_eff.set_ylim(0, 115)
    ax_eff.grid(True, linestyle=":", alpha=0.6)
    ax_eff.legend()

    fig.tight_layout()
    fig.savefig(out_dir / "scaling_plots.png", dpi=150)
    plt.close(fig)


def main() -> None:
    parser = argparse.ArgumentParser(description="Analyze and plot MPI scaling results.")
    parser.add_argument(
        "--input",
        type=Path,
        default=Path(__file__).resolve().parent.parent / "results" / "scaling.csv",
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=Path(__file__).resolve().parent.parent / "results",
    )
    args = parser.parse_args()

    data = load_results(args.input)
    summary = compute_metrics(data)
    write_summary(summary, args.output_dir / "scaling_summary.csv")
    plot_metrics(summary, args.output_dir)
    print(f"Generated {args.output_dir / 'scaling_summary.csv'} and {args.output_dir / 'scaling_plots.png'}")


if __name__ == "__main__":
    main()
