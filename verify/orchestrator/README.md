# N-ARRAY Ω — orchestrator completion gates

The supplied G1–G7 Lean/Mathlib source is retained in
[CompletionGates.lean](CompletionGates.lean). Only its opening module
comment delimiter was repaired on import (`-!` → `/-!`).
No definitions, theorem statements, proof bodies, status comments or
the supplied evaluation were intentionally changed.

**Current integration status: UNSEALED.** The supplied source's status
comments and `#eval evaluate_gates` are original claims, not observed
verification evidence. No Lean or Mathlib version was supplied with this
source, and a fresh Lean elaboration has not been performed at import.

## Check

Use an already restored, pinned Lean/Mathlib toolchain. Record its exact
Lean version, Mathlib revision and package/source digests before running.

```sh
# Run from an existing pinned Mathlib project:
cd /path/to/mathlib-project
lake env sh /path/to/ahmads-plumbline/verify/orchestrator/check.sh
```

Alternatively, from an environment with the pinned Lean executable and
Mathlib olean files in LEAN_PATH, run `make check-orchestrator-lean` at
the Plumbline root. The check uses that environment; it does not install
a toolchain or fetch packages. `LEAN` can select a specific executable.

The check invokes Lean on a temporary copy of the supplied source with
`#print axioms` appended for every named theorem. It reports elaboration
and rejects sorry-based declarations. The gate remains nonzero until
the actual counterexample, runtime correspondence and WORM obligations
have independent evidence. Merely compiling this file or printing SEALED
cannot grant authority.

## Original gates and review findings

| Gate | Original requirement | Import status |
|---|---|---|
| G1 | Four-way priority partition and reconstruction | Unchecked; unique-owner statement has a mathematical counterexample |
| G2 | Entropy nonlinearity and Omega bound | Unchecked; rational/real mismatch and wrong entropy inequality sign |
| G3 | Composition bound and nonassociativity | Unchecked; cancellation counterexample to the stated bound |
| G4 | Complete staged pipeline | Unchecked; stated seal theorem covers partition/reconstruction only |
| G5 | Zero sorry, admit, unproved obligations and axioms | No actual audit; original counts are literals |
| G6 | Counterexample verification | No executed search credited; original result is a literal record |
| G7 | WORM seal after G1–G6 | No authenticated seal emitted; original evaluation uses six constant true flags |

These are source-review findings, not Lean diagnostic output.

- G1: every generated region copies the original priority function.
  For a single normal-priority cell, all four regions have priority
  normal. The predicate in partition_unique_owner therefore holds for
  four indices, not exactly one. The C scheduler also defines a fifth
  PRIORITY_IDLE level; the four-way model needs an explicit runtime
  correspondence or exclusion contract.
- G2: entropy_transform is declared rational-to-rational, but Real.log
  returns a real. Independently of elaboration, at x = 1/2 the intended
  real entropy contribution is log(2)/2 > 0, contradicting the
  proposed nonpositive bound. The 0.20-nat runtime requirement needs
  its own distribution definition and certified approximation bound.
- G3: take 1×2 rational arrays A = B = [1,-1]. Both absolute sums
  are zero. The specified entrywise composition yields [2,0], whose
  absolute sum is 2; the claimed right-hand side is zero.
  The stated nonassociativity witness 18 ≠ 14 is a separate valid
  numerical calculation, not a proof of the general composition bound.
- G4: the declared seal theorem only compares the Omega sum before and
  after partition/reconstruction. It is not a proof that each stage
  of execute_pipeline is linked, consumed or preserved.
- G5–G7: the source stores the audit/search status as constants and
  does not bind those values to Lean diagnostics, checked counterexample
  traces or a durable authenticated journal. Do not use its literal
  SEALED evaluation as a release result.

Preserve the supplied specification as the datum. Record actual Lean
diagnostics and independently reproduce the counterexamples before
proposing any revised contracts. A correction to a false specification
requires explicit versioned review, not silent weakening.

## Runtime boundary

This proof model does not yet establish a refinement relation to
[runtime/orchestrator/orchestrator.c](../../runtime/orchestrator/orchestrator.c).
The C99 scheduler's entropy calculation, fixed-point arithmetic,
task routing, memory bounds and audit implementation need separate
correspondence and negative controls. Reuse the existing Plumbline
linear authority and journal rather than treating an in-memory FNV
linkage check or a Lean Boolean as an authenticated WORM seal.

No native Lean pass, theorem discharge, counterexample execution or
seal is credited by this import.

## Revised constructive contracts

The supplied `CompletionGates.lean` and imported C source remain hash-locked.
Native replay of the original smoke gate passes; the original Lean gate
fails immediately because the module documentation precedes imports.
A temporary mechanical import normalization also exposes incompatible
LinearOrder fields and false mathematical obligations. These are not
successful discharges.

| Original claim | Separate revised obligation |
|---|---|
| Unique owner from copied labels | Explicit owner function, independent of zero-valued data; prove completeness/disjointness/reconstruction. |
| Entropy terms nonpositive on [0,1] | Term is nonnegative; prove nonlinearity, one-outlier histogram shape and actual 0.20-nat upper certificate. |
| Signed composition bound using absolute total sums | Cancellation witness refutes it; prove bound with L1 norm (sum of absolute cell values). |
| Pipeline terminal value with discarded stages | Store all eight stages, prove reconstruction, self-difference zero and terminal invariant. |
| Hardcoded proof/counterexample audit | Run Lean and audit every named theorem; native exhaustive finite tests and exact Lean/C fixture replay. |
| SEALED from hardcoded booleans | Signed journal verification is operational; authenticated durable authority and full C-to-Lean refinement are outstanding. |

`NArrayOperatorSystem.lean` and `OrchestratorProofs.lean` are revised,
independent modules. `somatic/` preserves both later supplied sources and
executes their typed, conditional theorem contracts separately.

Pinned verifier: Lean 4.19.0 (6caaee842e94), Mathlib v4.19.0
(c44e0c8ee63ca166450922a373c7409c5d26b00b). In a restored Mathlib checkout,
obtain an absolute search path (Lake's paths may be relative):

```sh
export PATH=/path/to/lean-4.19.0/bin:$PATH
cd /path/to/mathlib4
export LEAN_PATH="$(lake env printenv LEAN_PATH | tr ':' '\n' | while IFS= read -r p; do realpath -m "$p"; done | paste -sd ':')"
cd /path/to/ahmads-plumbline
make check-orchestrator-revised-lean
make check-somatic-lean
```

The audit permits only standard Lean/Mathlib foundations (propext,
Classical.choice, Quot.sound), not `sorryAx` or newly declared global
axioms. Logical somatic hypotheses are explicit premises, not claims about
physical, psychological or topological systems. G7 stays UNSEALED.
