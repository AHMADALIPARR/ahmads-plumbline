# PUEIR-003 — Algebraic Closure

Parent authority: PUEIR-001. Governance: SEDP-001 through SEDP-006.
Dependency authority: ZDRDG-001.
Workspace: isolated, `pueir-003/` under the Plumbline goal workspace.
The PUEIR-001 kernel is preserved untouched; this work adds modules
on top of it (Pueir3.*), it does not rewrite the parser, evaluator,
accounting engine or existing circuit infrastructure.
No repo edits in this workspace. No Python. No subagents. No cron.
No unauthorized downloads. No new application dependencies.

## What was resolved

### 1. T-dagger algebra

No T-gate matrix exists anywhere in the repository: Gates.hs and
Turing.go define only the gate names and codes (T = 5, TGate = 7).
The convention used here is the standard one, explicitly identified
as an adopted convention, not recovered original functionality:
T = diag(1, exp(i*pi/4)), S = diag(1, i), Z = diag(1, -1).
Phases are exact integer exponents k mod 8 of exp(i*k*pi/4); no
floating point is used in any identity check.

Verified by execution (exact phase arithmetic):
- T^8 = I
- T-dagger = T^7
- T-dagger * T = I
- T * T-dagger = I
- T^2 = S, S^2 = Z, S^4 = I
- inverse(inverse(U)) = U, inverse(U compose V) = inverse(V) compose inverse(U)
  on a sample unitary circuit (H, CNOT, T, Rz, SWAP)
- invertGate rejects Measure and ControlledU (no recorded semantics)

reverse_geometry has no definition in the repository (only a Quipper
import in DemonHole.hs). The semantics used are the standard
circuit-reversal laws, verified algebraically on the supported gate
set; they are not claimed to be Quipper's source definition.

Lowering (exact matrix equality, not up-to-global-phase):
- T-dagger -> 7 T gates; S-dagger -> 3 S gates; Rz inverse -> Rz(-theta)
- H, CNOT, CZ, SWAP, Toffoli, Pauli X/Y/Z are self-inverse
- The Rz(-pi/4) alternative for T-dagger is NOT used: T = exp(i*pi/8) *
  Rz(pi/4), so that lowering is only valid up to a global phase
  exp(-i*pi/8), and it is recorded as such, not silently substituted.

Two representations, explicitly versioned:
- v1 (pueir-003-v1): inverse gates carried as Gate.gateInverse.
  Valid in the typed kernel, NOT Go-serializable.
- v2 (pueir-003-v2): lowered primitive gates only.

Logical gate count and logical depth are preserved separately from
lowered gate count and lowered primitive depth.

### 2. DemonHole N=2 closure

Full path executed: S-expression -> typed Haskell kernel ->
DemonHole recursion -> inverse-gate lowering -> native circuit
validation -> Go serialization -> binary decoding -> canonical
semantic comparison -> OpenQASM emission.

Fixture: g=1, beta=1/2, eps=1/1000 (theta-base 1/2, theta-cross 1/2).
- Logical: 26 gates, 2 T-dagger gates, 4 wires, depth 11
- Lowered: 38 gates, depth preserved separately, all Go-serializable
- Gate-count recurrence, derived from the implementation (not fitted):
  G(0)=0, G(1)=4, G(n)=4*S(n)+G(floor(n/2))+G(ceil(n/2))+3n,
  S(0)=S(1)=0, S(n)=3+2*S(n-1); verified by execution for n=0..4
  (0, 4, 26, 75, 148)
- Go round-trip verified in Haskell and independently in Go
  (GO_VERIFY2_PASS): complete gate records (38) and wire records (4)
  match the Haskell canonical list byte-for-byte, checksums verified,
  tampered frame rejected
- QASM: 16 t gates (7 per T-dagger + 2 scramble T), cx count equals
  the CNOT gate count
- Recursion trace preserved in output/demonhole-n2.trace

### 3. Validator reconciliation (PUEIR-002 section 5)

Demonstrated disagreement: Go rejects wire id 0 and a parameter on
CNOT; the Haskell kernel accepted both. Canonical contract: adopt
the stricter Go rules, because Go Turing is the binary serialization
authority — a record Go rejects cannot round-trip. The Haskell
kernel validator is preserved unchanged underneath. Duplicate-wire
detection is total (no Prelude.head crash, the Phase 14 defect).

### 4. Geometry recovery

Searched the whole repo (all .hs, .md, .dex, .svg, .txt, .ua, .lisp,
.rkt, excluding vendor/ and dist-newstyle/):
- b(r): ABSENT. Phi(r): ABSENT. Throat conditions: ABSENT.
  Embedding equations: ABSENT. Shape/redshift functions: ABSENT.
- r0, z(r): labels only, in docs/svg/wormhole-geometry.svg
  ("throat radius r0", Bezier curves, no values, no functions).
