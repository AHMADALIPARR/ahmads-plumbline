# AZ-001 / AZ-004 — native board and bounded MCTS qualification

This is a standalone AGPL-3.0-only research test for the recovered **board game Go** engine, not a replacement interpreter, trained neural policy or Plumbline dispatcher. The original 21 source blobs and license remain unchanged. The test uses the original public C++17 GoBoard and MCTS interfaces; the independent bitmask implementation is a test oracle, not a runtime dependency. No MATLAB execution, private estate, maritime components, real-world control, ATS commitment or combined-work license approval is included.

## Replay

From `research/go-selfplay`, with GNU C++17, POSIX shell, Git and taskset already installed:

    AZ_CPU=0 sh native/replay.sh /tmp/az-first
    AZ_CPU=0 sh native/replay.sh /tmp/az-fresh
    cmp /tmp/az-first/canonical.sha256 /tmp/az-fresh/canonical.sha256

Use an allowed CPU and fresh directories; set CXX for another compatible compiler. CMake/CTest were unavailable in this environment. The shell builds the **same** original translation units listed in CMakeLists.txt directly, with no source normalization. The original test program and original 5×5 self-play executable run in separate fresh processes. Checked mode uses -O0 -g, libstdc++ assertions and UBSan; optimized mode uses -O2. A separate floating-divide sanitizer preserves a real negative witness.

## Independent finite oracle

The board reference uses unsigned bitmasks, flood-filled connected sets and liberties, and exact full position pairs in its history, not the original FNV-1a hash or original flood-fill algorithm. It independently determines captures, suicide, immediate ko, positional repetition, pass and half-point area margins. All legal path occurrences through five preceding plies of 2×2 boards and three preceding plies of 3×3 boards are audited, including every candidate action at each occurrence (so the last tested action is a further ply). A separate 4×4 ko fixture and bounded history search supply explicit repetition witnesses. The oracle freezes on two passes; original empty dead removal is exercised as a distinct step. The test compares valid next states, side to play, pass count, ko point, area margin, complete legal-action list and rejection reasons. Rejected actions are checked for unchanged visible state, and parent copies remain unchanged during child traversal.

| Observation per replay | Count |
|---|---:|
| Checked path occurrences | 1,409 |
| Candidate action comparisons | 13,472 |
| Accepted actions | 7,299 |
| Occupied / range / suicide rejections | 3,366 / 2,660 / 145 |
| Explicit ko / positional-superko controls | 1 / 1 |
| Dead-removal finalizations | 79 |
| Capturing actions with correct next board | 416 |

The positional-superko witness on a 2×2 board is the legal path 0,1,2,3,0,2 followed by rejected 0. The 4×4 ko path is 1,5,4,2,9,7,pass,10,6 followed by rejected 5. These are finite checks with no hash collision observed; original hash-only history is not an exact universal position identity proof.

## Exact horizon versus original selective search

For twelve fixed 2×2/3×3 positions and each of 8, 32 and 128 simulations, the unmodified MCTS receives the original uniform legal prior / zero-valued evaluator, no Dirichlet noise. The test separately enumerates **all** legal successors recursively to three plies, stops at two passes, scores the exact area margin at the cutoff in integer half-points, and computes negamax for every root action. This is optimal for the declared horizon and score, not solved Go or a proof of optimal play. MCTS retains its original variable simulation depths; node counts and evaluation counts, not equivalent depth or wall-clock budgets, are reported separately. At readout choose the lowest action index among equal positive maximum visit probabilities. The harness independently checks policy length, finite nonnegative entries, normalization with tolerance 1e-6 and zero mass on all independently illegal root actions. A second evaluator intentionally assigns higher weight to illegal actions; the original mask must still exclude them.

| Simulations | Exact-horizon optimum matched | Positive legal support (sum over roots) | Mean score gap (points) | Original evaluator calls |
|---:|---:|---:|---:|---:|
| 8 | 6/12 | 66/70 | 1.750 | 105 |
| 32 | 6/12 | 70/70 | 1.583 | 362 |
| 128 | 5/12 | 70/70 | 1.583 | 1,279 |

All 36 ordinary readouts are independently legal, and 36/36 hostile-prior readouts exclude illegal actions. Only 17/36 ordinary selections match the horizon-optimal action; increasing the search budget alone does not establish improved play. The observed original MCTS uses no learned network. The original unordered-map tie traversal is not specified across different standard libraries; canonical parity is scoped to the tested toolchain.

## Preserved original counterexamples

- All 416 capturing actions produced the correct next stones but `MoveResult.captured` returned zero. Do not use that field as admitted capture accounting.
- After two passes and empty dead removal, the original terminal board still accepts a further pass. The test does not treat that as legal under the independent terminal contract.
- Two passes enter dead-removal phase: original `is_terminal()` is false while `legal_moves()` is empty. The original MCTS produces an all-zero policy; a separate native floating-divide sanitizer reports division by zero in `random_evaluator` (exit 1). No zero policy is selected or admitted by this qualification.
- The original self-play executable reports aggregate outcomes and move counts, not a certified trace of every chosen action; its original fallback pass and move limit are unchanged.

AZ-001 native execution is qualified within the recorded scope. AZ-004 is **partial**: the bounded root-action mask and independent legality checks pass, but capture reporting and terminal/phase safety remain open. No fix to frozen source, command dispatch, generic hypergraph search, policy-value learning or MATLAB/C++ semantic parity is claimed. Any production adapter must fail closed on those conditions.

## Evidence and measurement

`evidence/` retains the canonical qualification TSV, original compile and run exit records, original raw console output, floating-divide negative diagnostic, platform, timing rows and fresh replay manifests. Timing is separate from canonical parity. The timed experiment uses five repetitions per fixture/method after one checked workload, pinned to CPU 0, with fresh MCTS objects and in-process calls. Timing excludes fixture construction and output formatting, includes search/exact computation and per-call allocations, and checks the returned result outside the timed interval. There are 240 timings per run (60 exact, 180 MCTS); measured durations are not throughput or a claim of equivalent search costs. No arbitrary-board optimum, learned strategy, biological claim or authority is implied.

GNU g++ 14.2.0, Intel Xeon Platinum 8573C, Linux x86-64, CPU 0; both complete fresh runs exited 0 and all five canonical artifact hashes matched. Illustrative matched fixture medians, in microseconds (five samples per cell, first and fresh runs shown separately):

| Fixture | Method / budget | First µs | Fresh µs |
|---|---|---:|---:|
| 2×2 empty | Exact three-ply, 95 nodes | 27.658 | 22.700 |
| 2×2 empty | MCTS 8 | 31.965 | 30.915 |
| 2×2 empty | MCTS 32 | 147.418 | 115.309 |
| 2×2 empty | MCTS 128 | 591.264 | 928.867 |
| 3×3 empty | Exact three-ply, 840 nodes | 376.751 | 324.581 |
| 3×3 empty | MCTS 8 | 139.647 | 126.590 |
| 3×3 empty | MCTS 32 | 311.991 | 347.154 |
| 3×3 empty | MCTS 128 | 2,281.258 | 2,356.241 |

For the empty 2×2 fixture the full finite reference is faster than all three MCTS budgets; for the empty 3×3 fixture the 8-simulation search is cheaper but not horizon-optimal. This is an actual selective-search cost/coverage tradeoff, not evidence of learned fitness. All 96 fixture/method/run medians are in [medians.tsv](evidence/medians.tsv); all 480 samples are retained with original timing variability.
