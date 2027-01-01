# STA-002 — encoded-time Rule 90 scaling

The qualified STA-001 polynomial shift-factor operators are reused unchanged.
The independent reference is general multiplication in
`GF(2)[x]/(x^w-1)`: each pair of nonzero monomials contributes a
coefficient at the sum of exponents modulo (w), and coefficient addition is
XOR. Binary exponentiation computes `(x+x^(w-1))^n`, followed by polynomial
multiplication by the initial state. Unlike the direct operator, the reference
does not use the two-shift Frobenius identity. Exact orbit reduction on the
width-11 ring and bounded sequential replay independently cross-check results.

## Encoded inputs

Widths 11, 23, 37; sparse exponent `n=2^(b-1)`, dense exponent `n=2^b-1`,
and tick zero. Bit lengths (b=0,1,8,16,51,128,512,2048,4096). The samples
include `2^50` and `2^4095`, not sequential execution for these counts.
The zero and one bit-length sparse/dense fixtures coincide intentionally.
Output rows: width, encoded bit length, exponent form, set bits, modular
doubling schedule length, logical cell-XOR operations, output ring.

For (b>0), the symbolic shift algorithm scans (b) exponent bits and schedules
at most (b) modular offset doublings; the final offset need not be realized by
a lazy evaluator. It applies `popcount(n)` shift-XOR factors.
The logical XOR count is `w * popcount(n)`. A shift offset is
computed by modular doubling, not by constructing (2^j) and then reducing;
offset values remain bounded by (w). Exponent bit scans on a repeatedly shifted
arbitrary precision integer may incur up to quadratic bit work in (b), plus
input construction/parsing. Haskell list rotations traverse at most O(w)
elements per factor, whereas native Lisp uses integer bit-packed rotation.
Dex folds over an explicit Boolean exponent array (input storage O(b)), with
a modular offset accumulator and array shift-XOR on its width-11 lattice.
No compiler-level operation count or asymptotic bound on arbitrary automata
is implied. Finite-orbit reduction is an independent small-ring test, not a
general efficient orbit-finding algorithm.

## Native replays

Native Dex reuses CAReconcile's definitions and original width-11 seed.
Its separate direct function constructs the sparse/dense exponent bits and
performs its own folding and cyclic array gather. It does not consume
precomputed offsets, states, or Haskell results. Native diagnostic text and
binary/bitcode/upstream-source identities are checked.

Benchmark widths 257 and 1021. Cold Haskell samples measure individual process
wall time/RSS including startup, exponent construction, seed construction,
direct computation, and checksum. Warm samples use the same executable in one
process, with one excluded warm-up per fixture and five varying deterministic
seed samples, three of which are independently matched against cold-run checksums.
Dex timings measure two complete compiler script processes using a compatible
prelude cache; these include compilation/JIT, and are not isolated kernel
timings. Native clocks measure computation, never physical time evolution.
No symbolic prediction generates a World Tick or synthetic WORM record.

Run with the previous qualified toolchains:

`sh runtime/orchestrator/training/sta002/rule90/check.sh NEW_OUTPUT_DIR`

Canonical artifacts: haskell.tsv, lisp.tsv, lisp-full.tsv, dex-1.tsv,
dex-2.tsv, dex-reference.tsv, direct.dx, inherited-sources.sha256, counts.tsv.
Timing and compiler diagnostics remain separate evidence.

Bounded timing control: width 257, ticks 16, 64, 256, three seeds per
case. Direct and original sequential CA evaluation are compared as exact
complete rings before timing. Three samples per method/tick are then
measured both within one process and in independent fresh processes.
The deterministic bounded-check.tsv is included in canonical replay.
