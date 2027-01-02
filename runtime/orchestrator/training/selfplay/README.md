# Qualified bounded self-play experience

Implementation by responsibility, not research-stage numbers:

| Path | Qualified capability |
|---|---|
| `generation/experience.cpp` | Bounded board-game trajectories using the repaired original C++ MCTS |
| `admission/verify.go` | Independent exact serialized replay with full position history |
| `admission/verify_test.go`, `admission/native/history.cpp` | Negative tests and history/terminal witnesses |
| `persistence/memory.lisp` | Existing episodic memory and native SBCL restoration with QA5 retrieval |

The original game source, checked patch, scope, source locks, replay scripts and
historical evidence stay in [`research/go-selfplay`](../../../../research/go-selfplay/README.md).
The old implementation paths are relative symlink aliases, not duplicate source.
The C++ and Go board-game components retain their standalone AGPL-only boundary;
they are not linked into the Lisp runtime. The Lisp adapter retains its original
license and consumes independently admitted data only. No claim of combined-work
license compatibility, general game strategy learning, authority or operational
control. The generation plan is still bounded, not a general-purpose corpus API.

```sh
make check-selfplay-generation SELFPLAY_OUT=/tmp/selfplay
make check-selfplay-admission SELFPLAY_RECORDS=/tmp/selfplay/opt-records.tsv SELFPLAY_ADMISSION_OUT=/tmp/selfplay-admit
make check-selfplay-persistence SELFPLAY_ADMISSION_DIR=/tmp/selfplay-admit SELFPLAY_PERSIST_OUT=/tmp/selfplay-persist
```

These targets deliberately invoke unchanged historical replay scripts: the exact
source paths, hashes, canonical data and independent evidence remain verifiable.
Raw trajectories, binary streams and images stay in the private evidence estate.
No new game engine, serializer, learner or authority registry.
