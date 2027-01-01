# STA-003 — Adaptive temporal optimization
## Gate A: exact temporal reduction

Scope: width 1021, periodic binary ring, original Rule 90 operator A = X + X^-1
over GF(2)[X]/(X^1021-1). Native integer exponent encoding is bounded to
4096 bits by the workload parser. This is not a generic compiler pass.

Modular doubling gives 2^170 = -1 (mod 1021), so in characteristic two
A^(2^170) = X^(2^170) + X^(-2^170) = A. Multiplying by positive powers
gives the relation A^(k+M) = A^k for k >= 1, M = 2^170-1. Hence use
0 at tick zero and 1 + ((tick-1) mod M) otherwise. This derivation does
not assert invertibility, and does not require M to be a minimal period.
Wrong-width and positive-multiple-versus-zero controls are distinct.

The Haskell reference uses integer division for the canonical reduction,
the independently implemented block fold for the candidate, and the
unchanged STA-001 direct evolution for every whole output. Dex folds the
exponent itself using 17 ten-bit limbs per 170-bit block (up to 25 blocks).
The raw limb sum is at most 25*1023, and the first carry at most 25;
two further end-around passes suffice. Zero remains all zero, and nonzero
multiples of M become all ones. The resulting 170-bit representation
feeds the width-specialized existing STA-002 shift-factor kernel, not a new
CA rule implementation. A basis impulse suffices to compare signatures
of these linear translation-equivariant cyclic operators; additional
variable-seed comparisons exercise all strategies in the measured lane.

## Gate B: fitness, not mathematical authority

A separate episodic engine stores measured strategy labels. The original
CA-engine recall function ranks binary features (encoded length thresholds,
density, and sequential eligibility), not symbolic CA induction. Labels
are medians of three observed warm measurements, with deterministic
lexical tie-breaking. All allowed strategies return the same exact state.
The empty-memory baseline is direct execution. Sequential replay is
limited to 32 ticks; a held-out label is not available during selection.
Predictions are hashed before holdout measurements. Selection itself is
included in the separately measured selected-path runtime. A noisy ratio
can be negative; it is not clipped or manufactured to zero.

Truth records go through the existing Go tensor gate separately from
observational fitness labels. The latter verifies the arithmetic used to
classify timing samples (independent native Haskell and awk medians);
it does not elevate physical measurements into immutable mathematical
knowledge. The restored STA-002 QA5 state is compared before and after
fitness learning and the original 512 records replayed; the new fitness
engine is stored beside it, not as facts in the authoritative QA5 theory.
No World Tick is committed by the experiment, no lease is issued by a
prediction and G7 is unsealed. The inherited authority regression remains
separate.

Warm Haskell costs are for the actual native base-only Haskell strategy
implementations; the separate cold Dex process samples include compiler
startup, compilation and native execution with a copy of the pinned prelude
cache. These do not establish Dex kernel-only time or transfer a Haskell
fitness label across backends. Timings and learned labels may legitimately
vary on fresh runs; only canonical mathematical records must match
byte-for-byte. Fixed-label restored predictions must match exactly.

## Reproduction

Use the verified STA-002 archive and T1 core (see STA-002 provenance).
Supply the pinned toolchain variables from STA-002 and an unused output
directory.

```sh
make check-sta003 STA_T1_CORE=/path/learned.core \
  STA002_PERSISTENCE=/path/sta002/learning/persistence \
  STA003_OUT=/path/fresh-run
```

Do not commit raw training observations or SBCL images to the public tree.
Measured aggregate evidence lives in evidence/training/sta003/.

For cold per-strategy and selected-path latency/RSS (three entirely fresh
Haskell processes per admitted strategy and workload), run
`sh runtime/orchestrator/training/sta003/cold.sh RUN_OUTPUT NEW_COLD_OUTPUT`.
All 96 timed outputs must match the corresponding warm direct output.

The aggregate ledger and per-workload median tables are in
[evidence/training/sta003](../../../../evidence/training/sta003/).

## Observed qualification

The final native run independently matched 25 Haskell records and 75 Dex
outputs in each of two processes. Go admitted 125 exact truth records and
kept one deliberately flipped-bit control in the counterexample stream.
The fitness policy admitted 12 observational labels; Lisp and Haskell
choices match on ten held-out feature vectors and after image restoration.
Three training labels differed between the exploratory and integrated
measurements. This is observed timing variation, not mathematical drift.

The learned policy picked the fastest independently timed warm Haskell
strategy on 6/10 workloads. Measured selected-path medians totaled 48.675 ms
versus 43.295 ms for the per-case fastest fixed alternatives, 977.896 ms
for always direct, and 51.479 ms for always compressed. The signed mean
regret is 12.47%; three negative per-case ratios reflect measurement
variability. These samples do not establish a universal cost oracle.
The 4096-bit dense native Dex process median was 2.514 s compressed versus
4.198 s direct, while sparse was 3.888 s compressed versus 2.823 s direct.
Each has three samples including the compiler. Warm Haskell costs and
cold Dex costs are not interchangeable.

The original state, 512 prior records, lease and World Tick checks remain
unchanged. The new learned choices do not claim optimization authority.
