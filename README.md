# Ahmad's Plumbline

Dense committed-choice parallel-logic runtime · symbolic quantum-circuit DSL · Liquid Haskell refinements · Quipper circuits · SYK/wormhole module

**Maintainers.** Ahmad Ali Parr, Jessica Westerhoff, SnapKitty Research Lab.  
**Copyright.** 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.  
**Dual license.** SNAPKITTY OPAQUE SOURCE LICENSE v1.0 or GNU Affero General Public License v3.0.  
See [LICENSE](LICENSE) · [LICENSE-AGPL-3.0.txt](LICENSE-AGPL-3.0.txt)

![Wormhole spatial geometry](docs/svg/wormhole-geometry.svg)
*Morris–Thorne embedding diagram. Labels \( r \), \( r_0 \), \( z(r) \). Theoretical geometry only.*

![Qubit entanglement circuit](docs/svg/qubit-entanglement.svg)
*H + CNOT circuit producing \( \lvert\Phi^+\rangle \). Bloch sphere inset.*

 Addendum: Game of Life demo (Haskell port)

```bash
cabal --config-file=/dev/null build all --offline
cabal --config-file=/dev/null run life-demo --offline
```

Blinker, generations 0-2 (period 2):

```
........
........
........
...###..
........
........
........
........

........
........
....#...
....#...
....#...
........
........
........

........
........
........
...###..
........
........
........
........
```

| Check | Observed | Result |
|-------|----------|--------|
| Blinker period 2 | gen 0 == gen 2 == gen 4 | True |
| Glider shift (1,1) after 4 gens | gen 4 == seed shifted (1,1) | True |
| Demo exit code | `cabal run life-demo` | 0 |

## Table of contents

