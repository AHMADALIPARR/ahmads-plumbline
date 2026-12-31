# Atomic cellular generations

The C99 orchestrator executes bounded table-dispatch tasks on immutable
generation snapshots. The truth tables are produced by the existing
Haskell `array/dex/validation/coverage/Coverage.hs` wolframRule and
`Liquid.GameOfLifeBinder.stepCell`; there is no second Rule 30, Rule 90
or Life rule implementation. C code computes only neighborhood indices,
uses the supplied table, and stages bytes in the existing bounded arena.

1. Certify decision entropy using the frustration count and fixed-point margin.
2. Partition a snapshot into disjoint cell blocks (up to 256 cells per task).
3. Schedule using the existing 32-agent population and capability gates.
4. Compute each table-dispatch block against the immutable snapshot.
5. Match the gathered candidate to the exact existing Haskell transition.
6. Sign the generation record, then publish the next snapshot.

The previous signed output hash binds the next input snapshot; stale inputs,
unknown entropy and reference mismatches do not commit. The reference
mismatch retains attempted task evidence and requires explicit recovery
before a new generation. Each signed generation records input/output SHA-256
and a configuration digest binding dimensions, truth table, generation,
frustration, margin, directed temperature and entropy certificate. Cell
capacity is 8192 with 32 workers; the total task budget in one controller
lifetime remains 256 (no task-ID recycling or allocator reset). There is
no persistence or arbitrary-size runtime claim.

The elementary automata use the existing periodic-ring convention; Life
uses the existing dead-border square convention. Native Dex replay
validates the actual CAReconcile, Life2D and Life512 fixtures. The generic
local all-rule replay invokes the existing Dex bitList on all 256 rules.
The independent exact Haskell Shadow transition is kept separate: its
canonical receipt is compared to an expected digest and appended as a
typed signed journal event, not sampled or interpreted as a cellular rule.
The native Haskell Shadow gate has its own 56 checks.

```sh
make check-entropy-generations ENTROPY_GENERATION_OUT=/tmp/entropy-run
```

C99 itself has no GHC, Dex, Python, network, file or external package
runtime dependency. The qualification driver runs the original backends
as separate processes and supplies verified finite fixtures. Production
linear authority, independent durable anchor and checkpoint restoration are
still separate obligations. No self-certified SEALED state is returned.
