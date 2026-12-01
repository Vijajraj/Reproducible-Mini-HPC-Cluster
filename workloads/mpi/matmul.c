#include <mpi.h>
#include <stdio.h>
#include <stdlib.h>

/*
 * Dense matrix multiplication C = A * B (N x N) distributed by rows across MPI ranks.
 * Default N = 512 (can be overridden via argv[1]).
 */
int main(int argc, char **argv) {
    int rank = 0;
    int size = 1;
    int n = 512;

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    MPI_Comm_size(MPI_COMM_WORLD, &size);

    if (argc > 1) {
        int parsed = atoi(argv[1]);
        if (parsed > 0) {
            n = parsed;
        }
    }

    /* Pad rows if N is not evenly divisible by size */
    int rows_per_rank = (n + size - 1) / size;
    int padded_n = rows_per_rank * size;

    double *A = NULL;
    double *B = (double *)malloc((size_t)n * n * sizeof(double));
    double *C = NULL;
    double *local_A = (double *)calloc((size_t)rows_per_rank * n, sizeof(double));
    double *local_C = (double *)calloc((size_t)rows_per_rank * n, sizeof(double));

    if (!B || !local_A || !local_C) {
        fprintf(stderr, "Rank %d: memory allocation failed\n", rank);
        MPI_Abort(MPI_COMM_WORLD, 1);
    }

    if (rank == 0) {
        A = (double *)calloc((size_t)padded_n * n, sizeof(double));
        C = (double *)calloc((size_t)padded_n * n, sizeof(double));
        if (!A || !C) {
            fprintf(stderr, "Rank 0: memory allocation failed\n");
            MPI_Abort(MPI_COMM_WORLD, 1);
        }
        for (int i = 0; i < n; i++) {
            for (int j = 0; j < n; j++) {
                A[i * n + j] = (double)((i + j) % 100) * 0.01;
                B[i * n + j] = (double)((i * 2 + j) % 100) * 0.01;
            }
        }
    }

    MPI_Barrier(MPI_COMM_WORLD);
    double t_start = MPI_Wtime();

    MPI_Scatter(A, rows_per_rank * n, MPI_DOUBLE,
                local_A, rows_per_rank * n, MPI_DOUBLE, 0, MPI_COMM_WORLD);
    MPI_Bcast(B, n * n, MPI_DOUBLE, 0, MPI_COMM_WORLD);

    for (int i = 0; i < rows_per_rank; i++) {
        for (int k = 0; k < n; k++) {
            double aik = local_A[i * n + k];
            for (int j = 0; j < n; j++) {
                local_C[i * n + j] += aik * B[k * n + j];
            }
        }
    }

    MPI_Gather(local_C, rows_per_rank * n, MPI_DOUBLE,
               C, rows_per_rank * n, MPI_DOUBLE, 0, MPI_COMM_WORLD);

    double t_end = MPI_Wtime();

    if (rank == 0) {
        double checksum = 0.0;
        for (int i = 0; i < n; i++) {
            checksum += C[i * n + i];
        }
        printf("tasks=%d n=%d trace=%.6f elapsed_sec=%.6f\n",
               size, n, checksum, t_end - t_start);
        free(A);
        free(C);
    }

    free(B);
    free(local_A);
    free(local_C);
    MPI_Finalize();
    return 0;
}