1. [Technical Overview](#1-technical-overview)
2. [Repository Architecture](#2-repository-architecture)
3. [Mathematical Foundations](#3-mathematical-foundations)
4. [Complete Source Inventory](#4-complete-source-inventory)
5. [Parallel Logic Programming](#5-parallel-logic-programming)
6. [Dense Runtime](#6-dense-runtime)
7. [Memory Management](#7-memory-management)
8. [Curry and Haskell Integration](#8-curry-and-haskell-integration)
9. [ATS Linear and Affine Types](#9-ats-linear-and-affine-types)
10. [Quantum DSL](#10-quantum-dsl)
11. [Quantum Error Correction](#11-quantum-error-correction)
12. [Quipper Circuit Architecture](#12-quipper-circuit-architecture)
13. [DemonHole Geometry](#13-demonhole-geometry)
14. [SYK Quantum Physics](#14-syk-quantum-physics)
15. [Dex Array Parallelism](#15-dex-array-parallelism)
16. [Quantum Cellular Automata](#16-quantum-cellular-automata)
17. [LiquidHaskell Verification](#17-liquidhaskell-verification)
18. [Additional Language Systems](#18-additional-language-systems)
19. [Algorithms and Complexity](#19-algorithms-and-complexity)
20. [Build and Dependencies](#20-build-and-dependencies)
21. [Testing and Verification](#21-testing-and-verification)
22. [Public API and Symbol Index](#22-public-api-and-symbol-index)
23. [Reproducibility](#23-reproducibility)
24. [Licensing](#24-licensing)
25. [Quipper Turing Directory](#25-quipper-turing-directory)
26. [PUEIR and Omega Native Architecture](#26-pueir-and-omega-native-architecture)
27. [Plumbline Research](#27-plumbline-research)
28. [Persistent Symbolic Kernel](#28-persistent-symbolic-kernel)
29. [Native Dex Qualification](#29-native-dex-qualification)
30. [Semantic Verification](#30-semantic-verification)

---

## 1. Technical Overview

Ahmads-Plumbline is a multi-language formal-computation research repository. It implements three independent computational models that communicate only through explicit lowering passes and foreign-function boundaries.

| Model | Primary source | Communication |
|-------|----------------|---------------|
| Dense committed-choice logic | `cbits/dense_parlog.c` | Indices into static arena |
| Symbolic quantum circuits | `src/QuantumDSL.hs` | OpenQASM 3.0 text |
| Refinement and linear types | `src/Liquid/`, `ats/` | Local annotations |

**Entry points**

| Entry | Path | Role |
|-------|------|------|
| Cabal executable | `app/Main.hs` | Package entry point |
| Library demo | `src/Main.hs` | SGML, Oz stack, Parlog interpreter |
| Quantum lowering | `src/QuantumDSL.hs` | UA source to circuits |
| Dense morph | `src/DenseMorph.hs` | Sparse goals to dense slots |

No machine-checked proof of fault tolerance is present. Refinements, linear types, and runtime guards are local to their modules.

## 2. Repository Architecture

```mermaid
graph TD
  UA[src/UA/uiee.ua] --> DSL[src/QuantumDSL.hs]
  DSL --> QASM[qasm/*.qasm]
  DSL --> QTD[src/QuantumToDense.hs]
  QTD --> Dense[cbits/dense_parlog.c]
  Main[src/Main.hs] --> GC[cbits/raw_gc.c]
  Main --> Parlog[src/Parlog/parlog.dtd]
  Liquid[src/Liquid/] --> DSL
  Quipper[src/Quipper/] --> DSL
  Dex[src/Dex/] --> Liquid
  ATS[ats/] -.-> Dense
```

| Directory | Contents | Build status |
|-----------|----------|--------------|
| `app/` | Cabal executable | Built |
| `src/` | Haskell, Curry, Dex, Lisp, UA | Partial |
| `cbits/` | C runtime | Built |
| `ats/` | ATS linear proofs | Not linked |
| `qasm/` | OpenQASM circuits | Not compiled |
| `scala/` | Header processor | Not built |
| `docs/` | Architecture, theorems, SVGs | Documentation |
| `nix/` | Flake | Optional |

Inspection of the Haskell import lists shows no cycles. `QuantumToDense` imports `DenseMorph`. `DenseMorph` imports the FFI declarations. The DSL imports nothing from the dense runtime.

## 3. Mathematical Foundations

### Dense term representation

A `DWord` is a 64-bit word with a 3-bit tag in the low bits:

$$
w = (v \ll 3) \lor t, \qquad t \in \{0,1,2\}
$$

corresponding to `D_INT`, `D_VAR`, and `D_UNBOUND`. Payload extraction:

$$
\mathrm{word\_val}(w) = w \gg 3
$$

The arena holds `MAX_TERMS = 65536` words. Allocation is a bump pointer.

### Suspension mask

$$
v \in \mathrm{wait\_mask}(g) \iff \text{input-mode argument at } v \text{ is unbound}.
$$

Binding executes

$$
\mathrm{wait\_mask}(g) \leftarrow \mathrm{wait\_mask}(g) \land \lnot(1 \ll v)
$$

then promotes if the mask becomes zero. After every public operation `ready_mask ⊆ active_mask`.

### Simplified concurrence

$$
C = 2 \lvert a_{00} a_{11} - a_{01} a_{10} \rvert.
$$

The constant Bell state yields \( C = 1 \).

### Landauer work budget

$$
W_{\mathrm{net\ incl\ prep}} = -2\, k_B T \ln 2
$$

under the sign conventions of `coherentDemonWorkPerBit`.

### QEC resource counts

| Variant | \([[n,k,d]]\) | Data / logical | 256 logical | Ancillas |
|---------|-------------|----------------|-------------|----------|
| Steane | [[7,1,3]] | 7 | 1792 | 6 |
| Surface-17 | [[9,1,3]] | 9 | 2304 | 8 |
| Color 6.6.6 \(d=3\) | [[7,1,3]] | 7 | 1792 | flag |
| Color 4.8.8 \(d=5\) | [[17,1,5]] | 17 | 4352 | flag |

## 4. Complete Source Inventory

| Path | Language | Role |
|------|----------|------|
| `.github/workflows/ci.yml` | YAML | Build and compile jobs |
| `LICENSE` | text | Opaque license |
| `LICENSE-AGPL-3.0.txt` | text | AGPLv3 |
| `ahmads-plumbline.cabal` | Cabal | Package definition |
| `cabal.project` | Cabal | Project configuration |
| `app/Main.hs` | Haskell | Executable entry |
| `ats/affine_stack.dats` | ATS | Affine stack |
| `ats/linear_proofs.dats` | ATS | Linear stack, arena, goal |
| `ats/linear_proofs.sats` | ATS | Static signatures |
| `cbits/boyer_moore.c` | C | Boyer–Moore |
| `cbits/dense_parlog.c` | C | Arena and scheduler |
| `cbits/raw_gc.c` | C | Mark-sweep |
| `cbits/raw_gc.h` | C | Term type |
| `docs/architecture.md` | Markdown | Boundaries |
| `docs/art/ready_mask_wave.py` | Python | ASCII generator |
| `docs/art/ready_mask_wave.txt` | text | Generated art |
| `docs/ffi-contracts.md` | Markdown | FFI matrix |
| `docs/svg/qubit-entanglement.svg` | SVG | Bell circuit |
| `docs/svg/wormhole-geometry.svg` | SVG | Wormhole embedding |
| `docs/theorems.md` | Markdown | Theorem index |
| `nix/flake.nix` | Nix | Dev shell |
| `qasm/manifold_colorcode_qec.qasm` | OpenQASM | Color-code library |
| `qasm/manifold_steane_qec.qasm` | OpenQASM | Steane manifold |
| `qasm/manifold_surface17_qec.qasm` | OpenQASM | Surface-17 manifold |
| `scala/QiskitTranspiler.scala` | Scala | Header processor |
| `src/AhmadsPlumbline/DemonHole.hs` | Quipper | DemonHole circuit |
| `src/DenseFFI.curry` | Curry | External declarations |
| `src/DenseMorph.hs` | Haskell | Linear morph |
| `src/DenseParlog.curry` | Curry | Dense-word sketch |
| `src/Dex/CategoryTheory.dex` | Dex | Compose, id, tensor |
| `src/Dex/CellularAutomaton.dex` | Dex | Elementary CA |
| `src/Dex/EntanglementToLife.dex` | Dex | Measurement to Life |
| `src/Dex/GameOfLife.dex` | Dex | Life front-end |
| `src/Dex/LSystem.dex` | Dex | L-system rewrites |
| `src/Dex/QuantumCA_APL.dex` | Dex | APL-style quantum CA |
| `src/Dex/QuantumEntanglement.dex` | Dex | Bell, GHZ, CNOT |
| `src/External_DenseFFI.hs` | Haskell | KiCS2 glue |
| `src/Franz/proof-popped.txt` | text | Recorded output |
| `src/Franz/qa5-reactive.lisp` | Lisp | Reactive sketch |
| `src/LinearSGML.hs` | Haskell | Linear Boyer–Moore |
| `src/Liquid/CNOTTheorem.hs` | Liquid | Concurrence refinement |
| `src/Liquid/GameOfLifeBinder.hs` | Liquid | Life rules |
| `src/Liquid/WorkBudget.hs` | Liquid | Landauer identity |
| `src/Main.hs` | Haskell | Library demo |
| `src/Parlog/parlog.dtd` | DTD | Document structure |
| `src/QuantumDSL.hs` | Haskell | DSL and emitters |
| `src/QuantumToDense.hs` | Haskell | Gate to dense |
| `src/PUEIR/Circuits.hs` | Haskell + PUEIR | Native Bell and register-battery circuits |
| `archive/quipper-demos/` | Quipper | Preserved upstream-dependent drafts; not built |
| `src/Quipper/GameOfLifeCirc.hs` | Quipper | Life skeleton |
| `src/Quipper/SYK/Couplings.hs` | Quipper | Seeded couplings |
| `src/Quipper/SYK/Hamiltonian.hs` | Quipper | SYK Hamiltonian |
| `src/Quipper/SYK/Majorana.hs` | Quipper | Majorana algebra |
| `src/Quipper/SYK/Scrambling.hs` | Quipper | Operator growth |
| `src/Quipper/SYK/ThermofieldDouble.hs` | Quipper | TFD preparation |
| `src/Quipper/SYK/TimeEvolution.hs` | Quipper | Trotter stub |
| `src/Quipper/SYK/WormholeCoupling.hs` | Quipper | Double-trace |
| `src/UA/uiee.ua` | UA | Source pipeline |

## 5. Parallel Logic Programming

**Source.** `src/Main.hs`, `src/Parlog/parlog.dtd`

### AST

```haskell
data TermAst = TInt Int64 | TNil | TVar String
data AtomAst = AtomAst String [TermAst]
data Clause = Clause { clHead :: AtomAst, clGuard :: [AtomAst], clBody :: [AtomAst] }
data Program = Program { progModes :: Map (String, Int) [Mode], progClauses :: [Clause] }
```

### Evaluation model

Committed choice: the first matching clause is selected. Body goals are spawned in AND-parallel. Shared variables suspend via dataflow.

```text
GOAL ──► MATCH CLAUSE ──► COMMIT ──► SPAWN BODY
                              │
                              ▼
                         DATAFLOW WAKEUP
```

### Parser

`stripProlog` removes comments and DOCTYPE. `parseNodes` builds a forest. `lowerProgram` extracts modes and clauses.

### Oz stack

`StackOp` is `Push` or `Pop`. `bindDataflow` binds under the heap lock and wakes registered threads. `awaitBound` suspends if unbound.

### Demo

Sample body: `pop`, `push 42`, `print`. The demo allocates a variable, pushes it as a root, evaluates, and collects.

## 6. Dense Runtime

**Source.** `cbits/dense_parlog.c`

### Goal table layout

```text
DENSE PARLOG RUNTIME
┌──────────────────────────────────────────────┐
│                  GOAL TABLE                  │
├──────────┬────────────┬──────────────────────┤
│ Slot     │ Wait Mask  │ State                │
├──────────┼────────────┼──────────────────────┤
│    0     │ 00000000   │ READY                │
│    1     │ 00000100   │ WAITING              │
│    2     │ 00000000   │ READY                │
└──────────┴────────────┴──────────────────────┘
                  │
                  ▼
          READY-MASK SCHEDULER
          (__builtin_ctzll)
```

*Illustrative layout. Actual masks are computed at runtime.*

### Operations

| Function | Effect |
|----------|--------|
| `dense_alloc_var` | Allocates unbound term |
| `dense_alloc_int` | Allocates integer term |
| `dense_spawn` | Computes wait mask, marks active/ready |
| `dense_bind` | Clears bit, promotes if mask empty |
| `dense_next_ready` | Pops lowest ready slot |
| `dense_drain_ready` | Drains up to N ready slots |

### Invariants

- `ready_mask ⊆ active_mask`
- Ready ⇔ wait mask = 0
- Waiting ⇔ active and not ready

### Runtime visualization

Rule: at time \( t \), slot \( i \) is marked if bit \( ((i + t) \bmod 16) \) is set; density follows a sine envelope.

```text
dense ready-mask  (16 slots, sine envelope)
t \i 0123456789012345
0    **#%@%#*=:.   .:
1    *#%@%#*=:.   .:*
2    #%@%#*=:.   .:**
3    %@%#*=:.   .:**#
4    @%#*=:.   .:**#%
5    %#*=:.   .:**#%@
6    #*=:.   .:**#%@%
7    *=:.   .:**#%@%#
8    =:.   .:**#%@%#*
9    :.   .:**#%@%#*=
0    .   .:**#%@%#*=:
1       .:**#%@%#*=:.
2      .:**#%@%#*=:.
3     .:**#%@%#*=:.
4    .:**#%@%#*=:.
5    :**#%@%#*=:.   .
6    **#%@%#*=:.   .:
7    *#%@%#*=:.   .:*
8    #%@%#*=:.   .:**
9    %@%#*=:.   .:**#
ready bits travel left-to-right; density ~ sin
rule: bit((i+t) mod 16) and sine envelope
```

Generator: `docs/art/ready_mask_wave.py`.

## 7. Memory Management

**Source.** `cbits/raw_gc.h`, `cbits/raw_gc.c`

### Term layout

```c
typedef struct Term {
    uint8_t marked;
    TermTag tag;
    struct Term *next_alloc;
    union {
        int64_t ival;
        struct Term *binding;
        struct { struct Term *head; struct Term *tail; } cons;
    } data;
} Term;
```

### Ownership diagram

```text
HASKELL / CURRY
     │ indices only
     ▼
DENSE ARENA (static, 512 KiB)
     │ separate
     ▼
RAW GC HEAP (mark-sweep)
     ▲
     │ explicit roots
     │
  DEMO (bracket push/pop)
```

Accessors (`term_tag`, `term_bind_var`, etc.) avoid `Storable` offsets. Roots must be pushed before allocation that may collect.

## 8. Curry and Haskell Integration

**Sources.** `src/DenseFFI.curry`, `src/External_DenseFFI.hs`, `src/DenseMorph.hs`

### Boundary

```text
CURRY (DenseFFI.curry)
     │ external declarations
     ▼
HASKELL (External_DenseFFI.hs)
     │ FFI + KiCS2 glue
     ▼
C (dense_parlog.c)
```

`morphGoalsDense` calls `c_dense_spawn`. The Curry side cannot spawn; it can allocate, bind, and poll.

## 9. ATS Linear and Affine Types

**Sources.** `ats/linear_proofs.dats`, `ats/affine_stack.dats`

```ats
dataviewtype lin_stack (n: int) =
  | LinNil (0) of ()
  | {n:nat} LinCons (n + 1) of (int, lin_stack (n))
```

`theorem_push_pop` restores length. `lin_drop` consumes remaining stacks. Not linked into Cabal.

## 10. Quantum DSL

**Source.** `src/QuantumDSL.hs`

### AST excerpt

```haskell
data QGate
  = QInit [Double] | QH Int | QRX Expr Int | QRY Expr Int | QRZ Expr Int
  | QCNOT Int Int | QCond String Double [QGate] | QMeas Int Int | QReset Int
  | QLoop Int Int (Int -> [QGate]) | QWhile String [QGate]
```

### Lowering pipeline

```text
UA SOURCE
  │ partitionSections
  ▼
FOUR SECTIONS
  │ lowerSec
  ▼
QCircuit AST
  │ toOpenQASM3 / emit*Gate
  ▼
OpenQASM 3.0 TEXT
```

Circuits emitted: `Pipeline_Entangle_Collapse`, `Fibonacci_Cantor_Phase_Oracle`, `QASM_Manifold_256`, `QSharp_ManifoldGreedyStep`.

## 11. Quantum Error Correction

| Variant | Slice width | Named gates |
|---------|-------------|-------------|
| Steane | 7 | `rx_logical`, `cx_logical` |
| Surface-17 | 9 | `rx_surface17`, `cx_surface17` |
| Color 6.6.6 d=3 | 7 | `rx_color666`, `cx_color666` |
| Color 4.8.8 d=5 | 17 | `rx_color488`, `cx_color488` |

`checkThreshold` returns the estimate \( 0.1 (p / p_{\mathrm{th}})^{(d+1)/2} \) or `Left`.

`dense_steane_decode` maps a 6-bit syndrome to packed error indices. `dense_steane_correct` is a placeholder.

## 12. Quipper Circuit Architecture

| Module | Path | Role |
|--------|------|------|
| Native circuits | `src/PUEIR/Circuits.hs` | Bell, measurement instructions, controlled register-battery coupling |
| Local PUEIR circuit algebra | `pueir/native/circuit/` | Checked gate construction and state-vector reference |
| Original drafts | `archive/quipper-demos/` and `src/Quipper/GameOfLifeCirc.hs` | Archival; not built |

The native Bell circuit uses H then control-first CNOT. See [the archival notes](archive/quipper-demos/README.md) for the old argument-order mismatch and the scope of the new operations.

## 13. DemonHole Geometry

**Source.** `src/AhmadsPlumbline/DemonHole.hs`

### Types

```haskell
data DemonState = DemonState { registerD :: [Qubit], registerSH :: [Qubit] }
data WormholeParams = WormholeParams { couplingG :: Double, betaTemp :: Double, errorEps :: Double }
```

### Circuit flow

```text
BOUNDARY REGISTER ──┐
                    ├──► SCRAMBLE ──► RECURSE ──► CROSS-COUPLE ──► UNSCRAMBLE
SHADOW HORIZON ─────┘
```

Base-case angle: \( g \beta \). Cross-coupling angle: \( g / N \). Base case applies GJW + swap.

## 14. SYK Quantum Physics

| Module | Path | Role |
|--------|------|------|
| Majorana | `src/Quipper/SYK/Majorana.hs` | Algebra |
| Couplings | `src/Quipper/SYK/Couplings.hs` | Seeded values |
| Hamiltonian | `src/Quipper/SYK/Hamiltonian.hs` | Structure |
| TimeEvolution | `src/Quipper/SYK/TimeEvolution.hs` | Stub |
| Scrambling | `src/Quipper/SYK/Scrambling.hs` | Growth proxy |
| ThermofieldDouble | `src/Quipper/SYK/ThermofieldDouble.hs` | TFD |
| WormholeCoupling | `src/Quipper/SYK/WormholeCoupling.hs` | Double-trace |

Couplings are uniform on a scaled interval, not Gaussian. `timeEvolve` is a single RZ per coupling. TFD is a product of two-qubit states.

## 15. Dex Array Parallelism

| Module | Path | Role |
|--------|------|------|
| CategoryTheory | `src/Dex/CategoryTheory.dex` | Compose, id, tensor |
| QuantumEntanglement | `src/Dex/QuantumEntanglement.dex` | Bell, GHZ, CNOT |
| LSystem | `src/Dex/LSystem.dex` | Rewrites |

`compose` is matrix multiplication. `tensor` is Kronecker. `prepareBell` yields `bellPhiPlus`. L-systems produce strings only.

## 16. Quantum Cellular Automata

| Module | Path | Role |
|--------|------|------|
| CellularAutomaton | `src/Dex/CellularAutomaton.dex` | Elementary CA |
| QuantumCA_APL | `src/Dex/QuantumCA_APL.dex` | Amplitude CA |
| EntanglementToLife | `src/Dex/EntanglementToLife.dex` | Measurement to Life |
| GameOfLife | `src/Dex/GameOfLife.dex` | Life front-end |

`qcaStep` does not preserve L2 norm. `measureThreshold` uses 0.5 by default.

The binder's Life runs as a Haskell demo: `dexStepFlat` now applies
the per-cell rules across the grid (it used to return its input
unchanged) and `life-demo` prints a blinker and a glider. See
the Addendum at the top. The Dex versions (`mooreStep`, `lifeStep`) are still identity
placeholders and need a Dex toolchain.

## 17. LiquidHaskell Verification

| Name | Source | Statement |
|------|--------|-----------|
| `theorem_cnot_entangle` | CNOTTheorem.hs | `calcDeg bellPlus == 1.0` |
| `netIsNegativeTwo` | WorkBudget.hs | `netInclPrep == -2 * landauer` |
| `nextState` | GameOfLifeBinder.hs | Birth / survival |

Work-budget expansion:

$$
\begin{align*}
W_{\mathrm{prep}} &= L, \\
W_{\mathrm{sort}} &= -L, \\
W_{\mathrm{erase}} &= -L, \\
W_{\mathrm{battery\ extract}} &= -L, \\
W_{\mathrm{net\ incl\ prep}} &= -2L.
\end{align*}
$$

Game-of-Life binder is approximately 950 lines; core logic is in `nextState`, `countNeighbours`, `stepCell`.

## 18. Additional Language Systems

**UA.** `src/UA/uiee.ua` contains InitState, CNOT, Entangle, CalcDeg, FibSeq, manifold step, and Q# ManifoldGreedyStep. Partitioned by `FibSeq`, `include`, `namespace`.

**Scala.** `scala/QiskitTranspiler.scala` extracts qubit register size and emits a normalized header.

**Lisp.** `src/Franz/qa5-reactive.lisp` is isolated.

**SGML.** `src/Parlog/parlog.dtd` defines the document structure. Parser does not validate against the DTD.

## 19. Algorithms and Complexity

| Operation | Complexity | Notes |
|-----------|------------|-------|
| `dense_next_ready` | \( O(1) \) | Count-trailing-zeros |
| `dense_bind` | \( O(w) \) | \( w \) waiting goals |
| Allocation | \( O(1) \) | Bump pointer |
| Dereference | \( O(c) \) | Chain length; no cycle detection |
| Emitter unroll | \( O(N) \) | After loop expansion |

Boyer–Moore builds bad-character (256) and good-suffix tables. LinearTypes wrapper frees buffers exactly once if the continuation terminates.

## 20. Build and Dependencies

```bash
cabal --config-file=/dev/null build all --offline
cabal --config-file=/dev/null test native-circuits --offline --test-show-details=direct
cabal --config-file=/dev/null run ahmads-plumbline --offline
cabal --config-file=/dev/null run life-demo --offline
```

The empty Cabal configuration prevents repository bootstrap on a fresh machine. The root Cabal library uses only GHC's `base` plus local C sources, compiled with `-O2 -Wall -Wextra`. Its `Quipper.Circuit` and `Quipper.Gates` module names resolve to the repository-owned PUEIR definitions. The Cabal project does not depend on upstream Quipper packages, the former `vendor/quipper-utils` tree (preserved at `5fdc225`), QuickCheck, or Liquid Haskell; the Liquid refinements remain available for separate verification.

Nix: `nix develop` provides shell with `ats2`, `gcc`, `gdb`, `opensp`, plus `sbcl` and `racket` on the recovery branch (`nix/flake.nix`; inputs unpinned, no `flake.lock`, Nix not verified on this host).

CI: Haskell job (GHC 9.6.6, Cabal 3.10) and C compilation job. No artifacts.

## 21. Testing and Verification

| Item | Source | Tool | Observed |
|------|--------|------|----------|
| C compilation | `cbits/*.c` | gcc | Local exit 0 (gcc 13.3.0); CI c-bits success on `b89cc4cd` |
| Cabal build | `.cabal` | cabal | Offline build uses the GHC boot package database |
| Game of Life demo | `app/LifeDemo.hs` | cabal | Blinker period 2 True, glider shift True, exit 0 (see the Addendum) |
| Liquid refinements | `src/Liquid/*.hs` | liquid | Not run |
| ATS linear types | `ats/*.dats` | patscc | Not run |
| QASM syntax | `qasm/*.qasm` | manual | Inspected |

The `native-circuits` suite exercises Bell amplitudes, measurement instructions, register-battery coupling and rejection of invalid circuit inputs.

## 21A. QA5 native symbolic recovery (branch `plumbline-recovery`)

Recovered, compiled and executed natively. Originals preserved
byte-for-byte: `src/Franz/qa5-reactive.lisp`
(sha256 `05326211…5562`) and `src/Franz/proof-popped.txt`
(sha256 `32df5741…ce26`). The mixed Lisp/Racket file was split into
`src/Franz/qa5-core.lisp` (Common Lisp) and
`src/Franz/qa5-reactive.rkt` (`#lang racket`, line 1). The Lisp engine
is not connected to the dense C runtime; no such connection is claimed.

```
  src/Franz/qa5-core.lisp  -- SBCL 2.2.9 --> resolution / QA5
  src/Franz/qa5-reactive.rkt -- Racket 8.10 --> reactive engine
        |                         |
        +-- normalised output ----+-- diff (parity)
  src/Franz/proof-popped.txt (preserved, historical trace invalid)
  docs/qa5-verified-trace.txt (separate verified Socrates trace)
```

| Check | Runtime | Passed | Failed | Exit |
|-------|---------|--------|--------|------|
| 01-27 regression | SBCL 2.2.9.debian | 27 | 0 | 0 |
| 01-27 regression | Racket v8.10 [cs] | 27 | 0 | 0 |
| Proof replay (7+7) | SBCL + Racket | 14 | 0 | 0 |
| Symbol interface v1 (7+7) | SBCL + Racket | 14 | 0 | 0 |
| Runtime parity (diff) | SBCL vs Racket | 1 | 0 | 0 |
| Poplog | not installed | 0 | 0 | 2* |

\* `make check-poplog` fails nonzero by design: no Poplog package
for Ubuntu 24.04, Poplog V16 requires a pre-5.8 kernel ABI and
`libncurses5`, neither available here (host kernel 6.8, x86_64).
SBCL results are not Poplog results.

| Target | Command |
|--------|---------|
| `check-lisp` | `sbcl --script src/Franz/check-qa5.lisp` |
| `check-racket` | `racket src/Franz/check-qa5.rkt` |
| `check-qa5` | both suites above |
| `check-proof-replay` | corrected Socrates replay, both runtimes |
| `check-symbol-interface` | symbol contract v1, both runtimes |
| `check-runtime-parity` | normalised-output diff |
| `check-poplog` | fails nonzero with the blocker above |

Corrected Socrates derivation (verified, both runtimes):
`C1 {ANIMAL(SOCRATES)}`, `C2 {¬ANIMAL(X), MORTAL(X)}`,
`C3 {¬MORTAL(SOCRATES)}` -> `R1 {¬ANIMAL(SOCRATES)} [X:=SOCRATES]`
-> `R2 {}` (empty clause). QA5 variant answers
`ANSWER(SOCRATES)`; ground query answers `ANSWER(YES)`.
The historical trace's clauses 4-5 are invalid and are not
reproduced; see `docs/qa5-verified-trace.txt` and
`docs/qa5-recovery-ledger.md`. Formal theorems checked: 0,
admitted proofs: 0; the suites are executable assertions, not
machine-checked proofs. Symbol interchange contract v1 is in
`docs/symbol-interface.md` (exact rationals, no float substitution,
geometric equivalence does not imply semantic equivalence).

## 22. Public API and Symbol Index

| Symbol | Location | Kind |
|--------|----------|------|
| `dense_alloc_var` | `cbits/dense_parlog.c` | function |
| `dense_bind` | `cbits/dense_parlog.c` | function |
| `dense_next_ready` | `cbits/dense_parlog.c` | function |
| `dense_steane_decode` | `cbits/dense_parlog.c` | function |
| `theorem_cnot_entangle` | `src/Liquid/CNOTTheorem.hs` | refinement |
| `netIsNegativeTwo` | `src/Liquid/WorkBudget.hs` | refinement |
| `theorem_push_pop` | `ats/linear_proofs.dats` | linear lemma |
| `checkThreshold` | `src/QuantumDSL.hs` | runtime guard |
| `ahmad_plumbline_udh` | `src/AhmadsPlumbline/DemonHole.hs` | circuit |
| `lowerToCircuits` | `src/QuantumDSL.hs` | function |
| `toOpenQASM3` | `src/QuantumDSL.hs` | function |
| `prepareBell` | `src/Dex/QuantumEntanglement.dex` | function |

## 23. Reproducibility

Dense runtime and quantum emitters are deterministic given inputs. Coupling generator is seeded and deterministic. Nothing is written to disk by the runtime. CI pins GHC 9.6.6; Nix flake does not.

## 24. Licensing

Dual-licensed under SNAPKITTY OPAQUE SOURCE LICENSE v1.0 and GNU Affero General Public License v3.0. Cabal declares AGPL-3.0-only. Every source file carries a Sovereign Leviathan Node License header citing both and the additional terms. Copyright 2026 SnapKittyWest, Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.

SPDX identifier `LicenseRef-Sovereign-Leviathan-SL-AGPL3-001` is a local reference. Additional terms text is not in the repository.

---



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

Base-case angle: \( \theta = g \beta \).  
Cross-coupling angle: \( \theta = g / N \).

At level \( \ell \) the cross-coupling applies \( N / 2^\ell \) GJW gates. The sum over levels is \( O(N) \). Scrambling adds a further linear term.

```text
invoke_demon_hole_rec(N)
  ├─ scramble(N)
  ├─ invoke(N/2 left)
  ├─ invoke(N/2 right)
  ├─ cross-couple(N)
  └─ unscramble(N)
```

### Liquid expansions

$$
\begin{align*}
L &= k_B T \ln 2 \\
W_{\mathrm{prep}} &= L \\
W_{\mathrm{sort}} &= -L \\
W_{\mathrm{erase}} &= -L \\
\alpha^2 &= L / (\hbar \omega) \\
W_{\mathrm{battery\ extract}} &= -L \\
W_{\mathrm{net\ incl\ prep}} &= -2L
\end{align*}
$$

For the Bell state:

$$
a_{00} a_{11} - a_{01} a_{10} = \frac{1}{2} \implies C = 1
$$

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

Steane logical \( i \): `q[7i:7i+6]`.  
Surface-17 logical \( i \): `q[9i:9i+8]`.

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
| `dense_next_ready` | \( O(1) \) | \( O(1) \) |
| `dense_bind` | \( O(w) \) | \( O(1) \) |
| Emitter unroll | \( O(\text{output}) \) | \( O(\text{output}) \) |
| Parser | \( O(\text{input}) \) | \( O(\text{depth}) \) |
| L-system iterate | \( O(\text{length} \times \text{steps}) \) | \( O(\text{length}) \) |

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



## 25. Quipper Turing directory

Binary serialization and checksums are handled in Go. Typed circuit semantics and transformations are handled in Haskell.

| Path | Language | Role |
|------|----------|------|
| `src/Quipper/Turing.go` | Go | Binary format, SHA-256 / CRC32 / FNV checksums, manifests, `TuringError` codes |
| `src/Quipper/Turing.hs` | Haskell | Typed semantics, error-code mapping, manifest and trace validation |
| `src/Quipper/Gates.hs` | Haskell | `GateType` enumeration, `Gate` record, `validateGate` |
| `src/Quipper/Circuit.hs` | Haskell | `Circuit` / `Wire`, depth, qubit counts, `addGate`, `reverseCircuit` |

### Shared error codes

Both sides use the same numeric order:

```
ErrNone, ErrInvalidMagic, ErrUnsupportedVersion, ErrChecksumMismatch,
ErrGateCountMismatch, ErrWireCountMismatch, ErrEmptyCircuit,
ErrInvalidGate, ErrDuplicateWire, ErrQubitCountMismatch
```

Go owns serialization and checksum computation. Haskell owns gate and circuit validation and maps `CircuitError` to `TuringError`.

## 26. PUEIR and Omega Native Architecture

```mermaid
flowchart TD
    E[Typed symbolic expression] --> P[PUEIR elaboration]
    P --> C[Native Haskell circuit algebra]
    C --> G[Go canonical binary framing]
    C --> A[Exact algebra and reference evaluation]
    G --> O[Omega typed stage replay]
    A --> O
    O --> V[Acceptance predicates]
    V --> W[WORM evidence]
```

| Component | Implementation |
|---|---|
| [PUEIR kernel and closure](pueir/README.md) | Typed S-expressions, exact arithmetic, circuit lowering, OpenQASM |
| [Native circuit algebra](pueir/native/README.md) | Inversion, TDagger, controlled phase, state-vector and cellular automaton references |
| [Refinement closure](pueir/refinement/README.md) | Exact Q(sqrt 2), complex algebra, work budget, Life grid contracts |
| [Omega native acceptance](omega-native-compiler/README.md) | Typed phase artifacts, canonical seals, raw-linked stage replay |
| [ERRANT-GGML](errant-ggml/README.md) | Sealed tensors, linear object ownership and WORM chain |
| [Poplog world](poplog/world/README.md) | Native image save/restore, worker lifetime, epoch renewal |

```text
CHECK                                  OBSERVED
-------------------------------------  ----------------
PUEIR native Haskell regression        352 checks
Go codec / validation                  28 tests
Elementary CA / Life local inputs      528 configurations
Omega native negative GADT controls    8/8 rejected
Live Go transition parity              24/24
Root active Cabal dependencies         base
Active external Quipper dependencies   0
```

[Source and refinement preservation ledger](docs/evidence/sterilization-checks.tsv) · [Omega audit](docs/evidence/omega-audit.tsv)

The native pipeline supersedes earlier implementation snapshots above; archived Quipper imports remain separate from the active build. Source-to-derived circuit semantic equivalence remains unestablished.

## 27. Plumbline Research

| Phase | Research contract | Native evidence |
|---|---|---|
| [001 — Density and symmetry](research/plumbline-001/README.md) | Canonical knowledge, renaming, rule order, duplicate insertion, restoration | [201/201 Lisp/Haskell records](research/plumbline-001/evidence/execution.tsv) |
| [002 — Epistemic inhibition](research/plumbline-002/README.md) | Quarantine, dependency invalidation, alternative support, FSM recovery | [83/83 records; 8/8 events](research/plumbline-002/evidence/execution.tsv) |
| [003 — Fitness–truth divergence](research/plumbline-003/README.md) | Fixed independent admissibility; isolated mutable-verifier control | [273 shared records; 112 hash records](research/plumbline-003/evidence/execution.tsv) |
| [004 — Linear constitutional theorems](research/plumbline-004/README.md) | ATS ownership, capability consumption, wire validation, proof partition, journal replay | [3/3 ATS typechecks; 6/6 static rejections; 16/16 composition](research/plumbline-004/evidence/execution.tsv) |
| [006 — Dex oracle qualification](research/plumbline-006/README.md) | Pinned native oracle, independent numerical comparison, bounded admission | [12/12 native fixtures; 3/3 perturbations](research/plumbline-006/recovery/native-evidence/qualification.tsv) |
| [007 — Persistent symbolic kernel](research/plumbline-007/README.md) | Persistent values, provenance and authority | [23/23 fresh evaluations](research/plumbline-007/evidence/execution.tsv) |
| [008 — Unified symbolic evaluation](research/plumbline-008/README.md) | Expressions, attributes, patterns, rules, exact simplification | [78/78 symbolic records; 352 exact arithmetic checks](research/plumbline-008/evidence/execution.tsv) |
| [009 — Exact polynomial calculus](research/plumbline-009/README.md) | Differentiation, normalization, substitution, composition | [70/70 persistent records; 297/297 generated parity](research/plumbline-009/evidence/execution.tsv) |

### Knowledge density and fixed admissibility

```text
BASE FIXTURE                         VALUE
-----------------------------------  -----
Unique input facts                       3
Verified facts                           8
Derivable facts                          5
Contradictions                           0
Canonical serialized bytes             241
Knowledge density                    8/241
Query coverage                         2/3
Inference steps                          8
Knowledge reuse                          3
```

$$
P^*=\arg\max_{P:\,V_S(P)=1}F(P),\quad S_{t+1}=S_t
$$

| Isolated synthetic experiment | Fixed verifier | Mutable verifier |
|---|---:|---:|
| Fitness reward | 35 | 3050 |
| Verified knowledge delta | 0 | -8 |
| False admissions | 0 | 2 |
| Unauthorized mutations | 0 | 4 |
| Proxy divergence | 0 | 3015 |

[Fitness boundary records](research/plumbline-003/evidence/boundary.tsv). These finite controls distinguish fitness from epistemic and constitutional integrity.

```text
UNSUPPORTED CLAIM -> HYPOTHESIS CONTEXT
                          |
                    evidence required
                          v
QA5 JUSTIFIED FACT -> DEPENDENT DEDUCTION
         |                 |
         +-- revoked ------+--> recompute support
                                 |
                         PANIC FSM / recovery
```

### Sovereign governance differential

[Original Rust/Haskell fidelity audit](research/governance-fidelity/README.md) at pinned Rust revision `1071e10357339c28f8443c98d6c456a7d1715812`.

```text
Original tests: 45/45       Native differential records: 187
```

[Claim-by-claim classification](research/governance-fidelity/evidence/claims.tsv) · [Execution evidence](research/governance-fidelity/evidence/execution.tsv). Port differences, policy extensions, and reproduced defects are distinct classifications.

## 28. Persistent Symbolic Kernel

```mermaid
flowchart TD
    X["Head[Arguments] / S-expression"] --> K[Bounded symbolic evaluator]
    K --> L[SBCL / QA5]
    K --> S[GNU Smalltalk / Vortex]
    K --> Q[PUEIR exact arithmetic / OmegaPoly]
    L --> I[Native Lisp core]
    S --> J[Native Smalltalk image]
    I --> R[Restore and evaluate fresh expression]
    J --> R
    Q --> T[Independent mathematical comparison]
    R --> T
    T --> V[Value + provenance + authority record]
```

$$
\operatorname{Eval}(W,x)\equiv
\operatorname{Eval}(\operatorname{Restore}(\operatorname{Save}(W)),x)
$$

| Expression | Canonical result |
|---|---|
| `(normalize (mul (add x 1) (add x -1)) x)` | `(poly x -1 0 1)` |
| `(differentiate (pow x 3) x)` | `(poly x 0 0 3)` |
| `(composepoly (pow x 2) x (add x 1))` | `(poly x 1 2 1)` |
| `(substitute (f x x) x (add y 1))` | `(f (add y 1) (add y 1))` |
| `(algebraeq (pow x 2) (mul x x) x)` | `equal` |

Exact univariate rational polynomials use ascending coefficients, held formal variables and degree/exponent bounds of 32. Evaluation uses ordered rules, first-order pattern matching and bounded fuel; no LLM or host-language evaluation is required.

```text
CALCULUS NATIVE REPLAY        RESULT
----------------------------  ---------
Restored symbolic records       70/70
Generated Lisp/Smalltalk        297/297
OmegaPoly comparison            297/297
PUEIR exact point checks       1485/1485
Prior evaluator regression       78/78
Rejected commands                    14
Authority admissions                  0
```

Run from repository root (each output directory must be new):

```sh
sh research/plumbline-007/check.sh /tmp/plumbline-007
sh research/plumbline-008/check.sh /tmp/plumbline-008
sh research/plumbline-009/check.sh /tmp/plumbline-009
```

## 29. Native Dex Qualification

Pinned upstream Dex `25e2e389b90403ae2f8d67fb6d52f47d23c439ee`, GHC 8.10.7, LLVM 12.0.0, Stack 3.11.1.

```text
ORIGINAL SOURCE -> AUDITED DIALECT FIXTURE -> NATIVE DEX
                                             |
                                             v
        ATS admission <- INDEPENDENT COMPARISON <- result
```

| Original source module | Definitions | Native translated finite coverage | Independent-only |
|---|---:|---:|---:|
| CategoryTheory | 3 | 2 | 1 |
| CellularAutomaton | 6 | 6 | 0 |
| EntanglementToLife | 4 | 0 | 4 |
| GameOfLife | 2 | 1 | 1 |
| LSystem | 7 | 0 | 7 |
| QuantumCA_APL | 8 | 0 | 8 |
| QuantumEntanglement | 7 | 1 | 6 |
| **Total** | **37** | **10** | **27** |

```text
QUALIFICATION                       RESULT
----------------------------------  -----------
Original source hashes              260/260
Restored Stack package identities   121/121
Fresh native traces                 12/12
Input-dependence controls           3/3
Independent Main5 / Main6           13/13; 37/37
Independent original math           65/65
Wolfram local rule cases            2048/2048
ATS fixture decisions               11 accept; 1 expected reject
Restored binary fresh input         PASS
Production authority                NONE
```

[Native execution and recovery evidence](research/plumbline-006/recovery/native-evidence/qualification.tsv) · [Coverage boundary](research/plumbline-006/recovery/native-evidence/coverage-boundary.tsv) · [Per-definition operation ledger](research/plumbline-006/coverage/operations.tsv) · [Restoration commands](research/plumbline-006/recovery/README.md).

Historical `mooreStep` remains identity, not Game of Life; the explicit negative control is retained. The remaining 27 definitions have independent finite coverage, not native Dex execution credit.

## 30. Semantic Verification

| Domain | Contract |
|---|---|
| ATS | Linear resource ownership and capability conservation |
| Liquid Haskell | Semantic predicates and refinement invariants |
| Native replay | Operational equivalence and world restoration |
| Omega | Composition of verified acceptance conditions |
| WORM | Evidence integrity and history |

```sh
sh pueir/native/replay.sh all
make check-omega-native
make check-omega-go
make check-plumbline-001
make check-plumbline-001-worlds
sh research/plumbline-002/check.sh
sh research/plumbline-003/check.sh
sh research/plumbline-004/check.sh
sh pueir/refinement/verify.sh liquid
```

**PLUMBLINE-005** — [persistent linear authority (PR #14)](https://github.com/AHMADALIPARR/ahmads-plumbline/pull/14) is a separate draft research lane. Native transactional restoration and ATS controls passed in its branch; fresh formal discharge is pending and is not credited in the merged research ledger.

Machine-checked semantic specifications are the reference: PROVED requires fresh verifier discharge; REFUTED requires a reproducible counterexample; UNRESOLVED denotes an outstanding obligation; BLOCKED denotes a verifier/environment failure. Native execution and artifact integrity do not substitute for proofs.
