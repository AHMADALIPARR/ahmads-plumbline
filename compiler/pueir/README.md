# PUEIR — Plumbline Universal Expression Intermediate Representation

Canonical, typed S-expression IR unifying the existing computational
architecture. Haskell is the semantic authority; Go Turing is the
binary serialization authority; Dex is the native array-computation
backend; Liquid Haskell is the refinement verifier. No existing
source file is modified by this addition.

## Layout

- `kernel/` — PUEIR-001: the base-only Haskell semantic kernel
  (S-expression lexer/parser/printer, typed AST, elaboration,
  exact arithmetic, circuits, DemonHole n=1, Go Turing framing,
  OpenQASM). Harness 50/50, exit 0.
- `closure/` — PUEIR-003: algebraic closure on top of the kernel
  (exact T-dagger phase algebra, inverse-gate lowering v1/v2,
  canonical validation contract, DemonHole n=2 full path,
  native Dex cross-backend checks, geometry recovery, Liquid
  enumeration). Harness 78/78, exit 0; Dex 5/5 comparable matches;
  Go round-trip verified.
- `common/src/Sha256.hs` — the SEDP-002 native SHA-256 module
  (base only, written for this project), shared by both. No copy
  of any third-party code.

## Results (PUEIR-003)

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

Full record: `closure/README-PUEIR-003.md`, `closure/output/report.txt`.

## What is NOT claimed

- No T-gate matrix exists in the repo; the T convention used is the
  standard one, adopted explicitly, not recovered.
- b(r), Phi(r), throat conditions and embedding equations do not
  exist in the repo; 0 geometry obligations are verified.
- The Liquid verifier is not available (fixpoint binary is a
  macOS Mach-O); 0 refinement obligations are discharged.
- Dex `mooreStep` is an identity placeholder in the original;
  the Dex Life result mismatches the Haskell Life step, recorded.
- No independent verifier of the full kernel has run; acceptance
  stays DEADLOCK under SEDP-001.

## Building

Requires GHC 8.10.7 (base only, no cabal/Hackage), Go 1.22, and the
stack-built Dex 0.1.0.0 executable (set `DEX` to its path; the
default in `closure/build.sh` is the author's workspace path).

```
cd compiler/pueir/closure && sh build.sh
```

This replays the kernel, builds and runs the closure harness, runs
Dex on the six canonical scripts, runs the Go verifier on the N=2
frame, and writes `closure/output/report.txt`.

## Packaging notes (this PR vs the isolated workspace)

The code is unchanged except for these packaging adaptations:
- `kernel/build.sh` and `closure/build.sh` use relative paths
  (`../common/src`, `../kernel/src`) instead of the author's
  absolute workspace paths.
- `closure/src/Main.hs`: `repoPath` is `"../../"` (the repo root
  relative to `compiler/pueir/closure`) instead of the author's absolute
  workspace path, so the Liquid files are read from this checkout.
- `common/src/Sha256.hs` is the SEDP-002 module, included so the
  kernel is self-contained in the repo instead of reaching back
  into the author's workspace.
- The local `lib/libgmp.so` symlink used as a linker workaround on
  the author's host is NOT included; a host needs libgmp.so for
  GHC linking (the system OS-intent replay restored it there).
