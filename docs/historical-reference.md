# Historical reference

Root README production documentation was frozen at [`29dce6b`](https://github.com/AHMADALIPARR/ahmads-plumbline/blob/29dce6b5476802d29cf08cae21375c11845461e6/README.md). This appendix relocates legacy reference sections from that exact tree; it neither grants new proof credit nor changes historical source, code, or license terms. See the [current README](../README.md) for actual native qualification, benchmarks and reproduction.

| Original baseline lines | Relocated reference |
|---|---|
| 359–366 | Original project introduction and copyright |
| 483–507 | Original V1 directory tree |
| 1149–1213 | Original source inventory |
| 1688–1907 | Legacy subsystem reference previously filed under Licensing |

## Original introduction

Persistent symbolic kernel · exact polynomial calculus · PUEIR/Omega compiler · ATS / Liquid Haskell verification · native Lisp, Smalltalk and Poplog worlds

Dense committed-choice parallel-logic runtime · symbolic quantum-circuit DSL · Liquid Haskell refinements · Quipper circuits · SYK/wormhole module

**Maintainers.** Ahmad Ali Parr, Jessica Westerhoff, SnapKitty Research Lab.<br>
**Copyright.** 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.<br>
**Dual license.** SNAPKITTY OPAQUE SOURCE LICENSE v1.0 or GNU Affero General Public License v3.0.<br>
See [LICENSE](../LICENSE) · [LICENSE-AGPL-3.0.txt](../LICENSE-AGPL-3.0.txt)

## V1 directory tree

```text
ahmads-plumbline/
├── kernel/             logic, knowledge, inhibition, fitness,
│                       world, symbolic, calculus
├── compiler/           pueir/{frontend,kernel,closure,native,stages,common}
│                       omega, scala
├── verify/             linear, contracts, refinement, omega, governance
├── runtime/            cli, native, orchestrator, panic, poplog, vortex
├── array/dex/          original sources and validation
├── quantum/            circuits, qasm, utqc
├── research/           plumbline-005 (persistent authority)
├── tests/              native regression and fixtures
├── evidence/           native results, manifests, historical records
├── archive/            original sources and milestone snapshots
├── docs/               architecture, mathematics, diagrams and FFI
├── mk/                 kernel.mk, runtime.mk, verify.mk
├── nix/                optional development shell
├── .github/            existing workflow
├── Makefile
├── VERSION
├── ahmads-plumbline.cabal
├── cabal.project
├── README.md
└── LICENSE / LICENSE-AGPL-3.0.txt
```

## Original source inventory

The original source inventory is preserved below with relocated paths. The complete current V1 inventory and source-lock ledger are linked in Section 2.

| Path | Language | Role |
|------|----------|------|
| `.github/workflows/ci.yml` | YAML | Build and compile jobs |
| `LICENSE` | text | Opaque license |
| `LICENSE-AGPL-3.0.txt` | text | AGPLv3 |
| `ahmads-plumbline.cabal` | Cabal | Package definition |
| `cabal.project` | Cabal | Project configuration |
| `runtime/cli/Main.hs` | Haskell | Executable entry |
| `verify/linear/affine_stack.dats` | ATS | Affine stack |
| `verify/linear/linear_proofs.dats` | ATS | Linear stack, arena, goal |
| `verify/linear/linear_proofs.sats` | ATS | Static signatures |
| `runtime/native/boyer_moore.c` | C | Boyer–Moore |
| `runtime/native/dense_parlog.c` | C | Arena and scheduler |
| `runtime/native/raw_gc.c` | C | Mark-sweep |
| `runtime/native/raw_gc.h` | C | Term type |
| `docs/architecture.md` | Markdown | Boundaries |
| `docs/art/ready_mask_wave.py` | Python | ASCII generator |
| `docs/art/ready_mask_wave.txt` | text | Generated art |
| `docs/ffi-contracts.md` | Markdown | FFI matrix |
| `docs/svg/qubit-entanglement.svg` | SVG | Bell circuit |
| `docs/svg/wormhole-geometry.svg` | SVG | Wormhole embedding |
| `docs/theorems.md` | Markdown | Theorem index |
| `nix/flake.nix` | Nix | Dev shell |
| `quantum/qasm/manifold_colorcode_qec.qasm` | OpenQASM | Color-code library |
| `quantum/qasm/manifold_steane_qec.qasm` | OpenQASM | Steane manifold |
| `quantum/qasm/manifold_surface17_qec.qasm` | OpenQASM | Surface-17 manifold |
| `compiler/scala/QiskitTranspiler.scala` | Scala | Header processor |
| `archive/upstream/haskell/AhmadsPlumbline/DemonHole.hs` | Quipper | DemonHole circuit |
| `archive/upstream/haskell/DenseFFI.curry` | Curry | External declarations |
| `compiler/pueir/frontend/DenseMorph.hs` | Haskell | Linear morph |
| `archive/upstream/haskell/DenseParlog.curry` | Curry | Dense-word sketch |
| `array/dex/original/CategoryTheory.dex` | Dex | Compose, id, tensor |
| `array/dex/original/CellularAutomaton.dex` | Dex | Elementary CA |
| `array/dex/original/EntanglementToLife.dex` | Dex | Measurement to Life |
| `array/dex/original/GameOfLife.dex` | Dex | Life front-end |
| `array/dex/original/LSystem.dex` | Dex | L-system rewrites |
| `array/dex/original/QuantumCA_APL.dex` | Dex | APL-style quantum CA |
| `array/dex/original/QuantumEntanglement.dex` | Dex | Bell, GHZ, CNOT |
| `archive/upstream/haskell/External_DenseFFI.hs` | Haskell | KiCS2 glue |
| `kernel/logic/qa5/proof-popped.txt` | text | Recorded output |
| `kernel/logic/qa5/qa5-reactive.lisp` | Lisp | Reactive sketch |
| `archive/upstream/haskell/LinearSGML.hs` | Haskell | Linear Boyer–Moore |
| `verify/refinement/Liquid/CNOTTheorem.hs` | Liquid | Concurrence refinement |
| `verify/refinement/Liquid/GameOfLifeBinder.hs` | Liquid | Life rules |
| `verify/refinement/Liquid/WorkBudget.hs` | Liquid | Landauer identity |
| `archive/upstream/haskell/Main.hs` | Haskell | Library demo |
| `kernel/logic/parlog/parlog.dtd` | DTD | Document structure |
| `compiler/pueir/frontend/QuantumDSL.hs` | Haskell | DSL and emitters |
| `compiler/pueir/frontend/QuantumToDense.hs` | Haskell | Gate to dense |
| `quantum/circuits/PUEIR/Circuits.hs` | Haskell + PUEIR | Native Bell and register-battery circuits |
| `archive/upstream/quipper-demos/` | Quipper | Preserved upstream-dependent drafts; not built |
| `archive/upstream/quipper/GameOfLifeCirc.hs` | Quipper | Life skeleton |
| `archive/upstream/quipper/SYK/Couplings.hs` | Quipper | Seeded couplings |
| `archive/upstream/quipper/SYK/Hamiltonian.hs` | Quipper | SYK Hamiltonian |
| `archive/upstream/quipper/SYK/Majorana.hs` | Quipper | Majorana algebra |
| `archive/upstream/quipper/SYK/Scrambling.hs` | Quipper | Operator growth |
| `archive/upstream/quipper/SYK/ThermofieldDouble.hs` | Quipper | TFD preparation |
| `archive/upstream/quipper/SYK/TimeEvolution.hs` | Quipper | Trotter stub |
| `archive/upstream/quipper/SYK/WormholeCoupling.hs` | Quipper | Double-trace |
| `compiler/pueir/frontend/UA/uiee.ua` | UA | Source pipeline |


## Legacy subsystem reference

### Dense runtime contracts

`dense_alloc_var` increments `arena_top` and stores a `D_UNBOUND` word. No bound check is performed. The caller must remain below `MAX_TERMS`.

`dense_spawn` dereferences each input-mode argument. If the result is unbound and its index is less than 64, the corresponding bit is set in the wait mask. The slot is marked active and, if the mask is empty, ready.

`dense_bind` stores a `D_VAR` word. If the variable index is at least 64 the function returns. Otherwise it clears the bit in every waiting goal and promotes goals whose masks become zero.

`dense_next_ready` returns the lowest set bit of `ready_mask` or `-1` and clears that bit from both masks.

### Example bind trace

```text
Initial: ready_mask = 0b0001, active_mask = 0b0011
Bind var 2 on slot 1
  wait_mask[1] &= ~(1<<2) → 0
  ready_mask |= (1<<1)
Result: ready_mask = 0b0011
```

### Term word layout

```text
63                          3 2 0
┌───────────────────────────┬───┐
│         payload (61)      │tag│
└───────────────────────────┴───┘
```

Tag 0 = `D_INT`, 1 = `D_VAR`, 2 = `D_UNBOUND`.

### Goal slot layout

```text
┌──────────┬──────────────────┬───────┬────────────┐
│ pred_id  │ args[0..3]       │ arity │ wait_mask  │
│ 32 bit   │ 4 × 32 bit       │ 8 bit │ 64 bit     │
└──────────┴──────────────────┴───────┴────────────┘
```

Arity is at most 4. The wait mask tracks only variables with index less than 64.

### Scheduler transitions

```text
SPAWN ──► ACTIVE
  │
  ├─ wait_mask = 0 ──► READY
  │
  └─ wait_mask ≠ 0 ──► WAITING
         │
         │ bind clears bit
         ▼
      wait_mask = 0 ──► READY
         │
         │ next_ready
         ▼
      INACTIVE
```

### Quantum DSL algorithms

`partitionSections` scans for the first occurrence of `FibSeq`, then `include`, then `namespace`. The four slices are passed to `lowerSec`. The algorithm is linear in the number of lines.

`unrollGate` expands a `QLoop` by applying the function to every integer in the closed range and concatenating the results. The expansion is recursive. Output size is proportional to the product of the loop bounds.

`QInit` of four equal amplitudes emits two Hadamard gates. Other initializations become comments.

### OpenQASM emission example

```qasm
// Circuit: Pipeline_Entangle_Collapse
OPENQASM 3.0;
include "stdgates.inc";
qubit[2] q;
bit[2] c;

h q[0];
h q[1];
cx q[0], q[1];
if (deg > 0.707) {
  c[0] = measure q[0];
  c[1] = measure q[1];
}
```

### DemonHole derivation

Base-case angle: `θ = g β`.<br>
Cross-coupling angle: `θ = g / N`.

At level `ℓ` the cross-coupling applies `N / 2^ℓ` GJW gates. The sum over levels is `O(N)`. Scrambling adds a further linear term.

```text
invoke_demon_hole_rec(N)
  ├─ scramble(N)
  ├─ invoke(N/2 left)
  ├─ invoke(N/2 right)
  ├─ cross-couple(N)
  └─ unscramble(N)
```

### Liquid expansions

```text
L = k_B T ln(2)
W_prep = L
W_sort = −L
W_erase = −L
α² = L / (ℏω)
W_battery_extract = −L
W_net_incl_prep = −2L
```

For the Bell state:

```text
a00 × a11 − a01 × a10 = 1/2  ⇒  C = 1
```

The source uses the decimal approximation `0.7071067811865476`.

A cell is born with exactly three live neighbours. A live cell survives with two or three. All other cases die. The neighbour count is the sum of eight cells.

### ATS resource transitions

```text
lin_stack(n) ──lin_push──► lin_stack(n+1)
lin_stack(n+1) ──lin_pop──► (int, lin_stack(n))
lin_stack(n) ──lin_drop──► void
```

`theorem_push_pop` composes push and pop. The type checker verifies length restoration.

### Dex algorithms

The outer product applies a binary operator to every pair of elements. The scan computes the prefix reduction by re-folding on every step and is therefore quadratic. The array-parallel CNOT swaps amplitudes at indices 2 and 3. `prepareBell` starts from the zero state, applies `hadamard0`, then `cnot`, and yields `bellPhiPlus`.

### Memory ownership

| Resource | Owner | Lifetime | Free |
|----------|-------|----------|------|
| Dense arena | C static | Process | Never |
| Raw GC heap | C | Until collect | Sweep |
| Linear buffer | Haskell `LinBuf` | `withLinBuf` | Exact once |
| Curry indices | Caller | Until bind | N/A |

### FFI call graph

```text
morphGoalsDense
  └─ c_dense_spawn
       └─ dense_spawn (C)

cDenseAllocVar (Curry)
  └─ external_d_C_cDenseAllocVar
       └─ c_dense_alloc_var (C)
```

### QEC slices

Steane logical `i`: `q[7i:7i+6]`.<br>
Surface-17 logical `i`: `q[9i:9i+8]`.

Named gates wrap the slice. A syndrome call is appended for CNOT.

### SYK coupling

```text
Majorana i ──J_{ijkl}── Majorana j,k,l
     │
     └── seed → linear congruential → uniform[-0.5,0.5] × scale
```

The values are uniform, not Gaussian. The same seed always produces the same list.

### Parser flow

```text
INPUT ──stripProlog──► TOKENS
  │
  ▼
parseNodes ──► SNode forest
  │
  ▼
lowerProgram ──► Program (modes + clauses)
```

Empty elements are `arg` and `var`. Unexpected forms raise errors.

### Complexity

| Component | Time | Space |
|-----------|------|-------|
| `dense_next_ready` | `O(1)` | `O(1)` |
| `dense_bind` | `O(w)` | `O(1)` |
| Emitter unroll | `O(output)` | `O(output)` |
| Parser | `O(input)` | `O(depth)` |
| L-system iterate | `O(length × steps)` | `O(length)` |

### Failure modes

| Component | Failure | Detection |
|-----------|---------|-----------|
| Dense | Out-of-range index | None |
| Parser | Missing program | Error string |
| Emitter | Large loop | Large output |
| Liquid | Undischarged refinement | Solver fail |
| ATS | Unconsumed linear | Type error |

### Platform

| Toolchain | Version | Status |
|-----------|---------|--------|
| GHC | 9.6+ | Required |
| Cabal | 3.0+ | Required |
| GCC | any | C sources |
| patscc | optional | ATS |
| Upstream Quipper | not required | Archival drafts only |
| Liquid | optional | Refinements |


The baseline remains the authority for the original line placement. The historical scope, citations, and native evidence were not requalified by this documentation-only change.
