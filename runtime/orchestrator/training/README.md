# Bio-Symbolic training · T0

The existing native Lisp and Haskell episodic engines generate independent
elementary cellular automaton transitions from a bounded deterministic plan.
The active PUEIR kernel Go serializer qualifies those observations, then the
existing episodic engines learn from the admitted records.

```text
plan (rule, initial ring, steps)
      │
      ├── Lisp ca-trace  ── candidate observation
      └── Haskell caTrace ── pinned expected observation
                              │
                 PUEIR Go admission / TRN_ v1
                ┌─────────────┴─────────────┐
                │                           │
             equal                    mismatch
             positive.bin             counterexamples.bin
                │                           │
        checked TSV export           checked negative export
                │                    (never positive training)
           3 induction seeds
                │
      independent Lisp/Haskell memory
                │
       765 predictions, then fresh
       independent held-out references
```

## Reproduce

Use the existing offline toolchains, no added dependencies:

```sh
make check-training-admission TRAINING_OUT=/tmp/training-first
TRAINING_BENCHMARK_REPS=10 make check-training-admission TRAINING_OUT=/tmp/training-timed
```

Set `GHC`, `SBCL`, `OMEGA_GO` if not on PATH. The benchmark uses the
existing Linux C99 `frontend/benchmark/measure.c` for monotonic wall time
and child peak RSS. Outputs are private local files in a **new** directory.
No trained weights, private sources or raw corpus are committed.

For another deterministic shard:

```sh
printf '110\t0000000000000001000000000000000\t20\n42\t1010101010101010101010101010101\t12\n' > /tmp/training-plan.tsv
make check-training-admission TRAINING_OUT=/tmp/training-custom TRAINING_PLAN=/tmp/training-plan.tsv
```

The plan is LF-terminated TSV: decimal rule 0–255, nonempty binary ring
seed, positive generation count. The default includes all 2,048
rule/three-cell-input pairs, three induction seeds and six 16-generation
trajectories. Custom plans append the three fixed induction seeds.
Limits: 8,192 cells/ring, 10,000 generations/run, 16,377 transition rows
(including appended seeds), 1,000,000 cell observations per checked plan.
Plans containing the fixed width-eight holdout keys for Rules 30/90/110
are refused by the separation test. These are bounded reference workloads;
large datasets require independently qualified shards, not unbounded RAM.
The Go reader caps files at 64 MiB and rows at 16,384 per shard.

## Go admission contract

The existing kernel executable adds `--training-admit`,
`--training-check`, `--training-export`, and
`--training-export-negative`. The original QIP wire formats, Go closure
verifier and Omega trace route are retained.

The trusted local invoker supplies policy bytes and their independently
selected SHA-256 anchor, source-manifest bytes, and expected reference TSV.
The checked runner first verifies both frozen engine sources, runs BOTH
native engines, requires exact candidate/reference parity, and constructs
the policy binding the observed source and reference digests. The candidate
stream cannot choose expected values, verification status or policy.
The policy is fixed to `OPAQUE_INTERNAL_RESEARCH`; an externally supplied
license label cannot grant rights. A digest is not a signature, deed,
ATS capability, or proof of actual source execution. A production invoker
must independently authorize the policy, verify source manifests against
real artifacts and anchor the full output shard digest outside the candidate.

Candidate TSV has six fields: source SHA-256, license class, decimal rule,
initial bitstring, observed bitstring, origin (`NATIVE_CANDIDATE` or
`SYNTHETIC_CONTROL`). The reference has rule, initial and expected bitstring.
Go rejects unrecognized or malformed data, unauthorized source/license and
unqualified keys. Conflicting reference rows or a changed policy/reference
fail the whole batch. Exact record duplicates within a shard are collapsed;
distinct negative observations are preserved, not credited as positive.
A synthetic control matching the reference is unqualified; a mismatch
becomes a negative example against the pinned reference only, not a claim
of a runtime defect.

The exported TSV fields are in this exact order (no header):

| Field | Canonical content |
|---|---|
| SOURCE_DIGEST | SHA-256 of source/plan manifest |
| COMPUTATIONAL_DOMAIN | ECA_RING |
| CANONICAL_EXPRESSION | PUEIR S-expression `(eca-step rule)` |
| INITIAL_STATE | binary ring |
| TRANSITION_RULE | canonical decimal rule |
| RESULT_STATE | observed bitstring |
| EXPECTED_RESULT | pinned native reference bitstring |
| VERIFICATION_STATUS | REFERENCE_EQUAL or REFERENCE_MISMATCH |
| PROVENANCE | candidate/controlled origin, reference digest, policy digest |
| LICENSE_CLASS | OPAQUE_INTERNAL_RESEARCH |
| RECORD_DIGEST | SHA-256 of canonical frame body |

