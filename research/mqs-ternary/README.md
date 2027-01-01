# MQS-TERNARY-001 — exact Fibonacci phase registers

This separate native Fortran research lane represents the two phases
in the historical MQS ER bridge at upstream commit 1650b4906d20fb0972eadae7b1ffb84d2cf4e268
(`mqs/crates/mqs-substrate/src/er_bridge.rs`, phase comment).
No upstream file is copied or modified. The distinct 72-file MQS recovery
and non-Abelian two-generator model are not included or credited here.

Let zeta = exp(i*pi/5). R_vac = zeta^4, R_tau = zeta^7.
The 5D signed cyclic shift S acts on Z[x]/(x^5+1), with S^5=-I,
S^10=I and S^-1=S^T. It maps to complex phase multiplication under
evaluation x=zeta. This representation has a redundant dimension.
The 4D companion matrix C acts on Z[x]/(x^4-x^3+x^2-x+1).
The integer projection L reduces x^4 to -1+x-x^2+x^3;
L*S^k=C^k*L. Both sets of ten phase matrices have ternary entries.
The 4D register is not assumed orthogonal in the Euclidean metric.
All products use native integer MATMUL, not GF(3) or floating point.
The complex reference uses binary64 only for numerical cross-checks.
A commuting phase subgroup is not the full non-Abelian braid group;
F-moves and full two-generator braid semantics are separate obligations.

## Replay

From this directory, in a disposable checkout:
```sh
gfortran -std=f2018 -O3 phase.f90 -o phase-opt
gfortran -std=f2018 -O0 -g -fcheck=all -fsanitize=undefined phase.f90 -o phase-check
UBSAN_OPTIONS=halt_on_error=1 ./phase-check --check
/usr/bin/time -f 'rss_kib=%M wall_s=%e' taskset -c 0 ./phase-opt
```

Native source SHA-256:
79c212370b27ace36b83d442f4930741421a56ad4eda2a74663de9a8152f8797

Actual runs: GNU Fortran 14.2.0, x86_64 Linux, AMD EPYC 9V74.
Two fresh optimized processes, pinned to CPU 0; separate checked run
exit 0. Each process passed ten phase matrices per register, all 100
composition pairs per register, all 1024 ten-symbol words over {4,7}
and the 1024 corresponding inverse words in both registers. Projection,
transpose and numerical complex evaluation checks also executed.
No formal proof credit.

## Benchmark

Each row is a wall-clock batch of one million successive phase-vector
updates, including deterministic exponent selection but excluding phase
table construction. Five batches per mode per process; rotating mode
order. Exact final register coordinates checked, complex scalar checked
within 1e-8 of final expected phase. Raw logs in run1.csv and run2.csv
(include a correctness line before the CSV header). Mode 0 = 5D integer
MATMUL; mode 1 = 4D integer MATMUL; mode 2 = precomputed complex scalar
multiply. Timings are not a comparison to repeatedly evaluating sin/cos,
nor a full braid workload. No machine isolation guarantee.

| Mode | Run 1 median ns/update | Run 2 median ns/update |
|---|---:|---:|
| 5D signed shift matrix | 23.902083 | 22.432939 |
| 4D cyclotomic matrix | 17.772046 | 13.032466 |
| complex scalar | 4.148597 | 4.012084 |

Whole process peak RSS 1028 KiB in both runs; wall times 0.28 s and 0.20 s.
The complex scalar baseline wins this workload; the integer benefit is
exactness and reversible matrix structure, not demonstrated speed.
No private MUTMAL link, Go JCL dispatch, independent Haskell/Rust replay,
ER=EPR physical result or biological validation is claimed.
