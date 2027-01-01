# STA-003 cross-backend qualification

Independent polynomial algebra (Fortran), packed rotations (Java/Clojure)
and the existing typed Boolean array implementation (Dex). The four
user-supplied original sources are unchanged and verified by source
manifest. The private source archive also contains its original report,
results and toolchain information; raw data and full result arrays are
not published here.

The Fortran benchmark extracts the original polynomial evaluator body
verbatim and adds an independent bit-by-bit Horner reduction modulo
2^170−1, with positive multiples distinct from zero. The Java adapter
uses the original BigInteger rotation and mask. The Dex adapter
parameterizes only the initial state in the prior qualified native
kernel. It uses the existing Mersenne fold and shift-factor execution.
All implementations consume the same MSB-first exponent and 1021
coefficients, read at runtime. The Fortran folded output and reduced
exponent are checked on all 72 original cases; the unchanged Clojure
source is executed in a JVM for both strategies on those same 72 cases.

## Measured dense 4096-bit execution

One pinned CPU core (Intel Xeon Platinum 8573C), three processes per
method, each with one discarded warmup and five measured batches of
eight transitions. Warm wall times include input, arithmetic, output and
flush, but exclude JIT/compiler startup. Cold process times include the
entire six-batch process (48 outputs, not a single query).

| Backend | Direct warm batch | Folded warm batch | Folded process (48) |
|---|---:|---:|---:|
| Dex | 120.787 ms | 0.909 ms | 3.962 s |
| Fortran | 173.811 ms | 8.673 ms | 54.896 ms |
| JVM | 106.085 ms | 18.802 ms | 308.067 ms |

Dex folded is approximately 9.54x faster than Fortran folded in the timed
in-process region of this workload. Fortran folded is approximately
72.2x faster for the specified fresh-process workload. These are sampled
costs with these compiler configurations, not inherent language rankings
or a universal crossover threshold. The separate process RSS includes
compiler memory where a compiler is invoked.

## Learning

Five observed training labels (six backend/strategy options) are
derived independently by awk and Haskell and verified through the
existing Go serializer as *observations*, never as QA5 mathematical
facts. Existing Lisp/Haskell episodic Hamming recall predicts four
unseen workloads. The four choices matched, including fresh restoration
of the separate Lisp fitness image. Each selected Dex folded, exactly
as a fixed Dex-folded baseline would; no improvement over that baseline
is claimed. Mean replay regret including measured Haskell selector
overhead was 17.52%. This is the sum of independently timed selection and
batch costs, not an integrated cross-process dispatch measurement.

## Reproduction

Set FC (GNU Fortran), JAVA_HOME (JDK 21), CLOJURE_CP (Clojure plus its
runtime dependencies), GHC, SBCL, OMEGA_GO, and the verified Dex variables
DEX, DEX_ROOT, DEX_CACHE_SEED, DEX_UPSTREAM_MANIFEST as in STA-003.
On Linux x86-64, the native Dex timing adapter uses libc clock_gettime
with checked timespec layout. The timer and IO are not replacement
computational kernels.

```sh
make check-sta003-cross STA003_CROSS_OUT=/path/fresh
sh runtime/orchestrator/training/sta003-cross/pinned.sh /path/fresh/bench 1
```

The second command needs the selected CPU in the process affinity mask.
Individual timing rows, native outputs, receipts and private fitness
images remain in the research archive. Neither the benchmark nor its
separate observational memory commits a World Tick or grants authority.

[Aggregate results](../../../../evidence/training/sta003-cross/)

A second full integrated run from the repository entry point returned
exit 0. All 63 canonical backend output/reference files, original
corpus, generated adapter bytes, five observed labels and four predicted
choices matched the first run. Raw timing values varied, as expected;
fresh mean replay regret was 7.17%. The first pinned results above
remain unchanged. This is limited empirical strategy selection, not
proof of optimality or a cold-process dispatcher.
