# Bio-Symbolic T2A · long-horizon and compositional transfer

Pinned [T1 baseline](../t1/README.md): PR #33 at
`19414fe9973ac1355623c15c76a590f378d9aaf1`.
This bounded binary lane extends learned-operator evaluation, not the
learning engine. Ternary acquisition, 2D Game of Life learning, continuing
learning from new observations and licensed cross-domain records remain
separate research lanes.

## Reproduce

Restore the private T1 shard using its recorded archive SHA-256. Supply
the verified directory containing `learned.core`, the blind observations
and the T1 reference/positive/negative artifacts:

```sh
make check-training-t2 T2_T1_SHARD=/path/to/restored-t1 T2_OUT=/tmp/plumbline-t2
```

The gate checks all 41 T1 canonical artifact identities against the
committed manifest (not a caller-supplied reference), and the native
image digest against T1's qualification record. The existing Go
serializer revalidates the streams (768 positive, 256 negative) and
exports the admitted observations again. Reconstructed 512 blind
complete observations match T1 byte-for-byte.

```text
T1 admitted observations ──────── T1 persistent image
          │                                 │
 Haskell original memory            SBCL original memory
 re-ingests blind checkpoint         restored native objects
          │                                 │
          └──── opaque scheduled queries ────┘
                         │
                learned-operator traces
                         │
                after prediction:
           numeric-rule schedule + reference
             Haskell caStep / Lisp ca-step
                         │
                 exact cross-check
```

Haskell re-ingests the same verified blind observations through the
original `ingestTrace`. SBCL loads the actual native image with all
256 original memory objects and checks the 512 T1 restoration records
without loading the original engine source. The new adapter only
resolves opaque context handles, applies original `predictState` /
`predict-state`, requires SymbolicExact for every cell, and feeds its
own last prediction into the next step. It never receives numeric rule
identifiers, reference labels or the context map. Unknown context or
non-SymbolicExact provenance stops the evaluation.

Independent native reference adapters apply original `caStep` /
`ca-step` to numeric schedules. **All** five learned prediction traces
are complete before the runner constructs the numeric schedules or
generates expected outputs. This is program-level input separation,
not a malicious-learner OS isolation claim. No newly observed state is
ingested as training data during this lane.

## Transfer matrix

All rings use the original periodic boundary semantics. The training
rings were width 8. Long-horizon seeds are a single excitation and a
deterministic nonuniform texture; all widths in long, stress and cycle
lanes were absent from T1 evaluation. The width-five local lane is a
finite composition experiment, not width-transfer evidence.

| Lane | Cases | Matched steps | Matched cells |
|---|---:|---:|---:|
| All 256 rules; widths 23, 64, 127; two seeds; 32 generations | 1,536 | 49,152 | 3,506,176 |
| Eight structured rules; width 257; two seeds; 128 generations | 16 | 2,048 | 526,336 |
| All 65,536 ordered rule pairs; fixed width-23 seed | 65,536 | 131,072 | 3,014,656 |
| 100 selected pairs; all 32 radius-two neighborhoods | 3,200 | 6,400 | 32,000 |
| Three eight-rule schedules; widths 37, 73, 129; two seeds; 64 generations | 18 | 1,152 | 91,776 |
| **Total** | **70,306** | **189,824/189,824** | **7,170,944/7,170,944** |

Fresh-run canonical artifact parity: **41/41**. Training/holdout width overlap: 0. Every row is compared across four
independent execution paths: Haskell learned prediction, restored Lisp
learned prediction, Haskell direct reference, and freshly loaded Lisp
direct reference. The identity and order controls inspect the actual
matched trajectories, not a fabricated success flag.

### Composed operators

For local radius-one rules A and B, the two-step operation
`B(A(s))` depends only on a radius-two neighborhood of the original
ring, containing five bits. The finite local truth table has 32 entries.
No radius-two learner or new numerical CA engine was introduced.
For ten selected rules (0, 15, 30, 60, 90, 110, 150, 204, 240, 255),
apply each ordered pair of learned operators to all 32 five-cell
patterns and project the central output. The native direct reference
matches these 3,200 local outputs. Reconstruct an entire width-23
composed ring from each derived local table and compare to the two-step
predictions: **100/100 rings, 2,300/2,300 cells**.

Composition is order-sensitive. Across the 32,640 unordered pairs of
different rules, the fixed width-23 seed yields:

| Result | Count |
|---|---:|
| Reversed order changes the final ring | 31,020 |
| Same final ring on this seed only | 1,620 |
| Identity rule 204 controls, either order | 511/511 |
| Concrete Rule 30 / Rule 90 reverse-order witness | Preserved in private shard |

The 1,620 agreements are not universal commutativity claims. [T3 exact operator algebra](../t3/README.md) preserves these historical counts and separately qualifies all remaining candidate pairs, including a correction to the historical aggregate comparator. The
eight-rule schedules are supplied as opaque operator handles, so
this demonstrates composition and transfer of learned local rules,
not discovery of the schedule or a new mathematical abstraction.

## Evidence and performance

[Qualification](../../../../evidence/training/t2/qualification.tsv) ·
[Process timings](../../../../evidence/training/t2/process-timings.tsv) ·
[Platform](../../../../evidence/training/t2/platform.tsv) ·
[Source manifest](../../../../evidence/training/t2/sources.sha256) ·
[Replay hashes](../../../../evidence/training/t2/replay.sha256).

The existing C99 monotonic clock / wait4 measurement utility records
each whole fresh native process, including loading or reconstruction,
computation and writing the raw trace. Two independent complete runs
produce 40 process samples (5 lanes × 4 execution paths × 2 runs).
| Complete prediction workload | Run 1 wall time | Run 2 wall time | Observed cells/s (run 1 / run 2) | Peak RSS, KiB |
|---|---:|---:|---:|---:|
| Haskell reconstructed contexts | 6.765 s | 11.555 s | 1,059,970 / 620,608 | 7,848 |
| SBCL restored contexts | 2.274 s | 4.283 s | 3,152,820 / 1,674,160 | 77,904 |

The totals sum five prediction process times in each run, including
startup and output. Between-run variation is retained. These are
whole-process qualification measurements, not warm-kernel
microbenchmarks or language-general speed claims. The raw trace and
counterexample data, including the concrete noncommuting witness, are
retained privately outside Git and recoverable through the pinned
source/artifact manifests.

No private CAS or physics repository imported, no new learning
engine, no new production execution authority. General intelligence
and cross-domain transfer remain unestablished.
