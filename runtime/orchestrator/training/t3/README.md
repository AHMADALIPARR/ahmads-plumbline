# Bio-Symbolic T3 · exact cellular operator algebra

Pinned [T2A](../t2/README.md) baseline PR #34 at
`a31550caa275b73f0eeb08084b4584ed77fb4502`.
The original Lisp/Haskell episodic engines and T0–T2A computational
sources remain unchanged. The existing Go kernel gains a typed
operator-admission route alongside its original training route;
the original TRN_ codec, Go closure verifier and Omega route are
unchanged. No new learning engine or general CAS.

## Reproduce

Use the two verified private T1 and T2A archives. The gate checks
their recorded canonical artifacts and the native T1 core against
the pinned Git evidence, then restores the actual learned image.

```sh
make check-training-t3 T3_T1_SHARD=/path/to/t1 T3_T2_SHARD=/path/to/t2a T3_OUT=/tmp/t3
T3_BENCH_REPS=3 make check-training-t3 T3_T1_SHARD=/path/to/t1 T3_T2_SHARD=/path/to/t2a T3_OUT=/tmp/t3-timed
```

Use the same pinned GHC 8.10.7, SBCL 2.5.2 and Go 1.24.4.
Only aggregate evidence, code and hashes are public; raw signatures,
relationship shards, witness sets and private learned images stay
in the private archives. There is no private QLambda/CAS/physics
source import.

## Exact local qualification

Let `F_r` be the original binary radius-one rule r on a periodic
ring. For an ordered expression `(compose (eca A) (eca B))`, apply
B first, then A. Its central output depends only on the five-bit
neighborhood at radius two. Enumerating the 32 patterns gives a
complete Boolean signature with MSB-first binary pattern order.

Each native path evaluates 256 operators on the 32 complete
five-cell ring states (8,192 full-state transitions). The adapters
cache these complete state transitions **within one run** and
compose each inner output with its outer lookup. This yields
65,536 ordered signatures and 2,097,152 center evaluations,
without pretending that each lookup is a new native operator call.
Haskell re-ingests the verified T1 blind observations. SBCL uses
the real restored T1 memory objects. Both learned paths receive
only opaque context IDs, require SymbolicExact, and emit signatures
before receiving numeric rule identity. The native direct references
then independently build the same complete transition tables from
the original `caStep` and `ca-step` functions. All four signature
streams are byte identical.

```text
T1 learned memory ── native learned signatures ── predicted laws
                                │                    │
                 after prediction: numeric mapping  │
                                │                    │
                native direct-reference signatures  │
                                └── exact witnesses ─┘
                                          │
                             existing Go OPR_ admission
                              │                       │
                   qualified true/false        candidate mismatch
                              │                (negative stream)
                    canonical representative
                              │
                       native QA5 inference
```

Equality on all 32 patterns means equality of local radius-two
functions and hence equality of these composed operators on
arbitrary finite periodic binary rings (smaller rings merely repeat
positions in the pattern). A differing pattern is already a
counterexample on a five-cell periodic ring. This is exhaustive
finite-domain qualification with a locality argument, not new
Lean/Coq proof credit or a claim about nonperiodic implementations.

## T3A · commutativity

| Classification | Count |
|---|---:|
| Ordered signatures | 65,536/65,536 |
| Exact radius-two center evaluations | 2,097,152/2,097,152 |
| Distinct unordered operator pairs | 32,640/32,640 |
| Genuinely commuting | **1,164** |
| Noncommuting, local witnesses | **31,476** |
| Original T2A noncommuting witnesses retained | 31,020/31,020 |
| Remaining candidates qualified as commuting | 1,164/1,620 |
| Remaining candidates refuted | 456/1,620 |

The direct signature table reconstructs all 65,536 original T2A
width-23 final rings bit-for-bit. The historical T2A aggregate
compared field-derived bitstrings using AWK's numeric-string
comparison. At 23 decimal digits this hid 31 differences on that
seed; its native raw prediction and reference traces were always
byte-identical. T3 reproduces the historical partition for provenance
and separately uses **literal string** comparison (prefixing a
nonnumeric character) to obtain 31,051 exact seed differences.
All 31,020 original witnesses remain valid. The extra 31 are among
the 456 newly refuted candidates; the other 425 require the remaining
radius-two neighborhood tests. No original T2A evidence is rewritten.
The exact local count is 31,476 noncommuting, not 31,051.

## T3B · algebraic identities

| Qualified property | Observed |
|---|---:|
| Identity | 1 (rule 204) |
| Constant | 2 (0, 255) |
| Idempotent | 13 |
| Involutions | 2 (51, 204) |
| Two-sided inverse pairs within the ECA domain, including self | 4 |
| Left absorption, `A ∘ B = A` | 872 ordered pairs |
| Right absorption, `A ∘ B = B` | 818 ordered pairs |
| Distinct composition equivalence classes | 22,426 |
| Non-singleton classes | 22,426 |
| Largest equivalence class | 818 compositions |
| Deterministic pairwise commuting partition | 207 families, 24 non-singleton, largest 6 |
| Power sequences closed in radius one | 18 |
| Powers with a first exit from radius one | 238 |

