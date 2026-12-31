# S6 sovereign-pirtm — NATIVE COMPILER STAGE COMPLETION

Date: 2026-12-30
Workspace: `sedp-006-execution/omega-native-compiler/`
Files: `OmegaPirtm.hs`, `OmegaPirtmDriver.hs` (build outputs in `build-s6/`)
Status: COMPLETE (driver 43/43, exit 0). Status DEADLOCK unchanged
(this is a verified tool/stage, not acceptance; no independent
verifier of the full kernel has run).

## 0. Verdict: IMPLEMENTED (not SPEC_ONLY)

The Rust sovereign-pirtm crate (`crates/sovereign-pirtm/src/lib.rs`,
234 lines, pinned head
`1071e10357339c28f8443c98d6c456a7d1715812`, read as plain text)
contains EXECUTABLE lowering logic: `PirtnProgram.lower_to_circuit`
is a real match over `TensorOp` that emits `Circuit` gates
(CNOT / Hadamard / SWAP) via `utqc_core::Circuit::add_gate`.
This module ports that logic to base-only Haskell. The frozen
`OmegaCompiler.hs` comment ("PIRTM is a specification, not an
implemented Haskell stage") describes the Haskell workspace
before this stage, not the Rust crate.

Rust NOT RUN: no cargo/rustc on the host; no install performed
(not authorized). The 8 Rust `#[test]`s were read from source;
the differential tests below compare against the gate sequences
the Rust source constructs, and the Rust tests themselves are
NOT executed. The Rust tests assert only
`circuit.validate().is_ok()` (non-emptiness only, per
`utqc-core/src/lib.rs`) plus `op_count`/`qubit_count` for two
tests; they assert no gate sequence.

## 1. Rust audit (public API)

Types: `PirtnError` (InvalidShape, QubitOutOfBounds(usize),
EmptyProgram), `TensorOp` (MatMul{a,b,c}, Add{a,b,out},
Contract{a,b,out,axis}, Permute{input,out,axes},
ScalarMul{tensor,out,scalar:u64}, Reshape{input,shape}),
`PirtnProgram` {ops: Vec<TensorOp>, num_tensors: usize},
`PirtnLower` (Pass, name "pirtm-lower").
Functions: `PirtnProgram::new`, `add_op`, `lower_to_circuit`,
`op_count`, `qubit_count`; `PirtnLower::run`
(maps any PirtnError to CircuitError::EmptyCircuit).
Dependencies (Rust side only): `utqc_core` (Circuit, Gate,
Pass, CircuitError), serde, thiserror. The Haskell port is
base-only and imports no Rust file.

`#[test]`s (8): test_pirtm_lower_matmul, _add, _contract,
_permute, _scalar_mul, _multi_op, _empty_program,
_out_of_bounds.

## 2. Defects found in the Rust semantics (D1..D10)

- D1 Permute double-SWAP (REAL DEFECT, CORRECTED): the loop
  emits SWAP(i,t) for every (i,t) with i /= t, so a
  transposition is emitted twice and cancels. axes [1,0,2]
  lowers to SWAP 0 1 twice = identity, not the permutation.
  Correction: each unordered pair emitted once (i < t).
  Driver asserts the corrected single SWAP and records the
  Rust behavior. No Rust test asserts the permute gate
  sequence, so the correction breaks no Rust test vector.
- D2 Permute ignores input/out (`let _ = input; let _ = out;`).
  Ported: the fields are bounds-checked but otherwise unused.
- D3 ScalarMul scalar 0 emits no gates; bit targets are
  clamped to (n-1), so distinct bits can collide on wire
  n-1. Ported faithfully; documented. A ScalarMul-0-only
  program lowers to zero gates and fails at S6 (see D9).
- D4 Contract emits a Hadamard gate. Per governance
  correction C11, Hadamard is NOT a Boolean gate:
  Bdd.gateToBdd returns Nothing for it, so
  bddEquivalence honestly FAILS on any program containing
  Contract. Ported faithfully as an "H<n>" token (limitation
  L1), not silently dropped or remapped.
- D5 PirtnLower::run swallows the error: every PirtnError
  becomes CircuitError::EmptyCircuit (same class as
  governance correction C9). CORRECTED: the specific error
  is preserved in the StageFailed message.
- D6 QubitOutOfBounds carries n (the bound), not the
  offending index, despite the "qubit index {0} out of
  bounds" message. CORRECTED: the error names the offending
  index (driver asserts QubitOutOfBounds 5 for c=5, n=2).
- D7 Contract clamps the axis wire silently
  (axis.min(n-1)). Ported faithfully; documented.
- D8 `let _ = circuit.add_gate(...)` ignores add_gate
  results; bounds are pre-checked manually. Ported
  faithfully (bounds checked before emission); documented.
- D9 lower_to_circuit returns Ok for a Reshape-only program
  whose circuit has zero gates and therefore FAILS
  Circuit::validate (EmptyCircuit). CORRECTED: an empty
  lowered gate sequence fails honestly at S6
  (EmptyGateSequence) instead of shipping an invalid
  circuit. New error constructor, documented as the D9
  correction; not in the Rust enum.
- D10 MatMul and Add lower to IDENTICAL gate sequences
  (both 2x CNOT); the "multiply" is modeled as a linear
  combination, not a field multiply. Ported faithfully;
  documented, not hidden.

Governance corrections applied: C11 (Hadamard not Boolean;
gateToBdd returns Nothing; bddEquivalence rejects) and C9
(error preserved, D5). No other governance correction
bears on this crate. The repo AGENTS.md decorative-HMAC
finding (C14) does not occur in this crate (no HMAC here).

Limitations (honest, not worked around):
- L1 Contract programs cannot pass S6 -> S7 (Hadamard has
  no BDD lowering). S6 emits "H<n>"; S7 rejects it.
- L2 Permute programs cannot pass S6 -> S7 (SWAP has no
  BDD lowering; Bdd.hs states SWAP is not representable).
  S6 emits "S<c>,<t>"; S7 rejects it.
- L3 Scalar is a u64 in Rust; the Haskell port parses it
  as Integer and accepts < 2^64, but bit positions are
  0..63. Indices are decimal integers < 1e9 (parse cap,
  documented in the code; real programs use tiny indices).

## 3. Encodings (exact)

Boundary input (defined by this stage; S5 is unimplemented
in the frozen compiler, so no S5 encoding exists to conform
to -- and the parallel S5 worker's output, checked
2026-12-30 after this stage was written, is a lattice
certificate `boundary:v1|seed=...|anchor=...|orbit=...|
total=12288|orbits=[...]|free=...`, NOT a tensor program:
the S5->S6 handoff is NOT connected and an adapter
(lattice certificate -> tensor program) is outstanding
work, not done here; no mapping is invented):
  PIRTMv1|n=<num_tensors>|<op>;<op>;...
  op := MUL a b c | ADD a b out | CON a b out axis
      | PERM input out axes... | SMUL tensor out scalar
      | RESHAPE input shape...
  Strict: exactly three '|' fields, header exactly
  "PIRTMv1", "n=" + decimal, no empty op tokens, no unknown
  opcode, all indices decimal < 1e9, scalar u64 (< 2^64).
  Empty ops field = the empty program (rejected at lowering
  as EmptyProgram, mirroring Rust).

PIRTM output (gate sequence; what bddEquivalence consumes):
  X<n>     PauliX (Boolean)
  C<c>,<t> CNOT (Boolean)
  H<n>     Hadamard (non-Boolean; S7 rejects)
  S<c>,<t> SWAP (non-Boolean; S7 rejects)
  Gates separated by ';'. Examples:
  "PIRTMv1|n=4|MUL 0 1 2" -> "C0,2;C1,2"
  "PIRTMv1|n=4|MUL 0 1 2;ADD 2 3 0" -> "C0,2;C1,2;C2,0;C3,0"
  "PIRTMv1|n=3|CON 0 1 2 0" -> "H0;C0,2;C1,2"
  "PIRTMv1|n=3|PERM 0 1 1 0 2" -> "S0,1" (corrected, D1)
  "PIRTMv1|n=2|SMUL 0 1 2" -> "C0,1"

## 4. Stage function

`pirtmStage :: Artifact 'Boundary -> Either StageError (Artifact 'PIRTM)`
(`Stage 'Boundary 'PIRTM` value: `stagePirtm`).
Decode strictly -> lower -> require non-empty gate sequence
-> encode. Any failure is Left (StageFailed ...) naming the
cause.

INTERFACE NOTE (stated, not hidden): the Artifact constructor
is private to the frozen OmegaCompiler module, so this
out-of-module S6 implementation manufactures the Artifact
'PIRTM via `unsafeTestArtifact`, the test-only escape hatch.
The honest integration is for `OmegaCompiler.pirtmCompile`
to be wired to `pirtmStage` (the frozen module is not edited
here). An artifact produced this way carries no pipeline
evidence beyond this stage's own checks.

## 5. Results (executed)

GHC 8.10.7, `--make -Wall -O2 -hide-all-packages -package base`,
-i: W, omega-acceptance, /home/hatch/tmp/pr5/pueir/common/src,
sovereign-utqc/hs, errant-ggml. Clean rebuild from scratch:
exit 0, 0 warnings. Driver exit 0.

Driver: 43/43 checks passed (log /tmp/s6-driver-clean.log):
- Differential (Rust #[test] vectors, source-read): 12/12
  (8 tests + op/qubit counts + non-empty validate + Boolean)
- S6 stage (Boundary -> PIRTM): 7/7
- S6 -> S7 handoff (bddEquivalence on S6 output): 4/4
  (matmul, add, scalar-mul, multi-op all lower to BDD)
- Gate-sequence round-trip: 7/7 (incl. H/SWAP kept, and
  Nothing for "C0,2;Z9", "X", "C0", "C0,2;")
- Determinism: 2/2 (stage twice identical payloads; seal
  twice identical sealHash; same seal across a clean
  rebuild)
- Seal verification: 2/2 (genuine verifies; corrupted
  rejected)
- Negative controls: 9/9 (N1 malformed payload, N2 empty
  program, N3 out-of-bounds, N4 Reshape-only, N5
  ScalarMul-0-only, N6 Contract -> S7 rejects H, N7
  Permute -> S7 rejects SWAP, N8 unknown opcode, N9 wrong
  header version)

Benchmark (informational, CPU time via System.CPUTime):
lower 10000 MatMul ops -> 20000 gates in 5026399000 CPU
picoseconds (~5.03 ms CPU; first run 6136925000 ps, second
run 5243039000 ps, clean rebuild 5026399000 ps -- varies
run to run; reported as observed, not as a stable figure).

## 6. Liquid refinements

`liquid` 0.8.10.7 on OmegaPirtm.hs (same flags as the GHC
build, fixpoint in PATH, LANG=C.utf8): **LIQUID: SAFE (11
constraints checked)**, exit 0, no errors or warnings in
the log (/tmp/s6-liquid.log).

Refinements verified:
- `lowerMatMul` / `lowerAdd` -> `{v:[PirtmGate] | len v == 2}`
- `lowerContract` -> `{v:[PirtmGate] | len v == 3}`
- `encodeGate` -> `{v:String | len v > 0}`
- `pirtmEncode` -> `{v:String | len xs == 0 || len v > 0}`
  (empty in iff empty out)
- `requireNonEmpty` -> `Either PirtmError {v:[PirtmGate] | len v > 0}`

The Boolean-gate invariant ("every gate in a MatMul/Add/
ScalarMul lowering is lowerable by Bdd.gateToBdd") is
runtime-checked, NOT Liquid-checked, and is recorded as
such (not weakened to get SAFE): a recursive boolean
measure over [PirtmGate] does not verify in this Liquid
version (the measure's own defining equation fails), and
reflection fails with "Unbound symbol is$..." on the
datatype constructors (the same reflection limitation
recorded in PUEIR-009 for data-type deconstruction). The
invariant IS established by execution instead: the driver
checks gatesAreBoolean for every Boolean program, and the
S6 -> S7 handoff runs Bdd.gateToBdd on every gate of the
S6 output (4/4 accepted). A rejected attempt log is kept
in the module header comment and in /tmp/s6-liq-test*.log
(measure-form: LIQUID: ERROR parse; measure-as-function:
UNSAFE on the recursive measure; reflect + --ple: ERROR,
unbound is$ symbols).

## 7. Seal

S6 output sealed with OmegaSeal (native SEDP-002 SHA-256,
canonical length-prefixed encoding): sealStage 6 genesisSeal
payload "pirtmCompile:PASS" policy 1 worldDigest
c3e78ce0...7834 (the saved Poplog world image digest, same
value as OmegaCompiler.omegaWorldDigest).
Example seal for "C0,2;C1,2;C2,0;C3,0":
  d882e413d2f5db174142b91529517d09c5431cfbfabf7096271da4f4f3e2a1f3
Verified by recomputation (verifySeal True); a corrupted
hash is rejected. Deterministic across runs and rebuilds.

## 8. Recursion audit (this module only)

DIRECT_RECURSION = 0. No top-level function in OmegaPirtm.hs
or OmegaPirtmDriver.hs calls itself by name (verified by
grep over code lines; apparent hits are string literals in
error messages -- "pirtmStage: ..." -- and comment mentions).
The module call graph is acyclic: pirtmEncode -> encodeGate;
stagePirtm -> pirtmStage; pirtmStage -> decodeBoundary /
lowerProgram / requireNonEmpty / pirtmEncode; lowerProgram
-> lowerTensorOp; decodeBoundary -> decodeOps / parseNat /
splitOn; no 2-cycles.
TRANSITIVE_RECURSION = YES, through reused code only:
base library combinators (map, foldl', foldr, traverse,
concatMap, concat, find, and) are recursive in base itself
(not counted as Omega code, per the acceptance convention),
and OmegaSeal.verifySeal -> Sha256.sha256Hex ->
Sha256.chunksOf (recursive) and schedule's local go
(recursive). Bdd.gateToBdd (called by bddEquivalence in the
handoff) is a non-recursive case. No recursive function is
defined in this module.

## 9. Accounting

SOURCE_PROVENANCE: sovereign-utqc sovereign-pirtm lib.rs,
pinned head 1071e10357339c28f8443c98d6c456a7d1715812, read
as plain text; no Rust file copied/imported/executed.
TYPED_INPUT: Artifact 'Boundary, payload
"PIRTMv1|n=<num_tensors>|<op>;<op>;..." (strict decoder).
TYPED_OUTPUT: Artifact 'PIRTM, payload gate sequence
"X<n> / C<c>,<t> / H<n> / S<c>,<t>" separated by ';'.
NATIVE_EXECUTION: GHC 8.10.7, base only, driver 43/43
exit 0; clean rebuild exit 0, 0 warnings.
DIFFERENTIAL_TESTS: 12/12 against the 8 Rust #[test]
vectors as read from source (Rust NOT RUN, no toolchain).
LIQUID_REFINEMENTS: SAFE, 11 constraints checked (exact
per-op gate counts, non-empty encodings, non-empty lowered
sequence). Boolean-gate invariant runtime-checked, not
Liquid-checked (measure/reflection limitation, §6).
S5->S6 HANDOFF: NOT CONNECTED -- the parallel S5 worker
defines the Boundary output as a lattice certificate
(`boundary:v1|seed=...|anchor=...|orbit=...|total=12288|
orbits=[...]|free=...`), not a tensor program; this stage's
input contract is a tensor program (`PIRTMv1|n=...|...`).
An S5->S6 adapter (lattice certificate -> tensor program)
is outstanding work, not done here; no mapping is invented.
DETERMINISM_CHECKS: 2/2 (payload and seal bit-for-bit;
same seal across clean rebuild).
SHA256_SEAL: d882e413...e2a1f3 (OmegaSeal, stage 6,
genesis prev, "pirtmCompile:PASS", policy 1, world digest
c3e78ce0...7834); verifies by recomputation.
NEGATIVE_CONTROLS: 9/9 rejected by real failure paths.
DIRECT_RECURSION: 0. TRANSITIVE_RECURSION: yes, via base
combinators and Sha256.chunksOf / schedule go only.
BENCHMARK_RESULTS: 10000 MatMul ops -> 20000 gates in
5026399000 CPU picoseconds (clean-rebuild run; varies
run to run, see §5).
RUST_FIXTURES_EXECUTED: 0 (no toolchain; NOT RUN).
NEW_APPLICATION_DEPENDENCIES: 0.
S6->S7 HANDOFF: PASS 4/4 (Boolean programs lower via
bddEquivalence); Contract/Permute outputs honestly
rejected by S7 (L1/L2), counted as negative controls.
ACCEPTANCE_STATUS: DEADLOCK (unchanged).
