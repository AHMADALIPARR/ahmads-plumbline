# AZ-004D — isolated derivative repairs

AGPL-3.0-only; derivative of the archived board-game engine, not a replacement
or linked Plumbline runtime. Original source and native negative evidence are
unchanged. A zero-fuzz patch is applied only to a fresh local copy after five
original Git blob checks, repeated after execution.

## Contract decisions

- Return the capture count calculated by the accepted move simulation.
- Reject every action after finalization and enumerate no legal moves.
- At two passes, MCTS scores the current board without deciding dead stones.
  Terminal search values are the sign of the current player's area margin,
  consistent with the documented [-1,1] evaluator range. This changes the
  original raw-margin terminal value explicitly. Real dead removal remains
  separate and is not adjudicated by search.
- No legal moves: direct uniform evaluator returns zero policy/value without
  division; terminal search bypasses the evaluator. A zero policy means no
  selectable action, not a distribution from which to sample.

## Replay

    sh derivative/replay.sh /tmp/az-derivative-first
    sh derivative/replay.sh /tmp/az-derivative-fresh
    cmp /tmp/az-derivative-first/opt.tsv /tmp/az-derivative-fresh/opt.tsv

From research/go-selfplay. Requires existing Git, patch, shell, C++17 compiler.
GCC 14.2.0, optimized and UBSan/float-divide checked builds, two independent
fresh output directories. Original basic board test passed in all four builds.
All qualification records matched the checked-in qualification.tsv byte for
byte (SHA-256 b6b76bbfe619bda75e197fc613e81424497cc964015919c6528ba581419cc0c0).
Map iteration order is toolchain-sensitive; no cross-library determinism claim.

## Separate evidence lanes

This lane repeats the separate 2x2 exact bitmask oracle (1,171 occurrences,
7,070 active action comparisons, 4,812 rejections, 536 captures). Each of 161
pending occurrences additionally tests all seven candidate actions before
and after empty finalization: 1,127 rejection checks per phase. All 156
ordinary/biased root policy checks pass. The 26 roots use four-ply area-sign
minimax at komi 0.5, 1,955 recursive reference nodes. Original matches per
budget 8/32/128 were 15/26 each in that experiment; derivative 23/26, 24/26,
26/26. No learned evaluator; horizon agreement is diagnostic, not solved Go.
The test also checks evaluator bypass at pending and finalized roots and
during a pass-reaching descendant search. No sanitizer failure observed in
these tested paths.

The existing native/ lane is a DIFFERENT original-source experiment: 1,409
occurrences, 13,472 action comparisons, 416 capture mismatches, 12 search
fixtures with three-ply area-margin reference, 17/36 optimal selections.
Its original negative witness and evidence remain intact. That larger
oracle has not been rerun against this derivative. Do not sum the counts or
claim those broader checks have passed here.

## Remaining boundary

No training-data admission, MATLAB execution, noise-path qualification,
arbitrary evaluator validation, general board-size proof, full dead-stone
adjudication, combined-work license approval or runtime integration.
The original self-play executable's fallback and truncation contracts have
not been repaired or rerun in this derivative gate. All results UNADMITTED.
