# Quipper-consumer integration table — Ω-NONREC native compiler stage

Audited 2026-12-30 (21:11–21:40 PST) by the Quipper-consumer audit worker.
Read-only analysis of the PR #5 tree plus a demo wiring in this isolated
workspace. No push, no merge, no repo edits, no worktree edits.

## Audited tree

- `/home/hatch/tmp/pr5/` — branch `pueir-006-differential-consolidation`,
  HEAD `4530900` ("PUEIR-006: differential consolidation"). NOTE: this is
  NOT PR #5 head (`14e45fca`, later `6251d168` per memory); it is the
  first commit of the PR #5 stack. The consumers below were verified in
  THIS tree. Whether they differ at PR #5 head is UNVERIFIED here.
- The tree arrived with pre-existing dirty state (`git status --short`:
  7 modified files under `pueir/kernel/` and `src/Liquid/`, plus
  untracked `Sha256.hi/.o`, `Pueir/Evidence.hs`, `Pueir/ExactAlgebra.hs`,
  `pueir/refinement/`). None of it is mine; my builds wrote only into
  this workspace (`omega-native-compiler/build/`).
- Native replacement target: `/home/hatch/tmp/pr5/pueir/native/circuit/`
  (`Circ.hs`, `Semantics.hs`, `Inverse.hs`, `DemonHoleCirc.hs`,
  `Quipper/{Gates,Circuit,Turing}.hs` — the pueir copies, which EXTEND
  `src/Quipper/Gates.hs` with `TDagger` (code 20) and `ControlledPhase`
  (code 21); `src/Quipper/Gates.hs` has neither).
- Ω stages: `../omega-acceptance/OmegaCompiler.hs` (frozen).
- Prior evidence read: `../../freeze/dependency-recovery/inventory.md`
  (Phase A patch + verification notes, main-`6af9b00a`-based).

## Count discrepancy (verified by grep, do NOT trust the remembered "11")

`grep -rn --include='*.hs' -E 'import[[:space:]]+Quipper' src/` in the
audited tree returns **10 external consumers**, not 11:

- The 7 SYK files are `Couplings, Hamiltonian, Majorana, Scrambling,
  ThermofieldDouble, TimeEvolution, WormholeCoupling`. Only **6** import
  external Quipper. `Couplings.hs` imports NOTHING (pure data:
  `Coupling` + `generateCouplings`) — it is not a consumer.
- `src/Quipper/Circuit.hs` and `src/Quipper/Turing.hs` import only
  repo-LOCAL `Quipper.Gates` / `Quipper.Circuit` — already native, no
  external dependency, no change needed.
- Bare `import Quipper` (9 files) + `import Quipper hiding (cnot)`
  (CNOTEntangle) = 10 modules, **12 external import lines**
  (DemonHole has 3: `Quipper`, `Quipper.Libraries.Matrix`,
  `Quipper.Libraries.Arith`).

Further discrepancies vs `freeze/dependency-recovery/inventory.md`
(main-based; this audit is tree-based and governs here):

- Inventory claims DemonCycle uses `measure` and `swap`. Neither
  appears in this tree OR in main (`~/workspace/ahmads-plumbline`,
  HEAD `a2cbb1f`): only a `measure/sort` comment (line 22) and
  `controlled_not` in `eraseToBattery`. No `measure` call, no `swap`.
- Inventory claims GameOfLifeCirc uses `classical`. Only a
  "classical proxy" comment (line 37) exists; no `classical` call.
- Inventory cites DemonHole `reverse_geometry` at :85; in this tree
  it is at lines 86–87.
- Inventory cites Majorana :46 — confirmed exact in this tree.

## Pre-existing defects (each verified by reading the file, not repeated)

1. `Majorana.hs:46` — genuine type error, CONFIRMED. `applyPauli X/Y/Z q`
   return `gate_X/Y/Z q :: Circ Qubit`; `applyPauli I _ = return ()`
   gives `Circ ()`. `zipWith applyPauli` must produce a uniform list,
   so the module cannot typecheck. Candidate fix (NOT applied, needs
   authorisation as a source correction): `applyPauli I q = return q`
   (identity on the qubit, preserves the stated Pauli-string semantics).
   Also: the file's header (bare `========` line 1 + `;` comments) does
   not parse as Haskell — 21 files in `src/` share this, per inventory.
2. `DemonHole.hs:86–87` — `reverse_geometry` used, CONFIRMED by reading.
   UNBOUND in Quipper 0.9.0.0 (PUEIR-005 §6: zero occurrences upstream;
   cited, not re-proved here). The module as written does not compile
   against the pinned Quipper. Native mapping exists:
   `Inverse.inverseCircuit` (documented `reverse_generic` semantics:
   reverse order AND invert each gate; `T -> TDagger`).
