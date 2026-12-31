# PUEIR-001 — Plumbline Universal Expression Intermediate Representation

Governance: SEDP-001 through SEDP-006. Dependency accounting: ZDRDG-001.
Primary implementation language: Haskell. Core package dependency: base.
First integration target: DemonHole geometry.
Workspace: isolated, `pueir-001/` under the Plumbline goal workspace.
No modifications to main. No Python. No GitHub Actions. No subagents.
No cron. No unauthorized downloads. No push or merge.

## Discovery (read before writing code)

Sources read in full before any kernel code was written:

- `README.md` §13 DemonHole, §14 SYK, §15 Dex, §16 QCA, §17 Liquid,
  §20 Build, §21 Testing; `docs/symbol-interface.md` (v1 contract).
- `archive/upstream/haskell/AhmadsPlumbline/DemonHole.hs` — DemonState, WormholeParams,
  gjw_entangler, scramble_register, invoke_demon_hole_rec,
  ahmad_plumbline_udh. theta-base = g*beta, theta-cross = g/n,
  verified against source. Empty registers return (); unequal
  registers error "Topology Error: Hilbert Space Dimension
  Mismatch!". Odd n splits at n div 2.
- `compiler/pueir/frontend/QuantumDSL.hs` — Expr/QGate/QCircuit, lowerToCircuits
  (hand-written circuits, not a general parser), toOpenQASM3,
  Steane/Surface-17 emitters, threshold check.
- `compiler/pueir/frontend/QuantumToDense.hs` — gatesToGoals, morphGoalsDense via
  DenseMorph (FFI to C dense runtime).
- `compiler/pueir/frontend/DenseMorph.hs` — FFI imports dense_alloc_var/int/spawn/bind/
  next_ready; morphGoalsDense only.
- `archive/upstream/quipper/Gates.hs` — 20 GateTypes (codes 0..19), validation
  rules (CNOT/CZ 1 control, Toffoli 2, SWAP 2 targets, Rx/Ry/Rz/
  ControlledRz need a parameter, Hadamard/PauliX reject one).
- `archive/upstream/quipper/Circuit.hs` — Circuit, validateCircuit, depth =
  gates touching the most-used qubit, qubit/classical counts.
- `archive/upstream/quipper/Turing.hs` — TuringError 0..9, Manifest, Trace,
  validateSemantics, exportGateCode.
- `archive/upstream/quipper/Turing.go` — GateType/WireType iota, QuipperGate/
  WireDeclaration/QuipperCircuit/JCLInstruction/JCLManifest/
  CircuitExecutionTrace, MarshalBinary/UnmarshalBinary (big-endian),
  Validate, ComputeCircuitHash (SHA-256/CRC32/FNV-1a over header
  fields only), TuringError codes. **Line 1 is a bare `/`, so the
  original does not compile (`go build` fails 1:1).** The Go
  cross-check uses a header-fixed copy, byte-identical below
  line 1 (verified by diff).
- `archive/upstream/quipper/SYK/*.hs` — Couplings: comment says Gaussian, actual
  hash is uniform `(hash mod 1000)/1000 - 0.5`, scaled by
  `sqrt(6/(n(n-1)(n-2)(n-3)))`. Majorana: anticommutes = index
  inequality only; buildHamiltonian gives every Majorana all-I
  support, so applyMajorana is a no-op on built Hamiltonians.
  TimeEvolution: single RZ per coupling on the first qubit, code
  comment "simplified single-qubit rotation placeholder" — an
  approximation, not full evolution. ThermofieldDouble: product of
  per-pair H + controlled_phase(beta/2), no thermal weights.
  WormholeCoupling: double-trace via controlled_phase.
- `array/dex/original/*.dex` — CategoryTheory: compose (matrix mult), id,
  tensor (Kronecker). QuantumEntanglement: bellPhiPlus, ghz, cnot,
  hadamard0, prepareBell, concurrence. CellularAutomaton:
  wolframRule, stepCA, rule30/90. QuantumCA_APL: outer, scan,
  stencil3, qcaStep (does not preserve L2 norm), rule30Amp (gets
  8/16 neighbourhoods wrong). GameOfLife: mooreStep is an identity
  placeholder. EntanglementToLife: lifeStep is an identity
  placeholder. LSystem: string rewrites only.
- `verify/refinement/Liquid/*.hs` — 185 `{-@` annotations: GameOfLifeBinder 173,
  CNOTTheorem 7, WorkBudget 5 (counted again here). Liquid verifier
  NOT found; Z3 not installed; 0 obligations discharged.
- `kernel/logic/qa5/symbol-interface.*`, `docs/symbol-interface.md` —
  v1 contract: exact rationals, declare-before-use, geometric
  equivalence does not imply semantic equivalence.
- SEDP-002 native engine (`sedp-002-engine/src/`): Json lexer/
  parser, Sha256, Plan, Ledger, Main harness. Reused: Sha256 only,
  via `-i ../sedp-002-engine/src` (no copy). No other engine code
  is duplicated into the kernel.