No geometric model was invented. 0 geometry obligations verified;
6 remain registered (GEO-001..006).

### 5. Native Dex integration

Compiler recovered, not rebuilt: the stack-built Dex executable
from the SEDP-006 execution workspace (attempt 4). The stack build
plan failed only at copy/register (missing static/index.js); the
executable was built and linked before that step and executes.
dex 0.1.0.0, upstream 25e2e389b90403ae2f8d67fb6d52f47d23c439ee,
SHA-256 f3a8a88e1b087bbe4046928e72e699cf8b6ad2d358a1ea0e03fdb735d55d491a,
133,856,600 bytes. Minimal expression 1 + 2 -> 3, exit 0.

Dialect gap (demonstrated by parse errors, originals untouched):
the repo Dex files use the older dialect (`def name (args) : Type`,
`let...in`, `<<`, Fin index arithmetic, `:` return types). The
recovered compiler (dex-lang main, 2024) requires
`def name(args) -> Type`, no `let...in`, no `<<`, no Fin arithmetic,
and `sum for i:(Fin n).` with a parenthesised binder type. The
canonical Dex expressions are therefore written in the recovered
compiler's current dialect, implementing the same operations as the
repo definitions, with the translation recorded per expression.
Adapted source is not counted as unmodified original execution.

Cross-backend results (Dex Float32, tolerance 1e-6):
- Rule 90: match (all 8 neighbourhoods, left XOR right)
- Rule 30: match (all 8 neighbourhoods, left XOR (center OR right))
- Matrix composition [[1,2],[3,4]] . [[5,6],[7,8]] = [[19,22],[43,50]]: match
- Kronecker product: match (4-index form, flattened)
- Bell-state preparation: match ([0.7071068, 0, 0, 0.7071068])
- Game of Life: Dex mooreStep returns its input unchanged (identity
  placeholder, executed). The Haskell Life step on the same blinker
  gives the horizontal blinker. MISMATCH, recorded as the result.
  5 of 5 comparable cases match; life is excluded from that count.

Periodic-ring generations (Haskell reference, ring width 11):
Rule 30 and Rule 90 generations both match the independently
computed expected states. The adapted Dex generations reported in
the other chat are shifted by one position relative to those states;
that discrepancy is being reconciled in the other chat, not here.

### 6. Liquid Haskell integration

Verifier NOT available, recorded honestly:
- Z3 4.8.12 installed and verified
- liquidhaskell-0.8.10.7.1 library present in the cabal store
- liquid-fixpoint-0.8.10.7 source unpacked; its build log ends
  mid-build (no FIXPOINT_BUILD_EXIT in this workspace)
- The only fixpoint binary on disk is a Mach-O (macOS) executable,
  dated 2021-11-05, which cannot execute on Linux
- No `liquid` executable exists
No new build was started here; the fixpoint build loop belongs to
the separately authorized toolchain chat.
185 annotations enumerated (GameOfLifeBinder 173, CNOTTheorem 7,
WorkBudget 5): 169 function specs, 4 predicates, 6 refinement
types, 2 LIQUID options, 4 other. 0 obligations discharged.
Expression type checking is not refinement verification and is not
counted as such.

### 7. Independent verification

The kernel was replayed from a clean rebuild (all .o/.hi removed,
PUEIR-001 harness 50/50, exit 0). The Go cross-check is independent
(Go, original Turing.go code, exit 0). No independent verifier of
the full kernel has run. Acceptance stays DEADLOCK.

### 8. Host note

During this work the VM was replaced: apt-installed Go, Z3 and
libgmp.so (linker name) were absent, and a system OS-intent replay
restored Go 1.22.2, Z3 4.8.12 and libgmp.so. A local symlink
`lib/libgmp.so -> libgmp.so.10` was created as a workaround before
the replay restored the real file; it is not part of the code and
is not included in the PR.

## Results

```
T_DAGGER_SEMANTICS_VERIFIED=yes
DEMONHOLE_N2_ROUNDTRIP=yes
LOGICAL_GATE_COUNT=26
LOWERED_GATE_COUNT=38
COMPLETE_BINARY_RECORDS_VERIFIED=yes
DEX_NATIVE_EXECUTIONS=6
CROSS_BACKEND_ARRAY_MATCHES=5 of 5
LIQUID_VERIFICATION_CONDITIONS=185
LIQUID_OBLIGATIONS_DISCHARGED=0
GEOMETRY_OBLIGATIONS_VERIFIED=0
NEGATIVE_CONTROLS_EXECUTED=9
NEGATIVE_CONTROLS_REJECTED=9
REGRESSION_FAILURES=0
NEW_EXTERNAL_DEPENDENCIES=0
INDEPENDENT_VERIFIER_EXIT=UNKNOWN
ACCEPTANCE_STATUS=DEADLOCK
```

Full report: output/report.txt
