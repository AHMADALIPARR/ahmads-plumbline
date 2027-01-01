# BOBS-Many-Voxel-Worlds — sovereign symbolic recovery

Upstream: [SNAPKITTYWEST/BOBS-Many-Voxel-Worlds](https://github.com/SNAPKITTYWEST/BOBS-Many-Voxel-Worlds),
`1650b4906d20fb0972eadae7b1ffb84d2cf4e268`, tree
`391d386a006ccc14cf7307dd2ac01e5116cfb3c0`.

This is a recovery of the whole estate, not only the MQS subdirectory.
It preserves 150 selected originals byte-for-byte, inventories all 164
tracked upstream files, and adds native symbolic ports without introducing
a new application dependency or active Python, Rust, Mercury, NASM, Julia,
or Quipper runtime. The historical sources are **not** executable entry points
for the new path. Source notices and the supplied MPL-2.0 LICENSE remain in
`original/`; the MIT metadata in original manifests is retained as written,
not silently relicensed. New derivative files use MPL-2.0.

The 14 upstream-only files comprise five hazard-lane paths, four binary
media assets (three character images and the MagicaVoxel viewer archive),
four ignore files and one workflow. They remain pinned in the upstream
inventory and are not required by the native gate. No Actions, external
service, package installation, private CAS source, or graphical asset
redistribution occurs. The original frontend build audit was executed on
the upstream checkout with its assets; the imported source-only frontend
has native Node model tests but is not a complete graphical distribution.

## Native paths

| Original lane | Reconstructed path | Scope |
|---|---|---|
| Guppy Python resource tracking and QIR | Existing Go PUEIR S-expression parser, Turing records and gate-job frame | Versioned references, exact gate names, fresh allocation, reset, borrow, terminal measurement; validation, not physical no-cloning proof |
| Quipper and Yao shared QIR | Go legacy QIR adapter, exact gate namespace | Bell fixtures share an identical authenticated-by-digest gate frame (not a signature) |
| NASM quantum bridge | Haskell, existing PUEIR exact matrix and state operations | Quarter-turn genotype, expectation, CNOT entanglement, discrete mutation and mean, restricted exact amplitude damping |
| MQS Haskell braid and Rust braid description | Haskell exact cyclotomic coefficient arithmetic and fixed-state braid monad | Three-anyon, two-generator fusion representation only |
| Rust CouplingMap | Haskell exact symmetric sparse coefficients | Canonical unordered pair/field operations, finite ternary evaluation; no physical Hamiltonian synthesis |
| Rust sparse world and Mercury discrete actions | Prolog pure state terms and DCG | Bounded sparse voxel set/remove/radius queries, moves, collision and interaction on synthetic fixtures, ordered ticks; not persistent execution authority |
| Python Cartesian voxelization | Haskell integer/rational addresses and coordinate quantization | Mixed-radix encode/decode, clipping and exact error bound |
| Python uniform coupon recovery | Haskell exact rational expectation, variance, finite coverage counts | Uniform synthetic support; not a hardware estimate or empirical molecular validation |
| Python .vox emitter | Go standard binary encoding from symbolic QIR | Legacy palette and bounded coordinate layout; no sealed status inferred |
| QASM | Existing PUEIR Haskell emitter | Bell and Grover unitary prefixes, no external compiler acceptance credited |
| JS world model | Original Node standard-library tests | Nine model-level cases, no browser rendering |
| Original Coq/Lean contracts | Separate revised Coq and Lean modules | Compile/audit true scoped statements and preserve original errors |

### Remaining lanes

The 39 original Python files include tests, examples and external ML/QPU
adapters. Not every Python function has been ported. The original
Granite/Torch/Qiskit stacks, AOQD, agent cognition policies, nonlinear
dynamics, sparse-preparation heuristics, general noisy measurement,
nonuniform recovery, metrics, and UI transports remain historical or
require independent symbolic migration. No substitute LLM or quantum
simulator was introduced. Rust's physical growth/ER=EPR, inverse Hamiltonian
and GJW heuristics are unadmitted, as are its stochastic Gumbel-Softmax,
full octree performance, agent pipeline, and cryptographic ledger interfaces.
Use the existing Plumbline ATS and World Tick rather than an alternative
registry or journal. The Prolog port covers discrete actions only; Mercury
continuous movement, entity/object lifecycle, gateway, and atomic snapshot
restoration have not yet been ported. Original Prolog audit claims and
Yao's full circuit execution remain source-preserved, not qualified.
The original Swift/Metal/C# host paths and remote Three.js rendering have
not been run. See `dispositions.tsv` for all upstream paths and
`migration.tsv` for implementation status by lane.

## Symbolic Guppy, Quipper and JCL

Example source, using the existing PUEIR S-expression parser:

```lisp
(guppy (qubits 2)
  (ops (h (0 0))
       (cx (0 1) (1 0))
       (measure (0 2))
       (measure (1 1))))
```

Operand pairs are (wire-index generation). All allocated resources must
ultimately be measured in this closed-circuit contract; reset replaces the
resource and barrier borrows. Gate and measurement arity, generation,
distinctness and bounds are checked before changing the local state.
Arbitrary rotations are not admitted as exact. The old Guppy Python
program marks the initial handle consumed after the first gate; the
new versioned-reference check also rejects leaked successors and stale
references. This is a revised structural contract, not a claim that all
upstream Python behavior is equivalent.

`--mqs-guppy INPUT.sexp` returns QIR with the original Guppy depth/T-count
convention. `--mqs-qir INPUT.json` accepts bounded flattened
Quipper/Guppy/Yao gate tapes with terminal measurement, rejecting unknown
fields, duplicate object keys, unsupported gates, or out-of-order
classical outputs. Explicit distinct leading zero resets may be omitted
from the unitary prefix, but remain in QIR; mid-circuit resets are rejected
for this projection. The original resource estimate is returned separately.
Measurement destinations never disappear into the gate frame. A successful
frame contains the original numeric gate opcodes, ordered operands, and
the existing domain-separated digest; bytes are returned as base64.
Frame readback and altered-frame rejection are checked. **UNADMITTED** is
always the authority. No JCL control-opcode execution, scheduler, physics,
nor ATS commitment is asserted here.

The original Quipper Haskell tape builds natively using GHC's bundled
mtl package. Its original `toIR` rejects the Bell example because the
classical counter is not updated by measure. The corrected Go adapter
validates each classical destination explicitly. It does not weaken the
original failure or pretend the original Haskell frontend passed.

## Mathematical obligations

The original numeric Fibonacci compiler applies the same F-conjugated
R matrix for every generator index. Its distinct-index collision is
preserved as an observed counterexample. In a three-anyon model, put
`z = exp(i*pi/5)`, `a = z + z^-1 - 1 = phi^-1`.
The diagonal change of basis `D=diag(1,sqrt(a))` removes the square
root from F via `F'=D^-1 F D=[[a,a],[1,-a]]`, with metric
`G=D^*D=diag(1,a)`. Work exactly in the polynomial quotient
`Z[z]/(z^4-z^3+z^2-z+1)`. Generator 1 is R, generator 2 is F' R F'.
Check F involution, braid relation, inverse words, and weighted metric
preservation. The original Haskell BraidMonad's polymorphic instances
do not typecheck; the revised monad separates the fixed state from
the generic result and emits an independent local event trace.
There is no proof of arbitrary-dimensional anyon dynamics or topological
error correction. The separate native Fortran phase research is not
replaced by this exact matrix model.

Original Coq fails before the strict fidelity claim (unknown Rexp).
Even after the naming/import issue, that particular inequality compares
an expression strictly to itself. The original area record also
quantifies over all positive G with one fixed area, inconsistent for
positive entropy. The revised separate Coq module proves the strict
inequality obstruction, model equality, modeled exponential limit,
universal-area obstruction, fixed-parameter area, and signed-noise
counterexample and conditional inequality. It reports standard-library
classical real assumptions; no new project axioms or admissions.

Original Lean fails on undeclared imports and syntax/types, among other
diagnostics. The separate Std-only Lean file proves mixed radix quotient
and remainder, roundtrip and injectivity, and signed-noise counterexample
and nonnegative variant. Lean prints its standard foundation dependencies.
Neither source is replaced, and the revised theorems confer no credit
on the physical/hardware claims or original formalization.

## Reproduce

```sh
make check-mqs-recovery MQS_OUT=/tmp/mqs-run-fresh
```

Existing standard toolchain executables may be selected with
OMEGA_GO, GHC, SWIPL, COQC, LEAN and NODE. GHC_LIBRARY_DIR is optional
for a relocated toolchain. No Python, Cargo, NASM, Mercury, Julia or
external packages are invoked. Full original source identity, native
Go regression/vet, actual Haskell, Prolog, Coq and Lean, and original
frontend Node tests are part of the gate. Known original failures must
remain visible and revised contracts must separately return exit zero.

The artifact manifest hashes the mathematical canonical outputs, not
timestamps or performance data. All results are computational evidence
in synthetic environments. No speculative prediction becomes an
authoritative fact; the original ATS/WORM/World Tick boundaries remain
unchanged and G7 remains UNSEALED.