3. `measure` is execution-blocked, CONFIRMED BY RUNNING (demo negative
   control): `Semantics.applyGate` on a `Measure` gate returns
   `Left "Measure is not a unitary operation"`. `Inverse` likewise
   rejects it (irreversible). Structural representation only
   (`GateType Measure` exists); no execution semantics.
4. `qinit` needs per-call-site checking, DONE for the wired consumer
   (CNOTEntangle: both sites pass literal `False` → native
   `freshWire Qubit 1`, fresh |0> wire). DemonCycle's two sites pass
   `replicate n False` (read, not executed) — same shape, checkable the
   same way when it is wired.

## Demo wiring (this turn, isolated workspace only)

- Demo: `ConsumerDemo.hs` (module Main), binary `build/consumer-demo`.
- Consumer wired: `Quipper.CNOTEntangle`, unitary part only
  (`cnot` + `bellFromPlus`). GHC 8.10.7 `--make -Wall -O2
  -hide-all-packages -package base`, 0 warnings, exit 0.
- Result: **9/9 PASS, exit 0** (log: `build/` is the binary; rerun it
  to reproduce). Checks: cnot emits exactly `[CNOT [1] [2]]`;
  bellFromPlus validates as `[Hadamard [1], CNOT [1] [2]]`, 2 qubits,
  depth 2; Bell semantics `(|00>+|11>)/sqrt2` within 1e-9 (expected
  value source: source comment "Prepare |+> on control, |0> on target,
  then CNOT → Bell state", and the identical vector in the PUEIR-002
  driver semantics fixture, `driver/Main2.hs` "semantics: Bell
  preparation"); norm² = 1; measure rejection (negative control);
  Ω `compileOmega` stops at S1 as documented (`StageUnimplemented
  "simdField: no existing Haskell SIMD-field implementation"`) —
  recorded as EXPECTED-STOP, not a compiled pipeline; isolated wired
  stages S9→S10→S11 (`linearCheck` → `wormSeal` → `agentGovernance`)
  PASS on the circuit payload via the TEST-ONLY `unsafeTestArtifact`
  hatch — isolation only, NO pipeline evidence (OmegaCompiler.hs says
  so; the demo labels it as such).
- Index-convention finding (hit during the run, fixed in the demo):
  native Circ allocates wire ids from 1 (id 0 invalid), while the
  Semantics state-vector reference indexes qubits from 0 — the first
  Bell run failed "qubit index out of range" until the demo remapped
  ids down by 1 (`toZeroBased`). The circuit itself is unchanged; the
  adapter is demo-side and documented in the file.
- DemonHole re-verification (this turn, read-only re-run of the
  pre-existing PUEIR-002/005 wiring `DemonHoleCirc.hs`, compiled from
  the pr5 tree with all outputs in this workspace): `build/driver2
  demonhole-circ` → **16/16 PASS, exit 0** (log
  `build/driver2-demonhole-circ.log`). Gate-count recurrence
  N=0..5 = 0,4,26,75,148,296; N=2 hand-derived literal circuit,
  depth 11, 4 qubits, BEGIN/END comments, unequal-register typed
  failure, S-expr round-trip. This is a re-run of existing wiring,
  not wiring written in this turn.

## Integration table

Status key: WIRED = the native wiring was actually run in this turn
and its differential test passed. OUTSTANDING = not wired in this
turn; the reason names the specific blocker or the remaining step.
"Ready, unrun" means every consumed symbol has a native equivalent
and no defect blocks it — it still needs a run before it may be
called WIRED.

| # | Module (audited tree) | External Quipper imports | Quipper symbols used (grep-verified) | Native equivalent | Status | Differential result |
|---|---|---|---|---|---|---|
| 1 | `src/AhmadsPlumbline/DemonHole.hs` | `Quipper`; `Quipper.Libraries.Matrix`; `Quipper.Libraries.Arith` | `Circ`, `Qubit`, `qmultigate "CNOT"`, `gate_RZ`, `gate_H`, `gate_T`, `swap`, `reverse_geometry` (L86–87), `comment` (Matrix/Arith: NONE, import-only) | `Circ` (`Circ.hs`); `cnotGate`, `gateRZ`, `gateH`, `gateT`, `swapGate`; `reverse_geometry` → `Inverse.inverseCircuit` (corrected) / plain reversal (historical); `comment` → `emitComment`; Matrix/Arith imports deleted | **WIRED** (pre-existing PUEIR-002/005 wiring `DemonHoleCirc.hs`, re-run this turn) | driver2 `demonhole-circ` 16/16 PASS, exit 0: counts N=0..5 = 0,4,26,75,148,296; N=2 literal, depth 11, 4 qubits, comments, typed register-mismatch failure |
| 2 | `src/Quipper/CNOTEntangle.hs` | `Quipper hiding (cnot)` | `Circ`, `Qubit`, `Bit`, `qinit`, `hadamard`, `controlled_not`, `measure` | `Circ` + `freshWire Qubit 1` (qinit, per-call-site checked: both literals `False`); `gateH`; `cnotGate`; `Bit` → classical bit (no native Bit type needed for the unitary part); `measure` → NONE (execution-blocked) | **WIRED (partial)** — `cnot` + `bellFromPlus` wired in this turn's demo; `measureBell` OUTSTANDING | demo 9/9 PASS, exit 0: gate list `[H [1], CNOT [1] [2]]`, 2 qubits, depth 2; Bell state `(|00>+|11>)/sqrt2` within 1e-9, norm² = 1; measure rejection executed as negative control |
| 3 | `src/Quipper/DemonCycle.hs` | `Quipper` | `Circ`, `Qubit`, `qinit` (list form, `replicate n False`), `hadamard`, `controlled_not` | `Circ` + `freshWire Qubit 1` per element; `gateH`; `cnotGate` | OUTSTANDING — ready, unrun. No defect blocks it; not wired in this turn (demo covered one consumer). Remaining step: run the same freshWire/gateH/cnotGate wiring with a gate-count differential (prepareCoherent n: n H gates; demonCycle n: 2n wires, n H, n CNOT) | UNRUN |
| 4 | `src/Quipper/GameOfLifeCirc.hs` | `Quipper` | `Circ`, `Qubit` (types only). Bodies are placeholders: `countNeighbours` returns 0, `stepCell` returns the cell, `stepGrid` returns the grid. No gate calls, no `classical` call | `Circ` + `Qubit` types only; no gate semantics to replace | OUTSTANDING — nothing to wire. File does not parse as Haskell (bare `========` line 1 + `;`-comment header); bodies are identity/constant placeholders, so there is no circuit to differentially test | UNRUN (no testable circuit) |
| 5 | `src/Quipper/SYK/Hamiltonian.hs` | `Quipper` | NONE (import-only; body uses only local `Majorana`/`Coupling` types) | delete the import (Phase A, ready) | OUTSTANDING — import deletion is ready, but the module cannot typecheck until Majorana.hs:46 is fixed (it imports `Quipper.SYK.Majorana`); integration is blocked downstream by #6 | UNRUN |
| 6 | `src/Quipper/SYK/Majorana.hs` | `Quipper` | `Circ`, `Qubit`, `gate_X`, `gate_Y`, `gate_Z` | `Circ`; `gateX`, `gateY`, `gateZ` (native `PauliX/Y/Z` + `Semantics`) | OUTSTANDING — BLOCKED by genuine type error :46 (`Circ ()` vs `Circ Qubit`, confirmed above) and the unparseable header. Candidate fix `applyPauli I q = return q` needs authorisation; not applied here | UNRUN (does not typecheck) |
| 7 | `src/Quipper/SYK/Scrambling.hs` | `Quipper` | `Circ`, `Qubit`, `gate_X`, `gate_H` (+ `timeEvolve` from local TimeEvolution) | `gateX`, `gateH`; `timeEvolve` → native TimeEvolution wiring (#9) | OUTSTANDING — ready once #9 is wired; unrun in this turn. No defect in this file itself | UNRUN |
| 8 | `src/Quipper/SYK/ThermofieldDouble.hs` | `Quipper` | `Circ`, `Qubit`, `gate_H`, `controlled_phase` | `gateH`; `controlledPhase` (native `ControlledPhase`, diag(1,1,1,e^{iθ}), PUEIR-005 recovered convention) | OUTSTANDING — ready, unrun. Note: `controlled_phase` is UNBOUND in Quipper 0.9.0.0, so this source as written does not compile against the pinned Quipper either; the native `ControlledPhase` is the recovered convention, not an upstream symbol | UNRUN |
| 9 | `src/Quipper/SYK/TimeEvolution.hs` | `Quipper` | `Circ`, `Qubit`, `gate_RZ` (+ local `SYKHamiltonian`/`couplings`) | `gateRZ` | OUTSTANDING — ready, unrun. Caveats carried: `applyTerm` uses `head qs'` (partial) and is a "simplified single-qubit rotation placeholder" per the source comment; expected differential is gate count = number of couplings = C(n,4) for `buildHamiltonian n seed` | UNRUN |
| 10 | `src/Quipper/SYK/WormholeCoupling.hs` | `Quipper` | `Circ`, `Qubit`, `controlled_phase` (+ local `prepareTFD`, `timeEvolve`) | `controlledPhase`; `prepareTFD` → #8, `timeEvolve` → #9 | OUTSTANDING — ready once #8 and #9 are wired; unrun in this turn | UNRUN |

Not consumers (verified by grep, recorded so they are not miscounted):

| Module | Why not a consumer |
|---|---|
| `src/Quipper/SYK/Couplings.hs` | Imports nothing. Pure data (`Coupling`, `generateCouplings`). The 7th SYK file; the reason the count is 10, not 11. |
| `src/Quipper/Circuit.hs` | Imports repo-LOCAL `Quipper.Gates` only. Already native. |
| `src/Quipper/Turing.hs` | Imports repo-LOCAL `Quipper.Circuit`, `Quipper.Gates` only. Already native. |

## Counts

- External Quipper consumers verified: **10 modules, 12 import lines**.
- WIRED in this turn: **2** (DemonHole — pre-existing wiring re-run;
  CNOTEntangle unitary part — demo wiring written this turn).
- OUTSTANDING: **8** (of which ready-but-unrun: DemonCycle,
  ThermofieldDouble, TimeEvolution, Scrambling, WormholeCoupling;
  blocked: Majorana (:46 type error), Hamiltonian (downstream of
  Majorana), GameOfLifeCirc (no testable circuit); CNOTEntangle's
  `measureBell` additionally outstanding within an otherwise wired
  module).
- **EXTERNAL_QUIPPER_DEPENDENCIES = 12** (external Quipper import lines
  still required in the repo after this turn's wiring: 10 modules).
  The demo discharged **0** repo imports — it lives in the isolated
  workspace and the repo files are untouched. CNOTEntangle's single
  import is not discharged either: `measureBell` still needs Quipper
  (`measure`, `Bit`).
- Repo-level facts (separate, not per-consumer, NOT removed by this
  demo): `ahmads-plumbline.cabal` still lists `quipper` +
  `quipper-language` in library `build-depends` (lines 27–28);
  `cabal.project` still lists `vendor/quipper-utils` and the
  `QuickCheck ==2.14.2` constraint (lines 2, 8); `vendor/` still
  present. Verified by grep in the audited tree.

## Ω wiring result (honest scope)

- `compileOmega` (full pipeline) on the demo circuit encoding returns
  `Left (StageUnimplemented "simdField: ...")` — the pipeline stops at
  S1, as OmegaCompiler.hs documents. The demo records this as
  EXPECTED-STOP, not as compilation.
- Wired stages exercised in isolation (TEST-ONLY `unsafeTestArtifact`,
  no pipeline evidence): S9 `linearCheck` → S10 `wormSeal` →
  S11 `agentGovernance` all PASS on the Bell-circuit payload
  (`seal:7ca4e6a6…|payload:H1;C1,2`).
- S7 (`bddEquivalence`) was NOT run on this circuit: it accepts
  Boolean gates only (X, CNOT) and the Bell circuit contains Hadamard,
  which `Bdd.gateToBdd` rejects. S8 (`quantumLayer`) is unimplemented:
  no BDD → Circ adapter exists. There is therefore no Ω path from a
  BDD artifact to a Circ artifact in this turn; that gap is unchanged.

## What remains OUTSTANDING (per consumer, specific blocker)

1. CNOTEntangle `measureBell` — `measure` has no unitary semantics
   (executed rejection). Needs a decision on what measurement means in
   the native model (structural-only `GateType Measure` exists; no
   execution, no `Bit` result semantics).
2. DemonCycle — run the wiring (freshWire/gateH/cnotGate) + gate-count
   differential. No blocker.
3. GameOfLifeCirc — no testable circuit; needs real gate bodies (or a
   decision that it stays a types-only placeholder) plus a parseable
   header before anything can be wired.
4. Hamiltonian — unblocked only after Majorana :46 is fixed.
5. Majorana — fix the :46 type error (candidate `applyPauli I q =
   return q`, needs authorisation) and the unparseable header.
6. Scrambling — wire after TimeEvolution.
7. ThermofieldDouble — run the wiring (gateH + controlledPhase) with a
   2-gates-per-pair differential.
8. TimeEvolution — run the wiring (gateRZ) with a C(n,4) gate-count
   differential; carry the `head qs'` partiality and placeholder caveats.
9. WormholeCoupling — wire after ThermofieldDouble + TimeEvolution.
10. Repo-level — `quipper`/`quipper-language` in `build-depends`,
    `vendor/quipper-utils` + QuickCheck pin in `cabal.project`: removable
    only by the corrective PR once all 10 consumers are wired (Phase B),
    not by this demo.
