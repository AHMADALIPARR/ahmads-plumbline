# PUEIR — native circuit algebra (PUEIR-002 / PUEIR-005 / PUEIR-004)

Stacked on PR #4 (`compiler/pueir/kernel/`, `compiler/pueir/closure/`, `compiler/pueir/common/`).
This directory adds only the unique and superseding native work from
PUEIR-002, PUEIR-005 and PUEIR-004; it does not duplicate PR #4's
kernel, SHA-256 module, Dex scripts, or PUEIR-003 closure. The
differential audit is in `evidence/differential-audit-2026-12-30.md`
(126 files compared: 28 byte-identical and 1 semantically
equivalent excluded, 37 unique + 2 superseding implementations
included, 0 conflicts, 58 unique verification-evidence files).

## Layout

- `circuit/` — the native circuit algebra (PUEIR-002): the recovered
  repo Quipper modules (Gates, Circuit, Turing) with the Word16 /
  Gate / CircuitError repairs, the native Circ monad, the inverse
  construction, the state-vector semantics, the DemonHole circuit,
  the circuit S-expression codec, and the shared Dex value parser.
  Drivers: `driver/Main.hs` (Phase 14: turing 41/41, sexpr 7/7,
  demonhole 19/19, crosscheck-v1 4/4) and `driver/Main2.hs`
  (PUEIR-002: all 118/118).
- `compiler/pueir/kernel/go/` (PR #4's Go directory, extended by this PR)
  — the Go v2 serialization (PUEIR-002 §6, PUEIR-005 §5): the
  complete v2 marshal/unmarshal, the canonical validation, the
  S-expression parser, and the TDagger (20) / ControlledPhase
  (21) extension codes. Tests: 23/23, `go vet` exit 0. These
  files extend the same `package main` Turing implementation PR
  #4 already has there (Turing.go + verify.go), so no copy of
  Turing.go is staged. The drivers write their cross-fixture
  files into that directory.
- `semantic-closure/` — the PUEIR-005 semantic closure driver (Main5.hs):
  Pauli Y (4 checks), controlled_phase (9), T-dagger (9),
  corrected DemonHole inversion (27), unified fixtures (13).
  All 62/62, crosscheck5 8/8.
- `equivalence/` — the PUEIR-004 canonical cross-backend
  equivalence driver (Main6.hs) and its Dex scripts: Rule 30 (8),
  Rule 90 (8) and Life (512) local configurations, compared
  three ways (Haskell, native Dex, Boolean circuit), plus 11
  boundary checks. All 37/37.
- `dex/` — the recorded native Dex outputs the drivers verify
  against: the 6 PUEIR-003 outputs, the CAReconcile and Life2D
  outputs (the 2D Life extension), and the PUEIR-004 outputs.
- `evidence/` — the evidence files and run logs (PUEIR-001
  Phase 14, PUEIR-002, PUEIR-005, PUEIR-006) and the audit.
- `kernel-output/` — the two kernel output files not in PR #4
  (demonhole-n2.trace, go-verify.txt).
- `replay.sh` — the consolidated clean replay harness (below).

## T-dagger representation

Two representations coexist because they are in different type
systems. PR #4's kernel carries T-dagger as `gateInverse = True`
on a T gate (Pueir3/Phase.hs); that flag has no Go GateType
code, so a flagged gate is not Go-serializable (PR #4's own
`goSerializableGate` returns False for it). The native algebra
here carries T-dagger as a real GateType (code 20) with a Go
code, so it round-trips through the v2 format. The mathematical
content is identical (T-dagger = T^7, lowered to 7 T gates;
DemonHole N=2 logical 26 / lowered 38 on both sides).
ControlledPhase (code 21) is likewise a real gate; the earlier
ControlledRz adapter was proved non-equivalent by execution
(it moves |01> and gives e^{i theta/2} on |11>; ControlledPhase
does not move |01> and gives e^{i theta}).

## The 13/13 scope

QUIPPER_SYMBOLS_SEMANTICALLY_VERIFIED=13 means the 13 consumed
Quipper symbols are verified against the locally implemented
consumed contracts (the matrices and conventions recovered from
the repo's call sites and the standard meanings of the gate
names). It is not universal equivalence to upstream Quipper:
`controlled_phase` and `reverse_geometry` are UNBOUND in
Quipper 0.9.0.0 (zero definitions in the 0.9.0.0 sources), so no
equivalence to an upstream definition is claimed for them.

## Replay

`sh compiler/pueir/native/replay.sh [kernel|driver|driver2|driver5|driver6|go|all]`
(default: all). Rebuilds the kernel and the four drivers with
GHC 8.10.7 (base only, overridable with `GHC=...`), runs the Go
tests, and reports each suite. Exit 0 only if every selected
suite passes. The drivers verify against the recorded Dex
outputs staged here; no Dex executable is required to replay.
Re-running the Dex scripts themselves needs the Dex 0.1.0.0
executable (not in the repo) and is recorded in `dex/` and in
the evidence files.

## Status

ACCEPTANCE_STATUS=DEADLOCK. The replay harness is reproducibility
evidence: it replays the recorded results from clean rebuilds
under independently controlled verification, but the
implementation agent also controls the verifier, so it does not
establish independent verification authority. No independent
verifier of the full kernel has run. HISTORICAL_DEBT=156
(SEDP/ZDRDG ledger, unchanged). NEW_APPLICATION_DEPENDENCIES=0.
