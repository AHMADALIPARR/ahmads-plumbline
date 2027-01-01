# JCL-GATE-001 — Exact routing readout

This lane reads a **supplied** algebraic routing vector; it does not
interpret the ten control opcodes or execute jobs. Preserve the original
Turing codes, gate-to-job frame and canonical serializers. The only
dispatcher additions are explicit `--gate-route-readout` and
`--gate-route-paths` operations. Nothing grants lease or commit authority.

A path amplitude is represented in the existing PUEIR field
Q(√2,i) as a + b√2 + i(c + d√2), with rational coefficients. No float
or epsilon is used. Discrete Clifford+T fixtures are representable
exactly; arbitrary-angle Rz is not rounded into this field.

The squared-modulus score is

    |α|² = (a² + 2b² + c² + 2d²) + (2ab + 2cd)√2.

The Go comparator orders a difference u + v√2 exactly using rational
signs and the comparison u² versus 2v² when signs oppose. The independent
base-only Haskell reference uses the existing Pueir.ExactAlgebra
`cNormSq` and a separate rational interval-bisection ordering method.

## Readout policy

* Exact path accumulation is componentwise rational addition; opposing
  contributions may cancel exactly. This is a classical routing score
  aggregation, not a claim that arbitrary such sums implement a unitary
  quantum evolution.
* Hard eligibility filters are supplied independently before selection.
  Conflicting eligibility among contributions is rejected. A numerical
  cancellation is not an authorization veto.
* Strict mode selects the unique positive eligible maximum and abstains
  for equal maxima, zero vector or no eligible alternatives.
* Explicit tie-balancing mode samples only among equal positive eligible
  maxima using their conditional squared-modulus distribution (uniform
  because the weights are equal). It never samples an unequal or
  ineligible backend. Backend IDs are sorted before the seeded standard
  Go PRNG draw so enumeration order cannot change the sample for a
  fixed seed. This is reproducible sampling, not cryptographic randomness.
* Every result is UNADMITTED. No backend receives execution authority.

The CLI accepts a bounded six-column tab-separated vector file
(backend, eligible 0/1, a, b, c, d). Each rational can use integer,
decimal or numerator/denominator syntax accepted by the existing
tensor rational parser. The path mode accepts repeated backend IDs
and adds exact contributions; the vector mode rejects duplicates.

```sh
go-native --gate-route-readout strict 7 vector.tsv
go-native --gate-route-readout ties 7 vector.tsv
go-native --gate-route-paths strict 7 paths.tsv
```

## Qualification

Two independent executions match 521/521 exact Go/PUEIR decisions
(3,222 frozen fixture rows). Six actual PUEIR circuit-generated vectors
cover H, HH, HTH, a T⁴ phase flip, inverse composition and CNOT on its
stated basis vector. All six have exact unit norm; the H path ties,
HH and the inverse return to Path_0, phase flip routes to Path_1, CNOT
routes the supplied state to Path_3. This is finite exact circuit
qualification, not full gate-job dispatch or arbitrary Rz execution.

The strict reference corpus yields 329 unique selections, 25 ties,
150 zero vectors and 17 cases with no eligible backend. Exact
near-cancellation, global phase, ineligible high scores and malformed
input controls pass.

In the equal-maxima sample across 4,096 explicit seeds, Dex was selected
2,012 times and Fortran 2,084 times. Seed 7 selects Dex. Both backends
had squared modulus exactly 1; the lower-weight and ineligible routes
were never selected. Counts are observed deterministic samples, not a
claim about true randomness or calibrated physical probabilities.

```sh
GHC=/path/to/ghc OMEGA_GO=/path/to/go \
  sh research/jcl-gate-crossover/readout/check.sh /private/new-run
cd compiler/pueir/kernel/go
GOMAXPROCS=1 taskset -c 2 go test -run '^$' -bench '^BenchmarkGateRoute' \
  -benchtime=250ms -count=3 -benchmem
```

The benchmark includes rational parsing, score calculation and exact
comparison; the interference benchmark also includes path accumulation.
It does not measure backend execution or a precomputed/cached score
lookup. Timing variability is retained separately from canonical
evidence. G7 remains unsealed.

Observed median of three native pinned-core benchmark samples:

| Workload | Median | Allocation observation |
|---|---:|---:|
| Strict, 8 candidates | 91.034 µs | 793 allocs/op |
| Strict, 32 candidates | 377.123 µs | 3,079 allocs/op |
| Strict, 128 candidates | 2.053 ms | 12,201 allocs/op |
| Tie sampling, 8 candidates | 369.027 µs | 792 allocs/op |
| Interference, 32 cancelling pairs + winner | 1.253 ms | about 4,391 allocs/op |

These are measured end-to-end exact-readout costs, not nanosecond-scale
gate evolution. Parsing and `big.Rat` temporaries are significant.
A future optimization can compile immutable amplitude operands once and
reuse exact arithmetic storage, but must requalify output equality and
explicit input changes; no such optimization is credited here.
