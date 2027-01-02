# Objective selection — bounded cellular mathematical work

Upstream: [SNAPKITTYWEST/automated-operator](https://github.com/SNAPKITTYWEST/automated-operator/tree/356e87acef0b59bbc159f8464883540a09e90c51), pinned `356e87acef0b59bbc159f8464883540a09e90c51`. Copyright attribution and license declarations remain the original upstream terms; Ahmad authorized this derivative and agent use in writing. `source-lock.tsv` binds all 26 original file blobs by Git identity and SHA-256. Original sources remain in their own repository, unmodified. No external infrastructure operation, sovereign node activation or key fabrication.

This upstream automaton ranks mathematical objectives (not an elementary
spatial cellular automaton). Use it above the existing Lisp/Haskell periodic
cellular kernels: deterministic bounded candidates → independent native
execution and PUEIR admission → admissible-set fitness → selected local
observations → original episodic memory and QA5 retrieval. No replacement CA,
serializer, learner, proof checker or authority registry. Goal selection is
confined to the declared finite `ECA_RING` fixture; there is no network,
external tool execution, arbitrary objective dispatch, or World Tick mechanism.
The quantum Shadow path remains separate until a typed independently verified
connection exists.

## Native derivative and explicit source repairs

`compiler/pueir/kernel/go/objective_operator.go` implements a bounded
mathematical-admission ranking projection of the original state/score loop.
`objective_operator_cli.go` uses existing training policy, exact reference,
positive/negative frame decoder and stream verifier. The only preexisting Go
file change is an additive dispatch in `verify.go`.

| Historical source behavior | Scoped derivative |
|---|---|
| Pseudorandom target/constraint/metric hashes | Actual deterministic list of CA rule and initial-state expressions; descriptor hashes computed from those expressions |
| `verifiable_metric` always true; prefix treated as compliance | Only independently verified positive PUEIR transition records may rank; digest or prefix cannot authorize state commitment |
| Floating input estimate can allow NaN; post-result budget `0.20 - H(history)` can become negative | Exact integer budget units in `[0,200000]` (1/5 in millionths); explicit debit, bounded refill 10000 only when no candidate is eligible; cost is a declared computational proxy, not measured Shannon entropy |
| Pending objective can be replaced; result/proof bytes accepted blindly | One pending objective; completion must match selected key and already validated native evidence frame digest; mismatched/stale/repeated result rejected |
| Bounded vector insertion failure ignored | At most 32 candidates/epoch, reject duplicate candidates; max 256 completed history entries, fail closed when full |
| Novelty uses matching positions of first 8 bytes in each of 3 descriptors | Same finite score heuristic over actual SHA-256 descriptor bytes, not a semantic equivalence claim |
| Default score weights `(0.4,0.2,0.2,0.2)` | Exact rational `(2/5,1/5,1/5,1/5)`, original ordered last-maximum tie convention; tightness and cost/complexity proxies cancel under equal weights, so no learned advantage is inferred |
| Historical claimed entropy, progress, proof and simulation results | New independent gate only; no historical execution/proof credit claimed |

The history Shannon entropy and original pseudo-RNG are not silently relabeled
as verified implementations. The exact budget contract is intentionally a
repair, not bit-equivalence to the original f32 behavior. Lean, Circom,
Rapidsnark, Q#, OpenQASM, FFI, Solidity and node-key operations remain original
upstream specifications/source obligations, not new dependencies. Original
Lean predicate `VerifiableMetric=True` and prefix/full-key distinctions need
separate proof review. No proof credit, signatures, deployment, or real
operation is manufactured.

## Qualification and connected native data

Produce a frozen 64-epoch plan, 32 candidates per epoch, width 16. Deliberately
withhold one candidate per epoch from native evidence. Run the existing T1
Lisp and Haskell generator against the remaining 1,984 plans and require
byte-identical transitions. Supply one altered candidate as a separate
synthetic counterexample. Use the existing Go training serializer and both
stream checks. Bind the candidate plan to the independent source manifest and
trusted anchor; an altered rehashed plan cannot enter the anchored policy.
The selector considers the 2,048 candidate descriptors, excluding unqualified,
previously selected or unaffordable records before ranking. Its state is purely
local, never a sovereign capability registry.

The independent base-only Haskell reference calculates descriptor hashes via
the existing SHA-256 implementation, exact rational fitness and budget from the
separately generated reference rows. Compare every selected identity,
score/eligibility/budget/abstention ledger row. Pass only the selected Go
observations and their actual frame digests to the original cellular episodic
engine; re-evaluate and recall all selected transitions. QA5 seeds are
qualified local observation IDs, not an `AUTHORIZED` fact. The actual native
SBCL core is saved and restored in a fresh process, reproducing the selected
records and QA5 retrieval. No policy weights or new generalized learning claim.

```sh
make check-objective-selection OBJECTIVE_UPSTREAM=/path/to/pinned/automated-operator OBJECTIVE_OUT=/tmp/objective-first
make check-objective-selection OBJECTIVE_UPSTREAM=/path/to/pinned/automated-operator OBJECTIVE_OUT=/tmp/objective-fresh
cmp /tmp/objective-first/canonical.sha256 /tmp/objective-fresh/canonical.sha256
```

Toolchains: Go 1.24.4, GHC 9.6.6, SBCL 2.5.2; override `GO`, `GHC`, `SBCL`.
The historical SHA-256 GHC pattern warning is retained (no source change).
Go tests include pending overwrite, mismatched or replayed result, bounded
refill, invalid budget, duplicated candidate/history, history capacity,
negative/unqualified record, malformed plans and exact tie order. Go test/vet
and source locks are required. Raw synthetic shards and actual images stay in
the private evidence estate. See `qualification.tsv` and `canonical.sha256`.

Two fresh runs matched all 17 canonical artifact hashes. Each run considered
2,048 objectives, replayed 1,984 independent native transitions, read back
1,984 positive records and one synthetic counterexample, and matched all 64
Haskell selection/budget decisions. 34 local observations selected; 30 bounded
refill epochs; all 34 restored and retrieved through native episodic memory/QA5.
Original source locks 26/26, altered plan rejected, no World Tick commitments.
No source-language Rust replay, proof backend installation or real dispatch.
