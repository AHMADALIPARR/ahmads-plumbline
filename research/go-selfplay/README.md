# GO-SELFPLAY-001 — independent game-research source recovery

Upstream: https://github.com/AHMADALIPARR/sea_hunter_research/tree/2aebb4d66aad1f4aa0d8ae1925408a8ab353428b

Scope: C++17 board-game Go rules, MCTS and self-play, MATLAB board and
policy/value research. These are not Go-language sources. No maritime
autonomy, navigation, sensor or tracking components are imported.

## Source integrity and licensing

See source.tsv for the pinned upstream blobs. The upstream AGPL-3.0-only
LICENSE and original notices are retained under original/. This archive
is an independent aggregate; the Plumbline root license's additional
restrictions do not apply to these archived files. No relicensing, linking,
or embedding into the runtime is performed. Review license compatibility
before producing any combined derivative work.

## Research use

C++ GoBoard separates board legality from MCTS; the self-play executable
uses uniform priors and zero-value evaluation. MATLAB includes a board
class, features, MLP policy/value inference, manual-gradient training,
MCTS and trajectory collection. The separate Transformer file is a
reference core, not a complete trained engine.

Candidate BIO-AGENT-001 experiments: finite Go boards as synthetic search
benchmarks; compare fixed-budget MCTS with exhaustive bounded frontier
exploration; keep rewrite legality separate from heuristic ranking.
Record seed, legal actions, search budget, outcomes and truncated runs.
Do not replace the multiway engine with MCTS. Any future learned policy
is optional and separate from fundamental rewrite semantics.

## Replay commands (not executed)

From this directory:

    cmake -S original/cpp -B /tmp/go-selfplay-build -DCMAKE_BUILD_TYPE=Debug
    cmake --build /tmp/go-selfplay-build
    ctest --test-dir /tmp/go-selfplay-build --output-on-failure
    /tmp/go-selfplay-build/az_selfplay 5 30 3

MATLAB R2023b+ is upstream's stated requirement. The original golden test
is explicitly partial and refers to helpers absent from this snapshot.
C++ uses positional-superko history; MATLAB Board documents simple ko.
They are not qualified as semantically identical. MATLAB Board is a
handle class; independent search states/history need aliasing tests.
Preserve originals and record replay results before changes.

Status: source recovery only. No native replay, training, cross-language
parity or runtime integration claimed. No private CAS or Monarch code,
root build changes, new CI workflows, runtime dependencies or admission.

## Native follow-up (AZ-001 / AZ-004)

The independent [native qualification](native/README.md) compiles and runs the
original C++ board tests and self-play executable, then compares bounded board
transitions and MCTS root-action readout to an exact finite test oracle.
The archived source and license remain unchanged. Root legality passes within
the tested domain, but original capture accounting, terminal pass handling and
dead-removal MCTS behavior retain explicit negative evidence. MATLAB execution
and combined-work license review remain pending.