- `src/UA/uiee.ua`, `scala/QiskitTranspiler.scala`, `verify/linear/`,
  `runtime/native/`: inspected at the level the assignment requires for
  boundaries (UA partitioned by FibSeq/include/namespace;
  Scala extracts a register size; ATS/C are separate language
  boundaries, not reimplemented here).

## What was built

Base-only Haskell kernel (GHC 8.10.7, `-Wall`), no external
packages: no aeson, no parser libraries, no QuickCheck, no Quipper.

- `src/Pueir/SExpr.hs` — S-expression lexer/parser/canonical
  printer. parse(print(e)) = e.
- `src/Pueir/Types.hs` — Ty / TExpr, Gate/Circuit/Wire/Manifest/
  Trace (mirroring Gates.hs/Circuit.hs/Turing.hs), symbolic
  Morris-Thorne geometry, refinement obligations.
- `src/Pueir/Elab.hs` — type checking, elaboration, normalization
  (idempotent), exact Integer/Rational arithmetic, env, lambda/
  apply/let/if, fuel-bounded recursion, matrix compose, Kronecker.
- `src/Pueir/Circuit.hs` — gate/circuit validation (source rules),
  depth, OpenQASM 3.0 for supported gates only.
- `src/Pueir/Turing.hs` — Go-compatible per-record encode/decode
  (MarshalBinary layouts, byte-for-byte), plus an explicit PUEIR
  framing envelope (magic/version, header, records, SHA-256 +
  CRC32 + FNV-1a trailer). The Go header-only MarshalBinary cannot
  round-trip a circuit, so the envelope is a labelled addition,
  not a replacement Go format.
- `src/Pueir/DemonHole.hs` — DemonHole lowering mirroring the
  source recursion exactly. Qubits are indices (D 0..n-1,
  SH n..2n-1); wire IDs are 1-based (Go Validate rejects 0).
  reverse_geometry is represented as a reversed gate list with T
  flagged inverse (T-dagger); no Go GateType code exists for it,
  so Go serialization of such a circuit is BLOCKED, not faked.
- `src/Pueir/Backend.hs` — backend registry. Dex BLOCKED
  (compiler not found), Liquid BLOCKED (verifier not found),
  Go available via the header-fixed copy, Haskell reference
  available as a reference only.
- `src/Pueir/Refinement.hs` — 185 annotations enumerated,
  15 kernel obligations, 0 discharged.
- `src/Main.hs` — deterministic harness, 50 checks, exit 0.
- `go/verify.go` + header-fixed `go/Turing.go` — independent
  Go cross-check using the original UnmarshalBinary/Validate.

## Fixtures

- `fixtures/demonhole-n1.pueir` — n=1, g=1, beta=2, eps=1/1000.
  Full path: parse -> typed -> DemonHole circuit (4 gates:
  CNOT, RZ(2), CNOT, SWAP) -> Go frame -> decode -> reconstruct
  -> QASM. Go roundtrip verified in Haskell and independently
  in Go (GO_VERIFY_PASS). Tampered frame rejected.
- `fixtures/bell.pueir`, `fixtures/rule90.pueir`,
  `fixtures/life.pueir` — parsed; Bell/Rule90/Life evaluated
  by Haskell reference implementations of the Dex/binder
  definitions (not Dex execution).

## Honest limits

- DemonHole n=2: recursion trace verified in Haskell, but Go
  serialization is BLOCKED on T-dagger (reverse_geometry).
  No n>=2 Go roundtrip is claimed.
- Dex: 0 native executions. Rule 90 / Rule 30 / Life / Bell
  results are Haskell reference evaluations of the Dex/binder
  definitions, with boundary rules (dead borders) recorded.
- Geometry: b(r) and Phi(r) are absent from the repository;
  GEO-004/GEO-005 are Blocked obligations. No shape or redshift
  function was chosen. Throat/domain conditions are obligations,
  0 verified.
- SYK: couplings are uniform (not Gaussian); time evolution is
  a single-RZ approximation in source; TFD is a product of pairs
  in source. 0 SYK contracts verified.
- Liquid: 0 obligations discharged. GHC compilation is not
  refinement verification.
- No independent verifier of the full kernel has run.
  Acceptance status remains DEADLOCK (SEDP-001).

## Build and run

```sh
sh build.sh   # GHC 8.10.7, base only; runs the harness, exit 0
GO111MODULE=off go run go/Turing.go go/verify.go   # GO_VERIFY_PASS
```

## Completion report

See `output/report.txt`. Summary: 50/50 regression checks pass;
GO_SERIALIZATION_ROUNDTRIPS=1; DEX_NATIVE_EXECUTIONS=0;
LIQUID_OBLIGATIONS_DISCHARGED=0; NEW_EXTERNAL_DEPENDENCIES=0;
ORIGINAL_SOURCE_SUBSTITUTIONS=0; ACCEPTANCE_STATUS=DEADLOCK.
