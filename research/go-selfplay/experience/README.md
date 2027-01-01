# AZ-005 — synthetic self-play experience qualification

Pinned parent: 8a1b25e81844a6f819b04ba1f3e48a54f70e117f. AGPL-3.0-only independent board-game research.
The original C++ and AZ-004D patch are unchanged. No MATLAB, learned weights,
private CAS, Monarch, operational control, or combined-work license approval.
All results UNADMITTED.

## Bounded generation and reference

Generate 36 games across widths 2 and 3, search budgets 8, 32, 128,
komi 0 and 0.5, and seeds 7, 42, 97. Caps are 64 and 128 plies.
Two deliberately one-ply capped controls use seed 11. Uniform-prior
zero-value MCTS; no Dirichlet noise. Exact integer visit counts are
recovered from the returned normalized policy (power-of-two budgets);
require exact normalization and replayable unbiased MT19937 sampling.
There is no fallback pass. Two consecutive passes end the game; empty
dead-stone adjudication preserves the current stones and scores area.
A move cap is NOT a terminal outcome. Store no value label for truncation.

The separately implemented bitmask board replay verifies every generated
trajectory in memory using exact full-position history, not FNV hashes.
It checks pre-state, side, ko, pass count, legal mask, visits/support,
seeded action selection, next board, captures, completion, exact score
and player-perspective labels. The seed selection routine is shared.
It does not independently reconstruct the MCTS tree or prove its visits,
nor parse arbitrary external TSV. Nine deliberately corrupted in-memory
records are rejected: invalid value, visit sum, successor, side, missing
last step, action, final score, fabricated truncated label and completion.
The bounded corpus does not replace the larger original exhaustive oracle
or establish its derivative parity.

## Local replay

From research/go-selfplay:

    sh experience/replay.sh /tmp/az005-first
    sh experience/replay.sh /tmp/az005-fresh
    cmp /tmp/az005-first/canonical.sha256 /tmp/az005-fresh/canonical.sha256

Actual GCC 14.2.0 Linux x86-64 executions: two successful clean runs
(optimized, UBSan + float-divide-by-zero checked, and fresh optimized
process in each). All four canonical hashes matched. A separate second
attempt was interrupted by the tool timeout and is not credited; the
replacement run completed. No sanitizer failure in the successful runs.
Four original C++ blobs and the derivative patch hash matched before and
after. The first compilation rejected an unused helper under -Werror;
it was removed before the successful runs. See summary.tsv and
canonical.sha256 for actual aggregate evidence.

The local TSV includes game ID, width, komi in half-points, budget, limit,
seed, ply, pre-state, side, passes, ko, legal mask, visit counts, action,
captures, post-state, completion status, score2, and perspective z.
Board order is row-major B/W/dot, pass index N*N; side +1 black/-1 white.
Completed rows have z = side * sign(final score2); truncated rows
have NA score2 and NA z. A game is the ordered history, not just a board.
The shell splits completed versus truncated rows and checks exact counts.
Raw trajectories and generated binaries are local only. The pinned digest
is toolchain-scoped; unordered-map tie order can change across libraries.

## Results and remaining gate

36 completed games; 2 truncated. 335 complete rows and 2 quarantined
rows. 337 independently checked transition records, 98 captured stones,
92 passes. Black wins 16, white wins 19, draws 1. All nine in-memory
negative controls rejected. These are synthetic workload observations,
not playing-strength estimates or biological evidence.

No PUEIR/Go training-admission adapter, arbitrary file verifier, persisted
Lisp experience, held-out learning split, MATLAB training, ATS lease,
World Tick, or production authority. The complete file is a candidate
corpus only. Next: independent serialized-record validation and a
source/plan-bound admission contract; preserve the original negative lane.
