#include <math.h>
#include <mpi.h>
#include <stdio.h>
#include <stdlib.h>

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

/*
 * Numerical integration of 4 / (1 + x^2) on [0, 1] using MPI_Reduce.
 * Default interval count: 100,000,000 (can be overridden via argv[1]).
 */
int main(int argc, char **argv) {
    int rank = 0;
    int size = 1;
    long long num_steps = 100000000LL;

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    MPI_Comm_size(MPI_COMM_WORLD, &size);

    if (argc > 1) {
        long long parsed = atoll(argv[1]);
        if (parsed > 0) {
            num_steps = parsed;
        }
    }

    double t_start = MPI_Wtime();
    double step = 1.0 / (double)num_steps;
    double local_sum = 0.0;

    for (long long i = rank; i < num_steps; i += size) {
        double x = (i + 0.5) * step;
        local_sum += 4.0 / (1.0 + x * x);
    }

    double global_sum = 0.0;
    MPI_Reduce(&local_sum, &global_sum, 1, MPI_DOUBLE, MPI_SUM, 0, MPI_COMM_WORLD);

    double t_end = MPI_Wtime();

    if (rank == 0) {
        double pi_est = step * global_sum;
        double err = fabs(pi_est - M_PI);
        printf("tasks=%d steps=%lld pi=%.10f error=%.10e elapsed_sec=%.6f\n",
               size, num_steps, pi_est, err, t_end - t_start);
    }

    MPI_Finalize();
    return 0;
}
