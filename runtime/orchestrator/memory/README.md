# Episodic memory engine

Original user-supplied ANSI Common Lisp and base-only Haskell sources,
preserved byte for byte. No modification to their inference semantics.

| Capability | Native entry points |
|---|---|
| Observe committed elementary CA transitions | ingest-episode / ingestEpisode |
| Recover an observed local rule | induce-rule / induceRule |
| Detect contradictions | rule-conflicts / ruleConflicts |
| Exact integer Hebbian weights and HD memory | hebbian-weights / hebbianWeights |
| Ranked episodic recall | recall-top-k / recallTopK |
| Per-cell predicted bits and provenance | predict-state / predictState |

Run `make check-episodic-memory` with the restored GHC and SBCL
toolchains. The separate parity drivers enumerate all 256 elementary
rules and all eight binary width-three rings, induce the rule from
complete observations, verify prediction and compare 2,048 exact
prediction/weight/superposition/confidence/recall records. These are
finite synthetic replays, not live execution or proof credit.

This is the L1 episodic-memory component for the orchestrator. Feed
only committed, verified transitions into memory. Validate binary
values, matching nonempty widths, rule and tick ranges, and resource
bounds at the runtime boundary; the supplied engines assume these
input invariants. Their internal CA step is retained for the original
demonstration and independent reference, not a replacement for C99/Dex
execution.

Preserve the symbolic-exact / episode-replay / neuro-Hebbian / prior-zero
provenance distinction. A prediction is a candidate, not permission
to execute or evidence of an admitted generation. In particular, a
prior-zero or Hebbian fallback is not a verified rule.

Include the live episodic engine state in the authenticated Lisp world
image before a World Tick commit. Haskell supplies independent replay;
the existing deed/ATS lease registry and WORM publication remain
authoritative. The engines do not implement those bindings or the
frontend Tauri commands by themselves. No additional interpreter,
agent-name allowlist, persistence registry, or Python runtime.

Native parity is pending until the gate is executed in the restored
toolchain environment.
