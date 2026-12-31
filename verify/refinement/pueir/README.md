# PUEIR-007/008/009 — Refinement Closure (consolidated into draft PR #5)

This directory consolidates the PUEIR-007 (native refinement
closure), PUEIR-008 (exact algebraic and discrete refinement
closure) and PUEIR-009 (inductive shape and exact algebra
verification) work into the existing PUEIR implementation (PR #4
kernel + PR #5 differential consolidation). It does not duplicate
existing modules, parsers, arithmetic implementations or circuit
abstractions.

## What was imported (unique engineering)

| Item | Source | Location in this PR |
|---|---|---|
| Exact Q(sqrt 2) algebra | PUEIR-008 | `compiler/pueir/kernel/src/Pueir/ExactAlgebra.hs` (new kernel module; the kernel had no Q(sqrt 2) module, only symbolic/Double handling of 1/sqrt 2) |
| Complex algebraic arithmetic | PUEIR-008 | same module (C(sqrt 2)) |
| Exact Bell normalisation and concurrence | PUEIR-008 | `ExactAlgebraDriver.hs` (28/28, exact) |
| Exact Clifford+T gate identities | PUEIR-008 | same driver |
| Symbolic WorkBudget | PUEIR-008 | `SymbolicWorkBudget.hs` + `SymbolicWorkBudgetDriver.hs` |
| Formally verified integer square root | PUEIR-008/009 | `isqrtInt` in corrected `verify/refinement/Liquid/GameOfLifeBinder.hs`; `DiscreteGridDriver.hs` |
| Formally verified buildN constructor | PUEIR-009 | `buildN` in corrected `verify/refinement/Liquid/GameOfLifeBinder.hs`; `BuildNTest.hs` |
| Grid-shape preservation | PUEIR-009 | corrected `verify/refinement/Liquid/GameOfLifeBinder.hs` (`dexStepFlat` returns `{v:[Cell] \| len v == n*n}`) |
| Generation-composition refinement | PUEIR-009 | `runGenerationsN` in corrected `verify/refinement/Liquid/GameOfLifeBinder.hs` |
| Verified GameOfLifeBinder corrections | PUEIR-007/008/009 | corrected `verify/refinement/Liquid/GameOfLifeBinder.hs` |
| Verified WorkBudget corrections | PUEIR-007 | corrected `verify/refinement/Liquid/WorkBudget.hs` |
| CNOTTheorem return-type correction | PUEIR-007 | corrected `verify/refinement/Liquid/CNOTTheorem.hs` (still LIQUID: ERROR, as required) |
| POPUEIR evidence kinds | PUEIR-009 | `compiler/pueir/kernel/src/Pueir/Evidence.hs` (new kernel module) |
| Liquid negative controls | PUEIR-007/009 | `NegativeControls.hs` (6), `NegativeControls009.hs` (7) |
| Integer proof representation | PUEIR-009 | `ExactAlgebraInt.hs` + `ExactAlgebraIntDriver.hs` (correspondence with the Rational evaluator, exact) |
| WorkBudget domain audit | PUEIR-009 | `WorkBudgetDomainAudit.hs` |

## Duplicates excluded

- **Native Dex differential fixtures** (Rule 30/90, Life 512, boundary): already in PR #5 (`compiler/pueir/native/equivalence/`). Not re-added.
- **PUEIR-001 kernel modules** (SExpr, Types, Elab, Circuit, DemonHole, Backend, Turing): already in PR #4. Not duplicated. `ExactAlgebra.hs` is the only new kernel module; it reuses `Rational` (base) and the kernel's `GateType`/`Gate` — no second arithmetic engine, no second parser, no second circuit framework.
- **The `liquid` verifier and `fixpoint` binaries**: not included (generated compiler binaries are excluded; see "No generated compiler binaries" below). The verifier is used from the user's installation (`~/.cabal/bin/liquid`, or `liquid` in PATH).

## Corrected contracts and source-level changes

The corrected modules are in `verify/refinement/Liquid/` (the repo's own
location for them). The originals are preserved in git history
(main `6af9b00a` and the PR #5 base). Every change is one of:

### Mathematical corrections (the mathematics was wrong or unproven)
- `GameOfLifeBinder.dexStepFlat`: the output length is now
  formally verified (`{v:[Cell] | len v == n*n}`) via the new
  `buildN` constructor, replacing the list comprehension over
  `[0..n-1]` whose length Liquid could not prove. The transition
  logic (`nextState`, `stepCell`) is UNCHANGED.
- `GameOfLifeBinder.runGenerations`: the dimension is now
  established once at the validated input boundary and carried
  explicitly (`runGenerationsN`); `isqrtInt` is not called inside
  the evolution loop. Generation composition preserves the grid
  invariant by induction (formally verified).
- `GameOfLifeBinder.isqrtInt`: a total integer square root (no
  floating point, no sqrt/floor), verified by Liquid and
  exhaustively (0..10000). Replaces the FP `isqrt` in the
  corrected path; the FP `isqrt` is preserved as the numerical
  evaluator.

### Syntax repairs (the specification did not parse / did not typecheck)
- `WorkBudget`: the malformed uppercase refinement binder
  `T:Double` was renamed to `t:Double` (capture-avoiding; `T`
  is not referenced elsewhere in the annotation).
- `CNOTTheorem`: the return type was repaired from
  `State -> {v:Bool | calcDeg v == 1.0}` to
  `State -> {v:State | calcDeg v == 1.0}` (the Haskell type is
  `State -> State`). The postcondition `calcDeg v == 1.0` is
  preserved verbatim. The module remains LIQUID: ERROR
  (calcDeg is unbound in the refinement logic).

### Domain restrictions (the input domain is narrowed, only to inputs on which the function is defined)
- `dexStepFlat`: requires `len g == n*n` (was: any `[Cell]`).
  Excludes non-square lists, which are not valid n-by-n grids.
- `coherentDemonWorkPerBit`: requires `omega /= 0` and
  `hbar /= 0` (was: any Double). Excludes division-by-zero
  inputs. PUEIR-009 additionally records that these are
  NECESSARY but NOT SUFFICIENT for the FP evaluation: the
  product `hbar*omega` must also be finite and non-zero
  (underflow: 1e-200*1e-200=0; overflow: 1e200*1e200=Infinity;
  nonfinite inputs). The full FP domain is: `omega /= 0`,
  `hbar /= 0`, and `hbar*omega` finite and non-zero.
- `runGenerations` (boundary adapter): invalid grids (not a
  non-empty square grid) are returned unchanged instead of
  being evolved incorrectly. This is a safe boundary behaviour.

### Newly introduced implementations
- `buildN`: length-preserving enumeration constructor
  (`len (buildN n f) == n`, formally verified).
- `stepCellAt`: next state for a flat index `i`
  (`r = i div n`, `c = i mod n`).
- `runGenerationsN`: internal generation composition carrying
  `n` explicitly.
- `isqrtInt`: total integer square root.
- `gridAt`, `flatIndexBounds`: (PUEIR-007) the array-lookup
  lemma and the flattened-index lemma.
- `Pueir.ExactAlgebra`: Q(sqrt 2) / C(sqrt 2) exact algebra.
- `Pueir.Evidence`: the five evidence kinds and the
  PUEIR-007/008/009 obligation statuses, with canonical
  S-expression encodings for the Poplog expert system.

## Evidence kinds (POPUEIR)

The Poplog expert system must distinguish these; an inference
must NEVER upgrade one kind into another. In particular,
execution evidence must never be upgraded into formal proof
evidence. See `compiler/pueir/kernel/src/Pueir/Evidence.hs`.

- `EXECUTION_VERIFIED` — established by running code (exact
  arithmetic 28/28, exhaustive fixtures, behavioural checks).
- `FORMALLY_VERIFIED` — discharged by an actual Liquid Haskell
  run (LIQUID: SAFE, exit 0).
- `NUMERICALLY_APPROXIMATED` — a floating-point evaluation,
  true only up to rounding.
- `OUTSTANDING` — not established; a precise obstruction is
  recorded.
- `DEADLOCK` — the overall acceptance status (SEDP-001).

## Unresolved obligations (preserved, not hidden)

- CNOTTheorem remains LIQUID: ERROR (unbound `calcDeg`; the FP
  equality is false, `1.0000000000000002`).
- Exact algebra is execution-verified (28/28), NOT formally
  discharged. Liquid cannot reflect data-type deconstruction
  (field selectors unbound — verified by three tests:
  Rational ADT, integer ADT, plain tuple). Preserved as
  OUTSTANDING.
- WorkBudget symbolic identity is verified (exact rational
  coefficients); the FP evaluation is a separate numerical
  concern (its identity is FALSE, off by 1 ulp).
- Geometry obligations (b(r), Phi(r), throat conditions,
  embedding equations) remain outstanding (0 verified).
- General entanglement preservation is NOT established and is
  not claimed to follow from Bell concurrence or CNOT gate
  transformation.
- No claim of full repository acceptance. ACCEPTANCE_STATUS=DEADLOCK.

## Verification

Run `sh verify/refinement/pueir/verify.sh` from the repo root. It
compiles and runs the exact algebra driver (28/28), the
symbolic WorkBudget driver, the discrete-grid driver, the
boundary test, the cross-backend check, and (if `liquid` is
available) the Liquid verification of the corrected
GameOfLifeBinder (SAFE), WorkBudget (SAFE), CNOTTheorem
(ERROR, as required), and the positive and negative controls.
It uses only relative paths from the repo root, so it works
from a clean checkout. Integer overflow is verified separately
from mathematical-integer refinement reasoning (the grid sizes
are bounded by GridSize, n <= 1024, so n*n <= ~1M, far below
Int overflow; no overflow claim is made for unbounded n).

## Protocol violations (cumulative)

CUMULATIVE_PROTOCOL_VIOLATIONS=5. The two historical events
(Dex driver modification, PUEIR-007 test-file modification)
plus three utility `python3 -c` JSON-parsing invocations made
during this PUEIR-009 consolidation turn (two while reading
the connector tool list/schema, one while JSON-encoding the
PR body). No Python is used for the engineering work in this
consolidation. Historical debt is not reset.
