# Architecture

## Subsystems

| Subsystem | Language | Location | Role |
|-----------|----------|----------|------|
| Dense PARLOG | C | `runtime/native/dense_parlog.c` | Bit-mask scheduling arena |
| Raw GC | C | `runtime/native/raw_gc.{h,c}` | Mark-sweep term heap |
| Boyer-Moore | C | `runtime/native/boyer_moore.c` | Raw byte search |
| Quantum DSL | Haskell | `compiler/pueir/frontend/QuantumDSL.hs` | Circuit AST and OpenQASM emitters |
| Dense morph | Haskell | `compiler/pueir/frontend/DenseMorph.hs` | Linear morph into dense slots |
| Liquid refinements | Haskell | `verify/refinement/Liquid/` | Work budget and concurrence |
| Quipper circuits | Haskell/Quipper | `archive/upstream/quipper/`, `archive/upstream/haskell/AhmadsPlumbline/` | Circuit construction |
| SYK model | Haskell/Quipper | `archive/upstream/quipper/SYK/` | Majorana SYK and wormhole coupling |
| ATS linear | ATS | `verify/linear/` | Affine and linear stacks |
| Curry FFI | Curry | `src/DenseFFI.curry` | External declarations |
| Lisp reactive | Lisp | `kernel/logic/qa5/` | Legacy reactive sketch |
| Scala transpiler | Scala | `scala/` | Pure-Scala QASM processor |
| QASM circuits | OpenQASM 3.0 | `qasm/` | Steane, Surface-17, color code |
| UA source | UA | `src/UA/uiee.ua` | Source pipeline |
| Parlog DTD | SGML | `src/Parlog/parlog.dtd` | Document structure |

## Entry points

- Cabal executable: `app/Main.hs` (depends on library)
- Library demo: `src/Main.hs` (not the package entry point)

## Current repository map

[Repository map and pinned inventory](../archive/milestones/v0/repository-map.md) separates root builds, native replay, preserved sources, research packages and evidence.
