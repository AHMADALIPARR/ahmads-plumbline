# AZ-005B — serialized self-play qualification and admission

Standalone AGPL-3.0-only board-game experiment. Baseline AZ-005A at
`d53331565ea46d1c248a61d3d5820910b1228dce`. Original C++, repair patch,
AZ-005A source and existing Go PUEIR code remain byte-identical. No
combined-work license assertion, neural network, private estate import,
authority integration or physical control.

## Independent serialized replay

`verify.go` parses a bounded canonical TSV, enforces the fixed 38-game
plan and 337 rows, and reconstructs each position from the full ordered
move prefix using array breadth-first flood fill and exact full-position
superko. Independently check move legality, capture count, board state,
side, pass count, ko, area score in half-points and value perspective.
Validate nonnegative integral visit counts, legal support, exact budget,
and selected action by an independent MT19937 implementation. Every
complete trajectory must reach two passes; truncated games must reach the
cap without a terminal score or value label. No fallback move.

After semantic verification, require the AZ-005A canonical SHA-256 of
its raw corpus. A coherently modified visit distribution can satisfy
legality, budget and sampling without matching the actual observed
search, so the digest is necessary to reject it. This is scoped to the
pinned source and experiment; it does not prove MCTS node statistics or
optimality for arbitrary policy data. The unit tests exercise the
semantic validator without the digest to avoid counting hash rejection
as independent semantic replay; the production CLI always checks both.

The two histories `[0,1,2,4,3,1]` and `[4,1]` on 2x2 (4 = pass) have
identical stones, mover, ko and pass count, but legal masks respectively
`[0,0,1,1,1]` and `[1,0,1,1,1]`. The original repaired native board and
independent Go model both verify this. One pass at the cap is distinct
from two passes at the cap. On an empty board with 0.5 komi, the two-pass
terminal score is -1 half-point and labels are -1 and +1 from the
respective pre-action movers; a one-pass truncation has no target.

## Existing Go serializer

Use the original `--tensor-admit` and `--tensor-check` interface with
`SYMBOLIC_TRANSFER`, exact INT vectors and locally constructed source and
reference policy manifests. No new serializer. Each input vector is
`game,width,komi2,budget,limit,seed,ply,action,prefix_length`, followed by
the full prefix and observed root visits. Each independently replayed
output vector is `side,passes,ko,captures,final_score2,z`, followed by
pre-board, legal mask and post-board. Board codes are +1 black, -1 white,
0 empty. Game/ply signature plus the pinned corpus/source and reference
hashes distinguish different histories; observations are not deduplicated
by board bytes. Final value is an offline trajectory outcome, not a
function of the prefix alone. The input visits are source-bound observed
metadata, not independent proof of search quality. The admitted facts are
bounded deterministic replay observations, not a universal game engine
verification.

335 completed rows survive native serialization and readback. Two
truncated rows remain quarantined with NA score and label and never enter
positive memory. One deliberately false numeric output is passed to the
existing separate counterexample stream, explicitly marked synthetic.
The corrupted positive binary is rejected on readback. The local policy
anchor binds the run's source and reference manifests; it is not an ATS
lease or an externally signed trust root. No SBCL ingestion, training,
World Tick commitment or G7 seal. Raw corpus and binary streams are not
committed.

## Reproduction

From `research/go-selfplay` with GCC 14.2.0 and Go 1.24.4, standard library
only (set `GO` if not on PATH):

```sh
sh experience/replay.sh /tmp/az005a-first
sh experience/replay.sh /tmp/az005a-fresh
sh experience/admission/replay.sh /tmp/az005a-first/opt-records.tsv /tmp/az005b-first
sh experience/admission/replay.sh /tmp/az005a-fresh/opt-records.tsv /tmp/az005b-fresh
cmp /tmp/az005b-first/canonical.sha256 /tmp/az005b-fresh/canonical.sha256
cmp experience/admission/canonical.sha256 /tmp/az005b-first/canonical.sha256
```

Actual results: two fresh native AZ-005A executions matched all 4 source
artifact hashes. Two separate AZ-005B sessions matched all 16 canonical
hashes, including verified positive and counterexample streams. Both
native history/terminal witnesses matched under optimized and checked
(UBSan and float-divide-by-zero) execution. Both runs passed the standalone
Go tests/vet and original PUEIR Go tests/vet. All 22 semantic rejection
cases, the separate coherent policy digest rejection and binary corruption
control passed. One early script run stopped because a C++ fixture shared
a Go package directory; it was moved into `native/` and that failed run
is not credited. See `qualification.tsv` and `canonical.sha256`.
