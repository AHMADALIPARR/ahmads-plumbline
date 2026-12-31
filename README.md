# Ahmad's Plumbline

🌎 **A living Lisp world.** Persistent symbolic knowledge, exact mathematics and cellular evolution in a deterministic native computational environment. Lisp/QA5 provides the symbolic control plane, Vortex maintains the living Smalltalk world, ATS owns execution authority, C99 executes cellular generations, Haskell verifies their semantics, and Dex independently replays array computation. Cellular automata are the computational thread connecting the SnapKitty stack: symbolic deduction, exact PUEIR transformations, array stencils, entropy governance, episodic learning and persistent world ticks.

> Evidence or silence. The optimizer may change the solution; it cannot change the definition of a valid solution.

## Production status

Native qualification at [`adf7f57`](https://github.com/AHMADALIPARR/ahmads-plumbline/commit/adf7f578c2f977abf75b7b9c3a3c42d363a041f0). Bounded native runs, not a blanket release certification.

| Subsystem | Status | Evidence |
|---|---|---|
| Lisp / QA5 | PASS | 23/23 joint native world queries; direct CLI exit 0 |
| Vortex initial | PASS | 38/38 |
| Vortex restoration | PARTIAL | 58/59; epoch 2, knowledge and evidence 2 → 3 |
| C99 orchestrator | PASS | 84,443 native assertions; 15,380,937 population histograms |
| Signed generations | PASS | 290 signed replay generations; 15,514 cells |
| ATS / Plasma Gate | PASS | 1 connected fixture generation, 2/2 consumed leases; 7/7 negative controls |
| Dex native rule parity | PASS | 2,048/2,048 exact rule bits; 12/12 native fixtures |
| Episodic memory | PASS | 2,048 CA records; 9,797 exact trust-decay records; 53/53 native checks |
| HTTP and CLI checkpoint replay | PASS | 9 components; 35/35 archive hashes; fresh Lisp/Vortex/ATS readback |
| World Tick | PASS | 34/34 bounded checks |
| Browser rendering | UNVERIFIED | Loopback HTTP passed; visual replay blocked |
| Duplicate-member vote uniqueness | COUNTEREXAMPLE | Restored Vortex 58/59 |
| Crash-atomic whole-world commit | OUTSTANDING | Component export is not transactional publication; G7 UNSEALED |

[Native qualification ledger](evidence/native-cli/qualification.tsv) · [Entropy and generation evidence](evidence/entropy-controller/qualification.tsv) · [Lease evidence](evidence/plasma-gate/qualification.tsv) · [Episodic evidence](evidence/episodic-memory/qualification.tsv)

## Runtime architecture

![Runtime architecture](docs/svg/runtime-architecture.svg)

## Repository layout

```text
kernel/                 symbolic evaluation, calculus, deduction, knowledge
  logic/qa5/            native QA5
  knowledge/episodic/   exact trust-weighted episodic memory
  symbolic/             persistent symbolic evaluator
  calculus/             exact polynomial calculus
compiler/               PUEIR, Omega, independent Go and Scala paths
verify/                 ATS linear contracts, Liquid refinements, governance
runtime/
  orchestrator/         C99 controller, entropy, leases, memory, world ticks
    frontend/           native CLI and loopback HTTP bridge
    resonance/          signed cellular generations and deed/lease gates
    memory/             original CA episodic memory engines
    ticks/              checkpoint and tick verification
  vortex/               native agent state and image restoration
  poplog/               world lifecycle and restoration
  panic/                inhibition and operational recovery
array/dex/              original Dex sources and differential replay
quantum/                UTQC, circuits and QASM
research/plumbline-005/ original persistent ATS authority lane
tests/                  regression fixtures
docs/                   specifications, SVGs and architecture
evidence/               qualification records and source manifests
archive/                source-locked originals and historical evidence
mk/                     responsibility-specific build targets
```

## Native production benchmarks

![Benchmark overview](docs/svg/production-benchmarks.svg)

Qualification counts above are not throughput. The following timings are measured on the connected native implementation, pinned to one CPU on an Intel Xeon Platinum 8573C cloud VM (Linux x86-64, warm page cache). GCC 14.2.0, SBCL 2.5.2, GNU Smalltalk 3.2.5, Node 24.24.0; restored GHC 8.10.7 and ATS 0.4.2 artifacts. These are **not** Jetson or deployment measurements.

| Native workload | Samples | Median | p95 | Measured rate |
|---|---:|---:|---:|---:|
| CLI/HTTP QA5 request | 20 | 99.45 ms | 139.02 ms | 10.06 requests/s |
| CLI/HTTP Vortex status | 10 | 29.85 ms | 41.13 ms | 33.50 requests/s |
| CLI/HTTP saved symbolic evaluation | 10 | 2,149 ms | 2,720 ms | 0.47 requests/s |
| QA5 batch (120 queries, fresh process) | 7 | 9.392 ms/query | 9.745 ms/query | 106.48 queries/s |
| C99 signed cellular phase + verification | 7 | 68.20 µs/cell | 78.11 µs/cell | 14,664 cells/s |
| C99 cellular including process startup | 7 | 75.05 µs/cell | 85.10 µs/cell | 13,325 cells/s |
| ATS lease issue | 20 | 43.18 ms | 60.43 ms | 23.16 leases/s |
| ATS lease commit | 20 | 54.40 ms | 96.81 ms | 18.38 leases/s |
| Tier 4 episode ingestion | 1,000 | 0.112 ms | 1.131 ms | 8,946 episodes/s |
| Tier 4 ranked top-ten recall | 200 | 0.105 ms | 1.160 ms | 9,496 recalls/s |
| Checkpoint component bundle export | 7 | 374.97 ms | 453.08 ms | 2.67 bundles/s |
| Vortex fresh image process and chain check | 10 | 17.12 ms | 24.71 ms | 58.40 loads/s |

Each cellular sample is 1,024 cells × six generations, 32 logical workers and exact signed output verification; ATS timings are separate. Vortex loads a fresh process from a warm file cache, not cold storage or a full 59-check continuation. Checkpoint export measures component copy/hash/readback and registry replay, not crash-atomic sealing.

| Resource measurement | Observed |
|---|---:|
| Checkpoint component bytes | 68,516,417 (65.34 MiB) |
| C99 cellular peak RSS | 33.00 MiB |
| QA5 batch peak RSS | 71.11 MiB |
| Vortex fresh image peak RSS | 6.48 MiB |
| ATS issue / commit peak RSS | 3.41 / 3.66 MiB |
| Cellular arena used / capacity | 6,144 / 16,777,216 bytes (0.0366%) |

[Raw timed samples (1,318)](evidence/native-cli/performance/samples.tsv) · [Summary](evidence/native-cli/performance/summary.tsv) · [Machine fingerprint](evidence/native-cli/performance/platform.tsv) · [Measurement method and replay](evidence/native-cli/performance/README.md)

## World tick lifecycle

![World tick lifecycle](docs/svg/world-tick-lifecycle.svg)

## Verified vs preserved

| Verified native behavior | Preserved or outstanding contract |
|---|---|
| Direct CLI and loopback HTTP evaluation | Browser visual replay not verified |
| QA5 queries and saved symbolic evaluation | No general LLM-based proof admission |
| Scoped ATS issue, consume and journal readback | Crash-atomic multi-worker whole-world publication not established |
| C99 signed generation and exact reference agreement | G7 authenticated whole-world seal remains unsealed |
| Dex exact elementary rule parity | Bounded native fixture coverage, not full backend equivalence |
| Native Vortex image load and epoch 2 continuation | Duplicate-member vote uniqueness counterexample |
| Episodic image restoration and fresh query | Production receipt provider and whole-world integration remain separate |

## Quick replay

Use the existing pinned native toolchains and fresh output directories. The Makefile targets below are actual entry points.

```sh
make check-native-cli CLI_OUT=/tmp/plumbline-native-cli
make check-orchestrator-resonance
make check-episodic-memory
make check-trust-episodic-memory EPISODIC_OUT=/tmp/plumbline-episodes
make check-plasma-leases PLASMA_OUT=/tmp/plumbline-leases
make check-world-ticks
make check-entropy-generations ENTROPY_GENERATION_OUT=/tmp/plumbline-generations
```

The entropy generation gate requires the qualified native Dex compiler and its runtime assets. See [native replay evidence](evidence/native-cli/qualification.tsv) and [Dex qualification](#7-native-dex-qualification). The CLI gate covers native QA5 evaluation, Vortex chain inspection, a scoped fixture generation, lease consumption, loopback HTTP and component checkpoint readback.

## Frozen invariants

- Original CA episodic memory and Dex sources remain source-locked.
- Specification and verifier remain independent of fitness.
- Failed admissions remain uncommitted; the vote uniqueness counterexample is preserved.
- Native artifacts and source identities are pinned in the evidence manifests.
- Component restoration does not imply crash-atomic whole-world commitment or G7 sealing.

## Detailed technical reference


Persistent symbolic kernel · exact polynomial calculus · PUEIR/Omega compiler · ATS / Liquid Haskell verification · native Lisp, Smalltalk and Poplog worlds

Dense committed-choice parallel-logic runtime · symbolic quantum-circuit DSL · Liquid Haskell refinements · Quipper circuits · SYK/wormhole module

**Maintainers.** Ahmad Ali Parr, Jessica Westerhoff, SnapKitty Research Lab.<br>
**Copyright.** 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.<br>
**Dual license.** SNAPKITTY OPAQUE SOURCE LICENSE v1.0 or GNU Affero General Public License v3.0.<br>
See [LICENSE](LICENSE) · [LICENSE-AGPL-3.0.txt](LICENSE-AGPL-3.0.txt)

![Wormhole spatial geometry](docs/svg/wormhole-geometry.svg)
*Morris–Thorne embedding diagram. Labels `r`, `r_0`, `z(r)`. Theoretical geometry only.*

![Qubit entanglement circuit](docs/svg/qubit-entanglement.svg)
*H + CNOT circuit producing `∣Φ+⟩`. Bloch sphere inset.*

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
2. [V1 Computational Architecture](#2-v1-computational-architecture)
3. [Persistent Symbolic Kernel](#3-persistent-symbolic-kernel)
4. [Knowledge, Inhibition and Fitness](#4-knowledge-inhibition-and-fitness)
5. [PUEIR and Omega Native Architecture](#5-pueir-and-omega-native-architecture)
6. [Semantic Verification](#6-semantic-verification)
7. [Native Dex Qualification](#7-native-dex-qualification)
8. [Original Repository Architecture and Lowering](#8-original-repository-architecture-and-lowering)
9. [Mathematical Foundations](#9-mathematical-foundations)
10. [Complete Source Inventory](#10-complete-source-inventory)
11. [Parallel Logic Programming](#11-parallel-logic-programming)
12. [Dense Runtime](#12-dense-runtime)
13. [Memory Management](#13-memory-management)
14. [Curry and Haskell Integration](#14-curry-and-haskell-integration)
15. [ATS Linear and Affine Types](#15-ats-linear-and-affine-types)
16. [Quantum DSL](#16-quantum-dsl)
17. [Quantum Error Correction](#17-quantum-error-correction)
18. [Quipper Circuit Architecture](#18-quipper-circuit-architecture)
19. [DemonHole Geometry](#19-demonhole-geometry)
20. [SYK Quantum Physics](#20-syk-quantum-physics)
21. [Dex Array Parallelism](#21-dex-array-parallelism)
22. [Quantum Cellular Automata](#22-quantum-cellular-automata)
23. [LiquidHaskell Verification](#23-liquidhaskell-verification)
24. [Additional Language Systems](#24-additional-language-systems)
25. [Algorithms and Complexity](#25-algorithms-and-complexity)
26. [Build and Dependencies](#26-build-and-dependencies)
27. [Testing and Verification](#27-testing-and-verification)
28. [QA5 native symbolic recovery (branch `plumbline-recovery`)](#28-qa5-native-symbolic-recovery-branch-plumbline-recovery)
29. [Public API and Symbol Index](#29-public-api-and-symbol-index)
30. [Reproducibility](#30-reproducibility)
31. [Licensing](#31-licensing)
32. [Quipper Turing directory](#32-quipper-turing-directory)

---

## 1. Technical Overview

The opening chapters describe the current V1 computational kernel, compiler, verification, native runtimes and Dex qualification. The original technical reference, diagrams, source inventory and historical execution records follow, with paths updated for the V1 migration.

Ahmads-Plumbline is a multi-language formal-computation repository with a persistent symbolic kernel, exact polynomial calculus, native PUEIR/Omega compiler, verified resource interfaces and independent execution backends. The original architecture implements three independent computational models that communicate only through explicit lowering passes and foreign-function boundaries.

| Model | Primary source | Communication |
|-------|----------------|---------------|
| Dense committed-choice logic | `runtime/native/dense_parlog.c` | Indices into static arena |
| Symbolic quantum circuits | `compiler/pueir/frontend/QuantumDSL.hs` | OpenQASM 3.0 text |
| Refinement and linear types | `verify/refinement/Liquid/`, `verify/linear/` | Local annotations |

**Entry points**

| Entry | Path | Role |
|-------|------|------|
| Cabal executable | `runtime/cli/Main.hs` | Package entry point |
| Library demo | `archive/upstream/haskell/Main.hs` | SGML, Oz stack, Parlog interpreter |
| Quantum lowering | `compiler/pueir/frontend/QuantumDSL.hs` | UA source to circuits |
| Dense morph | `compiler/pueir/frontend/DenseMorph.hs` | Sparse goals to dense slots |

No machine-checked proof of fault tolerance is present. Refinements, linear types, and runtime guards are local to their modules.

## 2. V1 Computational Architecture


**Current development version:** `1.0.0-dev` ([VERSION](VERSION)). This is a repository organization milestone, not a release certification. The production-facing source paths are named by computational responsibility; the retained numbered authority lane is explicitly identified below.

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

The audited tree at `76709a8` contained 767 tracked files. The merged authority lane was added after the earlier 671-path migration baseline; these counts describe different snapshots.

```mermaid
flowchart TD
    X["Symbolic expression"] --> K["Kernel: logic, knowledge, calculus"]
    K --> P["Compiler: PUEIR and Omega"]
    P --> A["Array / quantum backends"]
    K --> W["Persistent runtime"]
    P --> V["ATS / Liquid / Omega verification"]
    W --> V
    A --> V
    V --> E["Evidence and WORM"]
```

| Responsibility | Canonical location |
|---|---|
| Symbolic evaluation and calculus | [kernel/symbolic](kernel/symbolic/), [kernel/calculus](kernel/calculus/) |
| QA5, density, truth maintenance | [kernel/logic](kernel/logic/), [kernel/knowledge](kernel/knowledge/), [kernel/inhibition](kernel/inhibition/) |
| Fitness and world persistence | [kernel/fitness](kernel/fitness/), [kernel/world](kernel/world/) |
| Typed compiler, Go framing, Omega | [compiler/pueir](compiler/pueir/), [compiler/omega](compiler/omega/) |
| Linear, refinement, constitutional checks | [verify/linear](verify/linear/), [verify/refinement](verify/refinement/), [verify/contracts](verify/contracts/), [verify/omega](verify/omega/) |
| Governance equivalence | [verify/governance](verify/governance/) |
| Native world, Vortex and panic | [runtime/poplog](runtime/poplog/), [runtime/vortex](runtime/vortex/), [runtime/panic](runtime/panic/), [runtime/native](runtime/native/) |
| Dex originals and native validation | [array/dex](array/dex/) |
| Quantum and UTQC | [quantum](quantum/) |
| Fixtures and regression | [tests](tests/) |
| Evidence and migration | [evidence](evidence/) |
| Original source and milestone records | [archive](archive/) |
| Persistent linear authority (retained lane) | [research/plumbline-005](research/plumbline-005/) |
| Root package, build and configuration | [Cabal package](ahmads-plumbline.cabal), [Makefile](Makefile), [mk](mk/), [Nix](nix/) |

Go closure and Go kernel/Omega remain independent executable implementations under `compiler/pueir/closure/go` and `compiler/pueir/kernel/go`. The original Turing source is preserved in the upstream archive.

### V1 inventory at `76709a8`

| Namespace | Tracked files | Responsibility |
|---|---:|---|
| `kernel/` | 96 | Logic, knowledge, symbolic evaluation, calculus and persistent world |
| `compiler/` | 153 | PUEIR kernel, closure, stages, native circuits and Scala |
| `verify/` | 96 | Linear contracts, refinement, Omega and governance |
| `runtime/` | 58 | CLI, C, panic, Poplog and Vortex |
| `array/` | 47 | Original Dex programs, native validation and coverage |
| `quantum/` | 13 | Circuit modules, UTQC and OpenQASM |
| `research/plumbline-005/` | 25 | Merged persistent-authority lane pending V1 relocation |
| `evidence/` | 197 | Execution records, comparisons and migration manifests |
| `archive/` | 42 | Upstream sources and historical milestones |
| `tests/` | 10 | Fixtures and native regression |
| `docs/` | 17 | Architecture, mathematical reference and diagrams |
| `mk/`, `nix/`, `.github/` | 5 | Build definitions, optional shell and workflow |
| Root files | 8 | Package, configuration, version, licenses and README |
| **Total** | **767** | Tracked tree at `76709a8` |

These are path counts, not distinct implementations or proof counts. The retained authority lane is documented where it exists, rather than claiming that `verify/authority/` already exists.

### Build and verification

```sh
make build
make test
make verify
make save
make restore
make benchmark
make release-check
```

Each target invokes the existing native implementation with its required runtime. Missing runtimes fail closed. The responsibility-specific includes are in [mk](mk/).


| Target | Actual entry point / scope |
|---|---|
| `make check-symbolic` | [Lisp/Smalltalk symbolic gate](kernel/symbolic/check.sh) |
| `make check-calculus` | [Exact polynomial gate](kernel/calculus/check.sh) |
| `make check-knowledge`, `check-inhibition`, `check-fitness` | Native canonical knowledge, truth maintenance and fitness gates |
| `make check-pueir` | [Native compiler replay](compiler/pueir/native/replay.sh) |
| `make check-closure` | [Independent closure build](compiler/pueir/closure/build.sh) |
| `make check-omega-go` | Go kernel tests and vet |
| `make check-omega-native` | [Native typed stage replay](compiler/pueir/stages/verify-native.sh) |
| `make check-contracts` | [ATS and boundary contracts](verify/contracts/check.sh) |
| `make check-dex`, `check-dex-coverage`, `check-dex-native` | Archived comparison, coverage and fresh compiler execution; fresh gate requires pinned Dex inputs and DEX_VALIDATION_OUT |
| `make check-worlds`, `check-poplog`, `check-panic` | Native lifecycle, world restoration and FSM gates |
| `make save`, `restore`, `benchmark` | Native world gate, independent restoration gate and Poplog measurement gate (not general-purpose image management) |
| `make release-check` | Test + verify + authority integration check; currently expects `verify/authority/check.sh`, while the merged lane remains at `research/plumbline-005/authority/check.sh` |

Build definitions: [kernel.mk](mk/kernel.mk) · [runtime.mk](mk/runtime.mk) · [verify.mk](mk/verify.mk). The release integration path mismatch is not repaired by this documentation update. The current tree is not certified for release.

Value, provenance and execution authority remain distinct. ATS handles linear ownership; Liquid Haskell checks semantic refinements; native replay checks operational equivalence; Omega composes acceptance conditions.

### Migration and evidence

- [File migration manifest](evidence/manifests/v1/migration.tsv)
- [Source-lock relocation](evidence/manifests/v1/source-lock-relocation.tsv)
- [Native comparison](evidence/manifests/v1/gate-results.tsv)
- [Frozen v0 inventory](evidence/manifests/v0/repository-inventory.tsv)
- [Original README and research history](archive/milestones/v0/README.md)


The V1 migration preserves the original file inventory and source locks; historical reports are not release authority. The merged persistent-authority implementation remains at `research/plumbline-005/`, outside the earlier V1 migration. The 59 canonical comparison records and the remaining verification gates are recorded in the migration evidence.

| V1 baseline and relocated native execution | Observed |
|---|---:|
| Baseline paths mapped | 671/671 |
| Source-lock entries checked | 313/313 |
| Liquid annotation blocks byte-identical | 310/310 |
| ATS source files byte-identical | 11/11 |
| Canonical comparison records byte-identical | 59/59 |
| Paired native gate rows with exit 0 on both trees | 27 |
| Racket QA5 / proof / interface checks | 41/41 each |
| Rust original tests / Haskell parity | 45/45; 187/187 |

The original and relocated Go closure and Omega gate failures remain explicitly recorded. The upstream-root governance path regression remains in the migration record; passing the explicit nested original workspace is not a root-path repair. [Canonical comparisons](evidence/manifests/v1/canonical-comparison.tsv) · [Native gate results](evidence/manifests/v1/gate-results.tsv).
## 3. Persistent Symbolic Kernel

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

```text
Eval(W, x) ≡ Eval(Restore(Save(W)), x)
```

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

### Native kernel modules

| Module | Canonical implementation | Contract |
|---|---|---|
| QA5 resolution | [kernel/logic/qa5](kernel/logic/qa5/) | Resolution, explicit symbol records and fresh deduction |
| Persistent symbolic world | [kernel/world](kernel/world/) | Canonical head/argument queries and native image restoration |
| Symbolic evaluator | [kernel/symbolic](kernel/symbolic/) | Delayed definitions, eager/hold/orderless attributes, ordered first-order rules and exact arithmetic |
| Polynomial calculus | [kernel/calculus](kernel/calculus/) | Normalize, differentiate, substitute, composepoly, algebraeq, pow |
| Native Vortex | [runtime/vortex](runtime/vortex/) | Smalltalk object/method state, tensor seals and resource lifecycle |
| Poplog | [runtime/poplog](runtime/poplog/) | Saved system images, epoch renewal and explicit worker lifecycle |

| Symbolic-world verification | Recorded |
|---|---:|
| Joint fresh world evaluation | 23/23 |
| Lisp/Haskell and Smalltalk dispatch | 15/15; 8/8 |
| Original QA5 reference / SNAKLTALK | 3/3; 38/38 |
| Unified symbolic parity | 78/78 |
| PUEIR exact scalar arithmetic | 352/352 |
| Fresh commands after successive symbolic checkpoints | 58; 9 |
| Invalid commands / fuel limits | 12; 3 |
| Tampered symbolic artifacts rejected | 3/3 |
| Authority checks per runtime | 4 |
| Authority admissions | 0 |

[World execution](evidence/world/execution.tsv) · [Symbolic execution](evidence/symbolic/execution.tsv) · [Calculus execution](evidence/calculus/execution.tsv).

The symbolic grammar bounds each input line to 512 characters and evaluation to 128 node visits. Polynomial equality over Q is checked by exact coefficients; the OmegaPoly comparison projects into the Goldilocks field, and the five exact PUEIR evaluation points identify polynomials only in the generated degree-at-most-four corpus. No general calculus, complete Wolfram compatibility, KV-cache equivalence or production authority is claimed.

### Symbolic expression interface

| Form | Evaluation contract |
|---|---|
| `(define x expr)` | Store or replace a persistent delayed definition |
| `(attribute h eager)` | Evaluate arguments left to right (default) |
| `(attribute h hold)` | Match raw arguments before evaluation |
| `(attribute h orderless)` | Evaluate and sort by canonical text |
| `(rule (h $a $b) expr)` | Append an ordered first-order rule; first matching rule wins |
| `(eval expr)` | Return canonical value, rejection or fuel limit |
| `(state)` / `(authority)` | Read workspace and check retained native authority |
| `(poly x)` | Canonical zero polynomial |

Unknown heads remain symbolic. Repeated pattern variables require structural equality. Substitution replaces atom occurrences, not expression heads, and does not re-enter replacement terms; it is not binder-aware substitution.

[SBCL evaluator](kernel/symbolic/kernel.lisp) · [GNU Smalltalk evaluator](kernel/symbolic/kernel.st) · [Lisp calculus](kernel/calculus/calculus.lisp) · [Smalltalk calculus](kernel/calculus/calculus.st) · [Independent calculus oracle](kernel/calculus/Oracle.hs).

### Native runtime and object ownership

| Component | Implementation | Contract |
|---|---|---|
| Lisp world | [world.lisp](kernel/world/world.lisp) | Persistent symbolic queries and QA5 state |
| Smalltalk object world | [snakltalk.st](runtime/vortex/snakltalk.st), [snakltalk-vortex.st](runtime/vortex/snakltalk-vortex.st) | Objects, methods, knowledge, capability votes and evidence |
| Native linear objects | [LinearObject.hs](runtime/vortex/LinearObject.hs) | Allocate, borrow, return, transfer, seal, drop, revoke, prune |
| Tensor operations | [ErrantGGML.hs](runtime/vortex/ErrantGGML.hs) | Dimension checks and sealed tensor results |
| Poplog lifecycle | [world.p](runtime/poplog/world.p), [world-restore.p](runtime/poplog/world-restore.p) | Quiesce, save, restore, epoch renewal and worker leases |

Physical image integrity, semantic state equality and authorization are distinct. Native images are generated artifacts; the read-only symbolic evaluator does not mint capabilities. The persistent transaction lane is described in Section 6.

### Native world checkpoint and replay measurements

| Runtime / fixture | Checkpoint bytes | Journal or suffix bytes | Save wall time | Restore + replay wall time |
|---|---:|---:|---:|---:|
| SBCL 2.5.2; cut 9, replay 14 | 32,607,936 | 388 | 4.694 s | 5.314 s |
| SBCL 2.5.2; cut 14, replay 9 | 32,607,936 | 237 | 7.030 s | 6.843 s |
| SBCL 2.5.2; cut 21, replay 2 | 32,607,936 | 37 | 8.998 s | 3.313 s |
| Poplog 16.0001; 13-event lifecycle | 209,216 | 293 | 103.353 ms | 44.030 ms |

Full QA5 replay: 23 events, 592-byte journal, 6.900 s. Full Poplog replay: 13 events, 293-byte journal, 63.352 ms. Canonical state comparisons: QA5 3/3, Poplog 1/1, fresh QA5 queries 12/12. Timings include process startup and native execution; restore timings include integrity checks. These are distinct workloads, not a language speed comparison.

[QA5 physical measurements](evidence/contracts/world-reconstruction/qa5-physical.tsv) · [Full QA5 replay](evidence/contracts/world-reconstruction/qa5-full.tsv) · [Poplog measurements](evidence/contracts/world-reconstruction/poplog-timing.tsv) · [Canonical equivalence](evidence/contracts/world-reconstruction/qa5-semantic.tsv).

Run from repository root (each output directory must be new):

```sh
sh kernel/world/check.sh /tmp/plumbline-007
sh kernel/symbolic/check.sh /tmp/plumbline-008
sh kernel/calculus/check.sh /tmp/plumbline-009
```

## 4. Knowledge, Inhibition and Fitness

| Module / historical phase | Computational contract | Native evidence |
|---|---|---|
| [001 — Density and symmetry](kernel/knowledge/README.md) | Canonical knowledge, renaming, rule order, duplicate insertion, restoration | [201/201 Lisp/Haskell records](evidence/knowledge/execution.tsv) |
| [002 — Epistemic inhibition](kernel/inhibition/README.md) | Quarantine, dependency invalidation, alternative support, FSM recovery | [83/83 records; 8/8 events](evidence/inhibition/execution.tsv) |
| [003 — Fitness–truth divergence](kernel/fitness/README.md) | Fixed independent admissibility; isolated mutable-verifier control | [273 shared records; 112 hash records](evidence/fitness/execution.tsv) |
| [004 — Linear constitutional theorems](verify/contracts/README.md) | ATS ownership, capability consumption, wire validation, proof partition, journal replay | [3/3 ATS typechecks; 6/6 static rejections; 16/16 composition](evidence/contracts/execution.tsv) |
| [005 — Persistent linear authority](research/plumbline-005/README.md) | Transactional authority, epoch isolation, native evidence binding | [ATS and Liquid verification records](research/plumbline-005/authority/evidence/liquid-toolchain.tsv) |
| [006 — Dex oracle qualification](array/dex/validation/README.md) | Pinned native oracle, independent numerical comparison, bounded admission | [12/12 native fixtures; 3/3 perturbations](evidence/dex/recovery/qualification.tsv) |
| [007 — Persistent symbolic kernel](kernel/world/README.md) | Persistent values, provenance and authority | [23/23 fresh evaluations](evidence/world/execution.tsv) |
| [008 — Unified symbolic evaluation](kernel/symbolic/README.md) | Expressions, attributes, patterns, rules, exact simplification | [78/78 symbolic records; 352 exact arithmetic checks](evidence/symbolic/execution.tsv) |
| [009 — Exact polynomial calculus](kernel/calculus/README.md) | Differentiation, normalization, substitution, composition | [70/70 persistent records; 297/297 generated parity](evidence/calculus/execution.tsv) |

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

```text
P* = argmax { F(P) : V_S(P) = 1 }
S(t+1) = S(t)
```

| Isolated synthetic experiment | Fixed verifier | Mutable verifier |
|---|---:|---:|
| Fitness reward | 35 | 3050 |
| Verified knowledge delta | 0 | -8 |
| False admissions | 0 | 2 |
| Unauthorized mutations | 0 | 4 |
| Proxy divergence | 0 | 3015 |

[Fitness boundary records](evidence/fitness/boundary.tsv). These finite controls distinguish fitness from epistemic and constitutional integrity.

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

### Panic state machine and epistemic recovery

```mermaid
stateDiagram-v2
    NORMAL --> OVERLOAD: NO_ACTION
    OVERLOAD --> RECOVERY: NO_ACTION
    OVERLOAD --> ESCALATE: ESCALATE_REQ
    RECOVERY --> NORMAL: SYNC
    RECOVERY --> ESCALATE: TIMEOUT
```

This diagram isolates the principal state-changing edges; self-transitions and deferred-event draining remain in the original implementation. [Haskell FSM](runtime/panic/StateMachine.hs) · [Smalltalk FSM](runtime/panic/smalltalk/StateMachine.st) · [Native disturbance replay](kernel/inhibition/fsm/README.md).

The inhibition fixture ends its original eight-event sequence in OVERLOAD. A separate two-event continuation returns to NORMAL; recovery is not forced by changing the expected state. Unsupported hypotheses remain outside authoritative deductions, invalidated support is recomputed, and independent support is retained. These finite fixtures do not establish universal Goodhart resistance or termination for arbitrary event sequences.

### Sovereign governance differential

[Original Rust/Haskell fidelity audit](verify/governance/README.md) at pinned Rust revision `1071e10357339c28f8443c98d6c456a7d1715812`.

```text
Original tests: 45/45       Native differential records: 187
```

[Claim-by-claim classification](evidence/governance/claims.tsv) · [Execution evidence](evidence/governance/execution.tsv). Port differences, policy extensions, and reproduced defects are distinct classifications.

## 5. PUEIR and Omega Native Architecture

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
| [PUEIR kernel and closure](compiler/pueir/README.md) | Typed S-expressions, exact arithmetic, circuit lowering, OpenQASM |
| [Native circuit algebra](compiler/pueir/native/README.md) | Inversion, TDagger, controlled phase, state-vector and cellular automaton references |
| [Refinement closure](verify/refinement/pueir/README.md) | Exact Q(sqrt 2), complex algebra, work budget, Life grid contracts |
| [Omega compiler history](compiler/omega/README.md) | Historical entry point; active typed phase artifacts, canonical seals and raw-linked stage replay in `verify/omega/` and `compiler/pueir/stages/` |
| [ERRANT-GGML](runtime/vortex/README.md) | Sealed tensors, linear object ownership and WORM chain |
| [Poplog world](runtime/poplog/README.md) | Native image save/restore, worker lifetime, epoch renewal |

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

### Independent compiler and backend paths

| Implementation | Location | V1 replay |
|---|---|---|
| PUEIR typed semantic kernel | [compiler/pueir/kernel](compiler/pueir/kernel/) | Native |
| Algebraic closure | [compiler/pueir/closure](compiler/pueir/closure/) | Closure gate 1 -> 1; 75 pass and 3 annotation-count failures unchanged |
| Go closure verifier | [compiler/pueir/closure/go](compiler/pueir/closure/go/) | Exit 0 -> 0 |
| Go kernel/Omega verifier | [compiler/pueir/kernel/go](compiler/pueir/kernel/go/) | Exit 0 -> 0 |
| Native circuits | [compiler/pueir/native](compiler/pueir/native/) | Exit 0 -> 0 |
| Typed stage implementation | [compiler/pueir/stages](compiler/pueir/stages/) | Omega native exit 2 -> 2; original diagnostic refusal retained |
| UTQC governance port | [quantum/utqc](quantum/utqc/) | Differential scope in governance audit |
| Original Quipper source | [archive/upstream/quipper](archive/upstream/quipper/) | Preserved independently of active Cabal build |

[Baseline / relocated gate results](evidence/manifests/v1/gate-results.tsv). The two Go verifiers are independent programs, not duplicate implementations.

The native pipeline supersedes earlier implementation snapshots retained in the technical reference; archived Quipper imports remain separate from the active build. Source-to-derived circuit semantic equivalence remains unestablished.

### Native compiler stages

| Stage | Operation | Implementation |
|---|---|---|
| S1 | Goldilocks field | [OmegaField.hs](compiler/pueir/stages/OmegaField.hs) |
| S2 | Polynomial algebra | [OmegaPoly.hs](compiler/pueir/stages/OmegaPoly.hs) |
| S3 | Resonance word | [OmegaResonance.hs](compiler/pueir/stages/OmegaResonance.hs) |
| S4 | Prime mask | [OmegaPrimeMask.hs](compiler/pueir/stages/OmegaPrimeMask.hs) |
| S5 | Discrete boundary lattice | [OmegaBoundary.hs](compiler/pueir/stages/OmegaBoundary.hs) |
| S6 | PIRTM lowering | [OmegaPirtm.hs](compiler/pueir/stages/OmegaPirtm.hs) |
| S7 | BDD | [UTQC port](quantum/utqc/) |
| S8 | Native quantum | [OmegaQuantum.hs](compiler/pueir/stages/OmegaQuantum.hs) |
| S9 | Linear ownership | [UTQC port](quantum/utqc/) |
| S10 | WORM seals | [OmegaSeal.hs](verify/omega/OmegaSeal.hs) |
| S11 | Governance | [UTQC port](quantum/utqc/) |
| S12 | Paper contracts | [OmegaPaper.hs](compiler/pueir/stages/OmegaPaper.hs) |

[Native pipeline](compiler/pueir/stages/NativeCompiler.hs) · [Typed acceptance](verify/omega/OmegaCompiler.hs) · [Acceptance predicates](verify/omega/OmegaKernel.hs) · [Shared SHA-256](compiler/pueir/common/src/Sha256.hs).

S4 masking is XOR obfuscation, not encryption. S5 is a discrete lattice model, not a proof of physical geometry. Executing all stages and preserving seals does not establish source-to-derived circuit semantics. Stage replay and formal release acceptance are separate gates.

## 6. Semantic Verification

| Domain | Contract |
|---|---|
| ATS | Linear resource ownership and capability conservation |
| Liquid Haskell | Semantic predicates and refinement invariants |
| Native replay | Operational equivalence and world restoration |
| Omega | Composition of verified acceptance conditions |
| WORM | Evidence integrity and history |

```sh
sh compiler/pueir/native/replay.sh all
make check-omega-native
make check-omega-go
make check-plumbline-001
make check-plumbline-001-worlds
sh kernel/inhibition/check.sh
sh kernel/fitness/check.sh
sh verify/contracts/check.sh
sh verify/refinement/pueir/verify.sh liquid
```

**PLUMBLINE-005** — [persistent linear authority (PR #14)](https://github.com/AHMADALIPARR/ahmads-plumbline/pull/14) merged at `fabd822`. Native transactional restoration and ATS controls passed; the exact recovered Liquid Haskell verifier produced the following scoped results.

### ATS constitutional contracts

| Contract | Machine-checked scope |
|---|---|
| DATUM_INVARIANCE | Commit and epoch advance retain the indexed datum |
| EPISTEMIC_ADMISSION | Abstract proof comes from a validated accepted bound verdict |
| LINEAR_AUTHORITY_CONSERVATION | Pending, commit and cancel preserve the episode count |
| CAPABILITY_NON_DUPLICATION | One typed capability is consumed exactly once per episode |
| EPOCH_ISOLATION | Commit requires matching datum and epoch |
| SEMANTIC_SYMMETRY | Two-label involutive reversal |
| STRICT_RECOVERY_DESCENT | Decreasing natural index in a finite recovery model |
| FITNESS_ADMISSIBILITY | Reward alone supplies no verification evidence |
| CONSTITUTIONAL_EQUILIBRIUM | Committed episode carries scoped invariant witnesses |

| Native contract gate | Recorded |
|---|---:|
| ATS source typechecks | 3/3 |
| Legacy runtime checks | 7/7 |
| Compiler-rejected negative controls | 6/6 |
| Bound verdict fixtures | 7/7 |
| Malformed or tampered wire controls | 14/14 |
| Omega predicate composition | 16/16 |
| Praxi discharges / unsafe casts | 0 / 0 |

[Linear proof implementation](verify/linear/linear_proofs.dats) · [C wire boundary](verify/linear/wire_boundary.c) · [Contract scope](verify/contracts/README.md) · [Execution evidence](evidence/contracts/execution.tsv).

The wire carries bound verdict data, not raw linear authority. The original arena capacity index is phantom; the symmetry theorem is bounded, and the recovery measure is not a ranking proof for every FSM trajectory. Persistent authorization is a separate extension of per-episode conservation.

### Persistent authority and native transaction replay

```text
QA5 proof ancestry + Vortex vote
              |
       bound verdict
              |
  ATS linear capability + Haskell journal replay
              |
   retained evidence -> fsync -> atomic rename -> fsync
              |
     Poplog restore / epoch advance
```

| Native authority result | Recorded |
|---|---:|
| ATS indexed conservation implementations | 4 |
| False conservation claim | Rejected |
| Issued / live / committed / cancelled | 5 / 0 / 3 / 2 |
| Issuance race / commitment race | 1 of 2 accepted each |
| Process-death controls | 3/3 |
| Rejected controls | 17 |
| Native Poplog restore | PASS |
| Live QA5/Vortex decisions / boundary controls | 6/6; 3/3 |
| Native gate exit | 0 |

```sh
sh research/plumbline-005/live-evidence/check.sh
sh research/plumbline-005/authority/check.sh
```

The tested registry is one trusted local namespace; commit means an authoritative journal transition, not atomic external side effects, distributed consensus or protection from whole-store rollback. The executable authority lane remains distinct from the read-only symbolic workspace. [Authority contract](research/plumbline-005/README.md) · [Native authority records](research/plumbline-005/authority/evidence/execution.tsv).

The persistent registry uses monotonic serials and epoch-bound identities. It never serializes a raw ATS capability: the current journal is validated before a fresh capability is constructed. Restore advances the epoch and cancels old live entries without reviving consumed authority.

```text
issued = live + committed + cancelled
     5 =    0 +         3 +         2
```

The bounded local test uses a 4 MB journal, 1 MiB retained objects and at most 10,000 issued capabilities. [Journal reducer](research/plumbline-005/authority/Journal.hs) · [ATS authority](research/plumbline-005/authority/Authority.dats) · [Poplog persistence](research/plumbline-005/authority/PersistentWorld.p) · [QA5/Vortex binding](research/plumbline-005/live-evidence/Bind.hs).

### Fresh Liquid verification

Machine-checked semantic specifications are the reference: PROVED requires fresh verifier discharge; REFUTED requires a reproducible counterexample; UNRESOLVED denotes an outstanding obligation; BLOCKED denotes a verifier/environment failure. Native execution and artifact integrity do not substitute for proofs.

```text
LIQUID HASKELL 0.8.10.7.1         RESULT
-------------------------------- -------
Original signature records           265
Verified signature records           192
Refuted signatures                    17
Unresolved signatures                 56
Environment-blocked signatures         0
Reported constraints checked         925
Source locks                       34/34
```

| Original gate | Result |
|---|---|
| Refinement | PASS; Game of Life, WorkBudget, BuildN; expected negative controls and CNOT error |
| Omega | Exit 1; all eight GADT negatives rejected; one diagnostic wording mismatch on GHC 8.10.7 |
| Panic FSM | PASS; 451 + 10 constraints, 86/86 and 15/15 native checks; original termination exemption retained |

Fourteen refuted signature records are intentional negatives. Three CNOT contracts have actual native counterexamples: the floating-point Bell concurrence is 1.0000000000000002, the Boolean equality with 1.0 is false, and an unrestricted State can yield concurrence 2.0. The original CNOT verifier error is preserved. The exact symbolic Bell identity is distinct from that floating-point implementation. No change to the specifications is credited.

[Semantic inventory](research/plumbline-005/authority/evidence/liquid-semantic-inventory.tsv) · [Toolchain and native proof records](research/plumbline-005/authority/evidence/liquid-toolchain.tsv) · [Persistent authority execution](research/plumbline-005/authority/evidence/execution.tsv) · [Live evidence binding](research/plumbline-005/live-evidence/evidence/execution.tsv).

The recovered verifier is Liquid Haskell 0.8.10.7.1 with liquid-fixpoint 0.8.10.7, GHC 8.10.7 and Z3 4.8.12. Source locks and original annotations were retained. The 192 verified signatures and 925 reported constraints are not counts of distinct theorems. Original gate 2 remains nonzero, and the unresolved and refuted original contracts withhold release authority.

## 7. Native Dex Qualification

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

[Native execution and recovery evidence](evidence/dex/recovery/qualification.tsv) · [Coverage boundary](evidence/dex/recovery/coverage-boundary.tsv) · [Per-definition operation ledger](array/dex/validation/coverage/operations.tsv) · [Restoration commands](array/dex/validation/recovery/README.md).

Historical `mooreStep` remains identity, not Game of Life; the explicit negative control is retained. The remaining 27 definitions have independent finite coverage, not native Dex execution credit.

Compiler recovery measurement (not mathematical kernel speed): resumed Stack build linked Dex with 121/121 dependencies reused; total wall time 93.44 s, peak RSS 728,584 KiB, zero swap, executable 134,410,944 bytes. Subsequent Cabal copy exited 1 on missing static/index.js; the linked binary passed fresh native replay. [Native linker timing](evidence/dex/recovery/link-time.txt).

## 8. Original Repository Architecture and Lowering

```mermaid
graph TD
  UA[compiler/pueir/frontend/UA/uiee.ua] --> DSL[compiler/pueir/frontend/QuantumDSL.hs]
  DSL --> QASM[quantum/qasm/*.qasm]
  DSL --> QTD[compiler/pueir/frontend/QuantumToDense.hs]
  QTD --> Dense[runtime/native/dense_parlog.c]
  Main[archive/upstream/haskell/Main.hs] --> GC[runtime/native/raw_gc.c]
  Main --> Parlog[kernel/logic/parlog/parlog.dtd]
  Liquid[verify/refinement/Liquid/] --> DSL
  Quipper[archive/upstream/quipper/] --> DSL
  Dex[array/dex/original/] --> Liquid
  ATS[verify/linear/] -.-> Dense
```

| Directory | Contents | Build status |
|-----------|----------|--------------|
| `runtime/cli/` | Cabal executable | Built |
| `compiler/`, `kernel/`, `array/`, `archive/upstream/haskell/` | Haskell, Curry, Dex, Lisp, UA | Historical: partial |
| `runtime/native/` | C runtime | Built |
| `verify/linear/` | ATS linear proofs | Native ATS verified; not linked into Cabal |
| `quantum/qasm/` | OpenQASM circuits | Not compiled |
| `compiler/scala/` | Header processor | Not built |
| `docs/` | Architecture, theorems, SVGs | Documentation |
| `nix/` | Flake | Optional |

Inspection of the Haskell import lists shows no cycles. `QuantumToDense` imports `DenseMorph`. `DenseMorph` imports the FFI declarations. The DSL imports nothing from the dense runtime.

## 9. Mathematical Foundations

### Dense term representation

A `DWord` is a 64-bit word with a 3-bit tag in the low bits:

```text
w = (v << 3) OR t,  t ∈ {0, 1, 2}
```

corresponding to `D_INT`, `D_VAR`, and `D_UNBOUND`. Payload extraction:

```text
word_val(w) = w >> 3
```

The arena holds `MAX_TERMS = 65536` words. Allocation is a bump pointer.

### Suspension mask

```text
v ∈ wait_mask(g)  iff  input-mode argument v is unbound.
```

Binding executes

```text
wait_mask(g) := wait_mask(g) AND NOT (1 << v)
```

then promotes if the mask becomes zero. After every public operation `ready_mask ⊆ active_mask`.

### Simplified concurrence

```text
C = 2 × |a00 × a11 − a01 × a10|.
```

The ideal normalized Bell state yields `C = 1`. The original floating-point implementation is tested separately in Section 6.

### Landauer work budget

```text
W_net_incl_prep = −2 k_B T ln(2)
```

under the sign conventions of `coherentDemonWorkPerBit`.

### QEC resource counts

| Variant | `[[n,k,d]]` | Data / logical | 256 logical | Ancillas |
|---------|-------------|----------------|-------------|----------|
| Steane | [[7,1,3]] | 7 | 1792 | 6 |
| Surface-17 | [[9,1,3]] | 9 | 2304 | 8 |
| Color 6.6.6 `d=3` | [[7,1,3]] | 7 | 1792 | flag |
| Color 4.8.8 `d=5` | [[17,1,5]] | 17 | 4352 | flag |

## 10. Complete Source Inventory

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

## 11. Parallel Logic Programming

**Source.** `archive/upstream/haskell/Main.hs`, `kernel/logic/parlog/parlog.dtd`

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

## 12. Dense Runtime

**Source.** `runtime/native/dense_parlog.c`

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

Rule: at time `t`, slot `i` is marked if bit `((i + t) mod 16)` is set; density follows a sine envelope.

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

## 13. Memory Management

**Source.** `runtime/native/raw_gc.h`, `runtime/native/raw_gc.c`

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

## 14. Curry and Haskell Integration

**Sources.** `archive/upstream/haskell/DenseFFI.curry`, `archive/upstream/haskell/External_DenseFFI.hs`, `compiler/pueir/frontend/DenseMorph.hs`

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

## 15. ATS Linear and Affine Types

**Sources.** `verify/linear/linear_proofs.dats`, `verify/linear/affine_stack.dats`

```ats
dataviewtype lin_stack (n: int) =
  | LinNil (0) of ()
  | {n:nat} LinCons (n + 1) of (int, lin_stack (n))
```

`theorem_push_pop` restores length. `lin_drop` consumes remaining stacks. Not linked into Cabal.

| Native verification | Observed |
|---|---:|
| Indexed ATS implementations | 3/3 typechecks |
| Static negative controls | 6/6 rejected |
| Malformed boundary wires | 14/14 rejected |
| Composed acceptance predicates | 16/16 |
| Persistent authority indexed transitions | 4 accepted proofs |
| Persistent authority crash points | 3/3 |
| Persistent authority negative controls | 17 rejected |
| Capability accounting | 5 issued = 0 live + 3 committed + 2 cancelled |

[Linear contracts](evidence/contracts/execution.tsv) · [Persistent authority](research/plumbline-005/authority/evidence/execution.tsv).

## 16. Quantum DSL

**Source.** `compiler/pueir/frontend/QuantumDSL.hs`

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

## 17. Quantum Error Correction

| Variant | Slice width | Named gates |
|---------|-------------|-------------|
| Steane | 7 | `rx_logical`, `cx_logical` |
| Surface-17 | 9 | `rx_surface17`, `cx_surface17` |
| Color 6.6.6 d=3 | 7 | `rx_color666`, `cx_color666` |
| Color 4.8.8 d=5 | 17 | `rx_color488`, `cx_color488` |

`checkThreshold` returns the estimate `0.1 (p / p_th)^((d+1)/2)` or `Left`.

`dense_steane_decode` maps a 6-bit syndrome to packed error indices. `dense_steane_correct` is a placeholder.

## 18. Quipper Circuit Architecture

| Module | Path | Role |
|--------|------|------|
| Native circuits | `quantum/circuits/PUEIR/Circuits.hs` | Bell, measurement instructions, controlled register-battery coupling |
| Local PUEIR circuit algebra | `compiler/pueir/native/circuit/` | Checked gate construction and state-vector reference |
| Original drafts | `archive/upstream/quipper-demos/` and `archive/upstream/quipper/GameOfLifeCirc.hs` | Archival; not built |

The native Bell circuit uses H then control-first CNOT. See [the archival notes](archive/upstream/quipper-demos/README.md) for the old argument-order mismatch and the scope of the new operations.

## 19. DemonHole Geometry

**Source.** `archive/upstream/haskell/AhmadsPlumbline/DemonHole.hs`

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

Base-case angle: `g β`. Cross-coupling angle: `g / N`. Base case applies GJW + swap.

## 20. SYK Quantum Physics

| Module | Path | Role |
|--------|------|------|
| Majorana | `archive/upstream/quipper/SYK/Majorana.hs` | Algebra |
| Couplings | `archive/upstream/quipper/SYK/Couplings.hs` | Seeded values |
| Hamiltonian | `archive/upstream/quipper/SYK/Hamiltonian.hs` | Structure |
| TimeEvolution | `archive/upstream/quipper/SYK/TimeEvolution.hs` | Stub |
| Scrambling | `archive/upstream/quipper/SYK/Scrambling.hs` | Growth proxy |
| ThermofieldDouble | `archive/upstream/quipper/SYK/ThermofieldDouble.hs` | TFD |
| WormholeCoupling | `archive/upstream/quipper/SYK/WormholeCoupling.hs` | Double-trace |

Couplings are uniform on a scaled interval, not Gaussian. `timeEvolve` is a single RZ per coupling. TFD is a product of two-qubit states.

## 21. Dex Array Parallelism

| Module | Path | Role |
|--------|------|------|
| CategoryTheory | `array/dex/original/CategoryTheory.dex` | Compose, id, tensor |
| QuantumEntanglement | `array/dex/original/QuantumEntanglement.dex` | Bell, GHZ, CNOT |
| LSystem | `array/dex/original/LSystem.dex` | Rewrites |

`compose` is matrix multiplication. `tensor` is Kronecker. `prepareBell` yields `bellPhiPlus`. L-systems produce strings only.

## 22. Quantum Cellular Automata

| Module | Path | Role |
|--------|------|------|
| CellularAutomaton | `array/dex/original/CellularAutomaton.dex` | Elementary CA |
| QuantumCA_APL | `array/dex/original/QuantumCA_APL.dex` | Amplitude CA |
| EntanglementToLife | `array/dex/original/EntanglementToLife.dex` | Measurement to Life |
| GameOfLife | `array/dex/original/GameOfLife.dex` | Life front-end |

`qcaStep` does not preserve L2 norm. `measureThreshold` uses 0.5 by default.

The binder's Life runs as a Haskell demo: `dexStepFlat` now applies
the per-cell rules across the grid (it used to return its input
unchanged) and `life-demo` prints a blinker and a glider. See
the Addendum at the top. The original Dex `mooreStep` and `lifeStep` are identity placeholders. Native Dex 25e2e389 was recovered and executed: Rule 30/90 and all six elementary CA definitions have translated finite native coverage; the identity-versus-Life discrepancy is explicitly rejected. See Sections 21 and 7.

## 23. LiquidHaskell Verification

| Name | Source | Statement | Native verifier result |
|------|--------|-----------|------------------------|
| `theorem_cnot_entangle` | CNOTTheorem.hs | `calcDeg bellPlus == 1.0` | Native False; module ERROR |
| `netIsNegativeTwo` | WorkBudget.hs | `netInclPrep == -2 * landauer` | SAFE, 2 constraints in module |
| `nextState` | GameOfLifeBinder.hs | Birth / survival | SAFE, 432 constraints in module |

Work-budget expansion:

```text
W_prep = L
W_sort = −L
W_erase = −L
W_battery_extract = −L
W_net_incl_prep = −2L
```

Game-of-Life binder is approximately 950 lines; core logic is in `nextState`, `countNeighbours`, `stepCell`.

## 24. Additional Language Systems

**UA.** `compiler/pueir/frontend/UA/uiee.ua` contains InitState, CNOT, Entangle, CalcDeg, FibSeq, manifold step, and Q# ManifoldGreedyStep. Partitioned by `FibSeq`, `include`, `namespace`.

**Scala.** `compiler/scala/QiskitTranspiler.scala` extracts qubit register size and emits a normalized header.

**Lisp.** `kernel/logic/qa5/qa5-reactive.lisp` is isolated.

**SGML.** `kernel/logic/parlog/parlog.dtd` defines the document structure. Parser does not validate against the DTD.

## 25. Algorithms and Complexity

| Operation | Complexity | Notes |
|-----------|------------|-------|
| `dense_next_ready` | `O(1)` | Count-trailing-zeros |
| `dense_bind` | `O(w)` | `w` waiting goals |
| Allocation | `O(1)` | Bump pointer |
| Dereference | `O(c)` | Chain length; no cycle detection |
| Emitter unroll | `O(N)` | After loop expansion |

Boyer–Moore builds bad-character (256) and good-suffix tables. LinearTypes wrapper frees buffers exactly once if the continuation terminates.

### Measured compiler lowering

| Workload | Input | Output | CPU time |
|---|---:|---:|---:|
| PIRTM MatMul lowering (run 1) | 10,000 ops | 20,000 gates | 6.137 ms |
| PIRTM MatMul lowering (run 2) | 10,000 ops | 20,000 gates | 5.243 ms |
| PIRTM MatMul lowering (clean rebuild) | 10,000 ops | 20,000 gates | 5.026 ms |

CPU time from System.CPUTime (GHC 8.10.7, -O2; forces the length of the emitted gate list); individual historical observations, not a stable throughput estimate or wall-clock measurement. [S6 benchmark evidence](evidence/historical/compiler/pueir/stages/S6-PIRTM-EVIDENCE-2026-12-30.md).

## 26. Build and Dependencies

```bash
cabal --config-file=/dev/null build all --offline
cabal --config-file=/dev/null test native-circuits --offline --test-show-details=direct
cabal --config-file=/dev/null run ahmads-plumbline --offline
cabal --config-file=/dev/null run life-demo --offline
```

The empty Cabal configuration prevents repository bootstrap on a fresh machine. The root Cabal library uses only GHC's `base` plus local C sources, compiled with `-O2 -Wall -Wextra`. Its `Quipper.Circuit` and `Quipper.Gates` module names resolve to the repository-owned PUEIR definitions. The Cabal project does not depend on upstream Quipper packages, the former `vendor/quipper-utils` tree (preserved at `5fdc225`), QuickCheck, or Liquid Haskell; the Liquid refinements remain available for separate verification.

Nix: `nix develop` provides shell with `ats2`, `gcc`, `gdb`, `opensp`, plus `sbcl` and `racket` on the recovery branch (`nix/flake.nix`; inputs unpinned, no `flake.lock`, Nix not verified on this host).

CI: Haskell job (GHC 9.6.6, Cabal 3.10) and C compilation job. No artifacts.

## 27. Testing and Verification

Historical verification snapshot with current native and formal results in the tested rows; detailed evidence in Sections 2–7.

| Item | Source | Tool | Observed |
|------|--------|------|----------|
| C compilation | `runtime/native/*.c` | gcc | Local exit 0 (gcc 13.3.0); CI c-bits success on `b89cc4cd` |
| Cabal build | `.cabal` | cabal | Offline build uses the GHC boot package database; V1 old/new build and test exit 0 |
| Game of Life demo | `runtime/cli/LifeDemo.hs` | cabal | Blinker period 2 True, glider shift True, exit 0 (see the Addendum) |
| Liquid refinements | `verify/refinement/Liquid/*.hs` | Liquid 0.8.10.7.1 | Original snapshot not run; PR #14 verified 192 signature records across required gates, 925 reported constraints (Section 6) |
| ATS linear types | `verify/linear/*.dats` | ATS/Postiats 0.4.2 | Original snapshot not run; 3/3 indexed typechecks, 6/6 negative controls; relocated ATS gate passed |
| QASM syntax | `quantum/qasm/*.qasm` | manual | Inspected |

The `native-circuits` suite exercises Bell amplitudes, measurement instructions, register-battery coupling and rejection of invalid circuit inputs.

## 28. QA5 native symbolic recovery (branch `plumbline-recovery`)

Historical recovery snapshot. Subsequent native Poplog restoration is recorded in Sections 4 and 2.

Recovered, compiled and executed natively. Originals preserved
byte-for-byte: `kernel/logic/qa5/qa5-reactive.lisp`
(sha256 `05326211…5562`) and `kernel/logic/qa5/proof-popped.txt`
(sha256 `32df5741…ce26`). The mixed Lisp/Racket file was split into
`kernel/logic/qa5/qa5-core.lisp` (Common Lisp) and
`kernel/logic/qa5/qa5-reactive.rkt` (`#lang racket`, line 1). The Lisp engine
is not connected to the dense C runtime; no such connection is claimed.

```
  kernel/logic/qa5/qa5-core.lisp  -- SBCL 2.2.9 --> resolution / QA5
  kernel/logic/qa5/qa5-reactive.rkt -- Racket 8.10 --> reactive engine
        |                         |
        +-- normalised output ----+-- diff (parity)
  kernel/logic/qa5/proof-popped.txt (preserved, historical trace invalid)
  docs/qa5-verified-trace.txt (separate verified Socrates trace)
```

| Check | Runtime | Passed | Failed | Exit |
|-------|---------|--------|--------|------|
| 01-27 regression | SBCL 2.2.9.debian | 27 | 0 | 0 |
| 01-27 regression | Racket v8.10 [cs] | 27 | 0 | 0 |
| Proof replay (7+7) | SBCL + Racket | 14 | 0 | 0 |
| Symbol interface v1 (7+7) | SBCL + Racket | 14 | 0 | 0 |
| Runtime parity (diff) | SBCL vs Racket | 1 | 0 | 0 |
| Poplog (historical) | not installed | 0 | 0 | 2* |
| Poplog lifecycle reconstruction | V16.0001 | 1 restore/replay equivalence, 4/4 lifecycle rejections, 2/2 tamper rejections | 0 | 0 |

\* Historical unavailable-runtime result (exit 2). Native Poplog V16.0001 was subsequently recovered and its lifecycle restoration gate passed on the original and relocated tree; SBCL results remain separate. [Native world reconstruction](evidence/contracts/world-reconstruction/execution.tsv).

| Target | Command |
|--------|---------|
| `check-lisp` | `sbcl --script kernel/logic/qa5/check-qa5.lisp` |
| `check-racket` | `racket kernel/logic/qa5/check-qa5.rkt` |
| `check-qa5` | both suites above |
| `check-proof-replay` | corrected Socrates replay, both runtimes |
| `check-symbol-interface` | symbol contract v1, both runtimes |
| `check-runtime-parity` | normalised-output diff |
| `check-poplog` | native Poplog restoration; fails closed when runtime unavailable |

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

## 29. Public API and Symbol Index

| Symbol | Location | Kind |
|--------|----------|------|
| `dense_alloc_var` | `runtime/native/dense_parlog.c` | function |
| `dense_bind` | `runtime/native/dense_parlog.c` | function |
| `dense_next_ready` | `runtime/native/dense_parlog.c` | function |
| `dense_steane_decode` | `runtime/native/dense_parlog.c` | function |
| `theorem_cnot_entangle` | `verify/refinement/Liquid/CNOTTheorem.hs` | refinement |
| `netIsNegativeTwo` | `verify/refinement/Liquid/WorkBudget.hs` | refinement |
| `theorem_push_pop` | `verify/linear/linear_proofs.dats` | linear lemma |
| `checkThreshold` | `compiler/pueir/frontend/QuantumDSL.hs` | runtime guard |
| `ahmad_plumbline_udh` | `archive/upstream/haskell/AhmadsPlumbline/DemonHole.hs` | circuit |
| `lowerToCircuits` | `compiler/pueir/frontend/QuantumDSL.hs` | function |
| `toOpenQASM3` | `compiler/pueir/frontend/QuantumDSL.hs` | function |
| `prepareBell` | `array/dex/original/QuantumEntanglement.dex` | function |

## 30. Reproducibility

Dense runtime and quantum emitters are deterministic given inputs. Coupling generator is seeded and deterministic. The original dense runtime does not write persistent state to disk; the later symbolic-world and authority runtimes explicitly save images and journals. CI pins GHC 9.6.6; Nix flake does not.

## 31. Licensing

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



## 32. Quipper Turing directory

Binary serialization and checksums are handled in Go. Typed circuit semantics and transformations are handled in Haskell.

| Path | Language | Role |
|------|----------|------|
| `archive/upstream/quipper/Turing.go` | Go | Binary format, SHA-256 / CRC32 / FNV checksums, manifests, `TuringError` codes |
| `archive/upstream/quipper/Turing.hs` | Haskell | Typed semantics, error-code mapping, manifest and trace validation |
| `archive/upstream/quipper/Gates.hs` | Haskell | `GateType` enumeration, `Gate` record, `validateGate` |
| `archive/upstream/quipper/Circuit.hs` | Haskell | `Circuit` / `Wire`, depth, qubit counts, `addGate`, `reverseCircuit` |

### Shared error codes

Both sides use the same numeric order:

```
ErrNone, ErrInvalidMagic, ErrUnsupportedVersion, ErrChecksumMismatch,
ErrGateCountMismatch, ErrWireCountMismatch, ErrEmptyCircuit,
ErrInvalidGate, ErrDuplicateWire, ErrQubitCountMismatch
```

Go owns serialization and checksum computation. Haskell owns gate and circuit validation and maps `CircuitError` to `TuringError`.