Binary stream: repeated big-endian uint32 frame length followed by frame.
Frame body: `TRN_` uint32 magic, uint16 version 1, 32-byte source digest,
uint16-length domain and canonical-expression fields, uint16 width, packed
initial bits, uint8 rule, packed result and expected bits, uint8 status
(1 equal, 2 mismatch), uint8 origin (1 native candidate, 2 synthetic control),
uint16-length provenance field, 32-byte reference digest, 32-byte policy digest,
uint16-length license. States share width; bits are MSB first, unused low
bits must be zero. Trailer follows the existing PUEIR V2 convention:
CRC32-IEEE then 32-byte SHA-256 of the entire body. Frames are sorted by
record digest; decoding rejects noncanonical padding, malformed lengths,
truncation, trailing body bytes, duplicates, wrong stream class and any
expected value differing from the pinned reference. Export checks both
streams before releasing rows. Whole-shard completeness requires an
independently retained stream digest; this is not a crash-atomic WORM seal.
Across different source/plan policies the same mathematical transition can
have different provenance and digest; global cross-shard dedup is not yet
established.

## Learning and controls

Only three admitted observed seed transitions (one per rule; seed 00010111
covers all eight neighborhoods on the ring) are exported into the learner
input as rule partition identifier, initial state and observed state.
All other fields, including expected labels, are excluded. The native
engines start empty; each calls the original `ingestEpisode` /
`ingest-episode`, rule induction and `predictState` / `predict-state`.
No held-out examples or reference labels are loaded during prediction;
each predicts the remaining 255 eight-cell states per rule. Fresh separate
native generators compute expected labels **after** predictions, which are
checked on distinct keys. Neither held-out set nor derived expected labels
are passed to episodic memory.

| Control | Actual native result |
|---|---:|
| Lisp/Haskell input transitions | 2,147/2,147 |
| Cell observations | 7,800 |
| Unique admitted positives | 2,146 |
| Controlled negative stream | 1 explicit synthetic mismatch |
| Whole admitted-shard/holdout key overlap | 0 |
| Induced rules | 30, 90, 110 |
| Held-out predictions | 765/765 |
| Held-out cell accuracy | 6,120/6,120 |
| Exact-state replay baseline coverage | 0/765 (abstain on unseen state) |
| Known-rule truth-table reference | 765/765 |
| Fresh-run byte-identical artifacts | 11/11 |
| Original memory gate | 2,048/2,048 |

The finite alphabet has eight local neighborhoods; complete support from
one de Bruijn seed explains rule induction. The labeled rule is a partition
identifier, not used as an input to induction. No claim of neural training,
cross-domain transfer, general intelligence or learning on real physics data.

## Recorded native performance

[Qualification](../../../evidence/training/qualification.tsv) ·
[Benchmark samples](../../../evidence/training/benchmark-samples.tsv) ·
[Summary](../../../evidence/training/benchmark-summary.tsv) ·
[Platform](../../../evidence/training/benchmark-platform.tsv) ·
[Replay artifact hashes](../../../evidence/training/replay.sha256).

90 validated timings (10 fresh processes per workload, pinned CPU 0;
warm OS cache). Native Go admission includes parsing, checksums, sorting,
deduplication, binary serialization, reread validation and file writes.
Lisp includes loading original definitions; Haskell includes process
startup. Prediction timing includes induction. The known-rule baseline
gets the correct rule directly. These are measured small-shard wall times,
not steady-state petabyte generation or neural accelerator benchmarks.
No storage compression assumptions or throughput extrapolations.

[T1 exhaustive rule acquisition](t1/README.md) now qualifies all 256 rules,
novel widths, incomplete and contradictory support. Remaining research:
expanded width and disturbance domains; two-dimensional automata; licensed resonance,
CAS and physics records; cross-domain generalization; persistent learned
agent recovery. The private CAS, Monarch, QLAM and proprietary datasets
are not imported. The authorized operator must establish their source,
license and verification policies before extending domain admission.

[T4B native array and circuit transfer](t4b/README.md) extends the
existing admission path with typed finite array/circuit observations
and blinded cross-domain hypotheses. The experiment retains negative
evidence and restores independently verified learned facts in SBCL.
The licensed private CAS and physical quantum execution remain outside
this bounded research lane.

- [STA-001 — symbolic time algebra](sta001/README.md): exact temporal
  operator powers, orbit reduction, independently admitted reasoning and
  persistent world restoration; separate from committed World Ticks.

- [STA-002 — polynomial temporal reduction](sta002/README.md): native
  encoded-exponent scaling, exact operator powers and independently
  qualified temporal applicability; no World Tick jump authorization.

### STA-003: adaptive temporal optimization

[Exact Mersenne reduction and measured strategy selection](sta003/README.md)
separate mathematical equivalence from backend-specific observed cost.

### STA-003 cross-backend fitness

[Fortran polynomial, JVM BigInteger and native Dex timing](sta003-cross/README.md)
qualifies independent representations and separates in-process cost from
fresh compiler/process cost.