Idempotent rules: 0, 4, 12, 68, 76, 200, 204, 205, 207, 221, 223,
236, 255. Two-sided inverse pairs: (15,85), (51,51), (170,240),
(204,204). The inverse classification is restricted to a partner
in the radius-one ECA domain; absence of such a partner is not an
assertion about arbitrary-radius inverse functions.

65,536 ordered representations minus 22,426 exact classes leave 43,110 redundant representations (65.78% catalog-equivalence reduction). This is not a measured reduction in storage or execution time. A class is an exact 32-bit signature, not a guessed commutative
family. The deterministic family partition adds a rule only when
it commutes with every member; all pairs are rechecked. It is not
a maximal-clique search. For power closure, iterate the exact
`F ∘ current` signature while it matches one of the 256 lifted
radius-one signatures, until a repeated operator establishes a
finite cycle or a first exit is reached. A separate audit verifies
the 256 recurrence records, all 256 partition members and the
65,536 canonical representatives. No claim is made that a first
exit prevents a later return to the radius-one domain.

## T3C · licensed CAS interface

Use the existing PUEIR canonical S-expression parser and Go
serializer. The qualified exported record fields are
`expression, TRUE|FALSE, witness, record_digest` (tab-delimited).
A qualified FALSE relationship is a mathematically false proposition
with a verified local witness, **not** a failed admission.
The new OPR_ typed frame uses the existing training policy anchor,
source/reference SHA-256 binding, standard CRC32/SHA-256 trailer,
canonical ordering and strict readback. It is distinct from TRN_,
so original cellular records are not reinterpreted.

| Concept | Canonical representation / qualified lookup |
|---|---|
| Compose(A,B) | `(compose (eca A) (eca B))`, outer first |
| Equivalent(A,B) | compare independently qualified signatures/representatives |
| Commutes(A,B) | `(commutes (eca A) (eca B))`, canonical unordered lookup |
| Idempotent(A), Involution(A), Identity(A) | corresponding lower-case unary predicate on `(eca A)` |
| Counterexample(A,B) | witness of a qualified FALSE commutativity fact; execute both orders on the five-cell ring |

The gate releases the private `canonical-map.tsv` only **after**
all 65,536 equivalence relationships pass Go admission against the
independent reference. Choose the numeric lexicographically first
qualified ordered composition in each signature class. This does
not imply sorting operands. Noncommuting order is preserved.
The interface is a bounded ECA radius-two contract, not a replacement
CAS. A licensed frontend can consume these exact records after
independent authorization and validation; source access is separate.

## T3D · relationship inference

The complete independently audited corpus has 263,168 relationships:
68,412 TRUE and 194,756 FALSE. All pass the Go operator admission gate
in bounded shards. One altered claim is retained in a separate
negative stream; duplicate, malformed and unqualified controls are
rejected, and a changed policy anchor fails closed.

The existing native inhibition/QA5 closure and its unmodified base-only
Haskell reference ingest 16 selected admitted commutativity facts
(8 true, 8 false). The reverse direction is withheld. An explicit
symmetry rule derives reverse relationships; expected reverse labels
are materialized only after prediction and independently joined to
the exhaustive direct-reference table. Results: 16/16 reverse
predictions, 1/1 unsupported abstention and 2/2 quarantined hypotheses,
with no authoritative contamination. The learned truth table, derived
composition, admitted relationship, speculative hypothesis and
unsupported query remain distinct. This is bounded symbolic deduction
under a supplied symmetry law, not autonomous discovery of mathematical
laws or cross-domain transfer.

## Native evidence

[Qualification](../../../../evidence/training/t3/qualification.tsv) ·
[Cold timings](../../../../evidence/training/t3/cold-timings.tsv) ·
[Warm timings](../../../../evidence/training/t3/warm-timings.tsv) ·
[Go warm samples](../../../../evidence/training/t3/go-warm.log) ·
[Platform](../../../../evidence/training/t3/benchmark-platform.tsv) ·
[Sources](../../../../evidence/training/t3/sources.sha256) ·
[Replay hashes](../../../../evidence/training/t3/replay.sha256).

Cold samples use the existing C99 monotonic wall-clock / wait4 utility
and include fresh startup, output and validation. Warm native
signature samples use repeated workloads in the loaded process,
with full-stream byte comparison; Haskell reconstructs blind contexts
each iteration. Warm Go admission uses an actual qualified 8,192-row
shard and exact stream comparison outside the timed iteration.
These are workload-specific measurements, not a general speed claim.

Fresh independent run: 414/414 canonical artifacts byte-identical. T0 original replay 2,147/2,147 native rows and 765/765 predictions, original episodic 2,048/2,048, Go tests/vet exit 0. The old TRN_ implementation is byte-identical; only the six-line CLI dispatch was extended. Historical hashes are retained at their pinned revisions.

No production authority, private estate import, new neural weights,
or automatic merge.
