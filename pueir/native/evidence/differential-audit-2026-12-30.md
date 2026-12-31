# PUEIR-006 Differential Audit — PUEIR-002/005 vs PR #4

Date: 2026-12-30. PR #4 head (verified live by fetch):
`11ea01c6f94947e50f7270701dbaaf2b3f88505c` (branch
`pueir-003-algebraic-closure`, 49 files under `pueir/`).
The user text said "47-file"; the verified count is 49.

Scope: every PUEIR-002/005 source file compared against PR #4's
49 files, by SHA-256 byte comparison and by reading the
implementations. FILES_COMPARED=126 (pueir-001 23, phase14 49,
pueir-005 24, pueir-006 13, Dex scripts/outputs 16, Sha256 1).
Build artifacts (.o, .hi, binaries, build/ dirs), the workspace
replay script (verify.sh, workspace-specific paths) and the
regenerable binary demonhole-n1.bin are excluded from the count.

## Classification summary

| class | count | disposition |
|---|---|---|
| BYTE_IDENTICAL | 28 | EXCLUDED from the PR (already in PR #4) |
| SEMANTICALLY_EQUIVALENT | 1 | EXCLUDED (PR #4's version is the staged one) |
| UNIQUE_IMPLEMENTATION | 37 | INCLUDED in the stacked PR |
| SUPERSEDING_IMPLEMENTATION | 2 | INCLUDED (supersede the flag-based T-dagger for the serialization path) |
| CONFLICTING_IMPLEMENTATION | 0 | none found |
| UNIQUE_VERIFICATION_EVIDENCE | 58 | INCLUDED in the stacked PR |
| TOTAL | 126 | |

DUPLICATES_EXCLUDED=29 (28 byte-identical + 1 semantically equivalent).

## BYTE_IDENTICAL (28) — excluded, already in PR #4

PUEIR-001 kernel (20), all under `pueir/kernel/` in PR #4:
src/Main.hs, src/Pueir/SExpr.hs, src/Pueir/Types.hs,
src/Pueir/Elab.hs, src/Pueir/Circuit.hs, src/Pueir/DemonHole.hs,
src/Pueir/Backend.hs, src/Pueir/Refinement.hs,
src/Pueir/Turing.hs, README-PUEIR-001.md, go/Turing.go,
go/verify.go, output/report.txt, output/demonhole-n1.manifest,
output/demonhole-n1.qasm, output/demonhole-n1.trace,
fixtures/bell.pueir, fixtures/demonhole-n1.pueir,
fixtures/life.pueir, fixtures/rule90.pueir.

Shared SHA-256 module (1): sedp-002-engine/src/Sha256.hs =
PR #4 `pueir/common/src/Sha256.hs`.

Dex scripts (6), all under `pueir/closure/dex/` in PR #4:
rule30.dx, rule90.dx, life.dx, bell.dx, compose.dx, kronecker.dx.

Go Turing (1): pueir-001-phase14/go/Turing.go =
PR #4 `pueir/kernel/go/Turing.go` (the same header-fixed repo copy).

## SEMANTICALLY_EQUIVALENT (1) — excluded

pueir-001/build.sh. PR #4's `pueir/kernel/build.sh` is the staged
version of the same build: `-i../common/src` (pointing at PR #4's
`pueir/common/src/Sha256.hs`) instead of `-i../sedp-002-engine/src`,
and `${GHC:-$HOME/.ghcup/ghc/8.10.7/bin/ghc}` instead of a fixed
path. Same compiler, same flags, same result. PR #4's version is
kept; the workspace version is not staged.

## UNIQUE_IMPLEMENTATION (37) — included

Native Circ algebra and recovered repo modules (phase14 hs, 10):
Circ.hs (native Circ monad), CircuitSExpr.hs (circuit S-expr
encode/decode), SExpr.hs (Go-facing S-expr), Semantics.hs
(state-vector simulation), Quipper/Gates.hs (recovered repo
Gates + TDagger/ControlledPhase), Quipper/Circuit.hs (recovered
repo Circuit + total duplicate-wire fix), Quipper/Turing.hs
(recovered repo Turing + CircuitError fix), DexValue.hs (the
single shared Dex value parser), driver/Main.hs (Phase 14 driver),
driver/Main2.hs (PUEIR-002 driver).

Go v2 serialization + canonical validation (phase14 go, 9):
canonical.go (canonical validation in Go), canonical_test.go,
format_v2.go (complete v2 marshal/unmarshal), format_v2_test.go,
sexpr.go (Go S-expr parser), gates_ext.go (TDagger/ControlledPhase
codes 20/21), serialization5_test.go, turing_test.go, go.mod.
PR #4's Go side is only the original v1 Turing.go (byte-identical,
excluded) and verify2.go (a verifier, not a serializer); it has
no v2 serializer and no Go canonical validator. These 9 files are
staged into PR #4's `pueir/kernel/go/` directory (they extend the
same `package main` Turing implementation there), so no copy of
Turing.go is staged and no `pueir/native/go/` directory exists.

Go cross-language fixtures (phase14 go, 9 .sexp): corpus.sexp,
cross-fixture.sexp, cross-decoded.sexp, cross-fixture-v2.sexp,
cross-decoded-v2.sexp, cross-fixture5.sexp, cross-decoded5.sexp,
cross-fixture5-lowered.sexp, cross-decoded5-lowered.sexp.

PUEIR-005 driver (2): pueir-005/hs/Main5.hs (semantics5 /
demonhole5 / fixtures5 / crosscheck5), fixtures/unified.sexp.

PUEIR-004 equivalence (5): pueir-006/hs/Main6.hs (Boolean-circuit
evaluator + the 528-configuration driver), dex/CA8.dx,
dex/CABoundary.dx, dex/Life512.dx, dex/LifeBoundary.dx.

Dex 2D / reconciliation scripts (2): sedp-006-execution/dex-run/
CAReconcile.dx (6-generation ring reconciliation), Life2D.dx
(the 2D Life extension: block/blinker/glider, dead borders).

## SUPERSEDING_IMPLEMENTATION (2) — included

Inverse.hs and DemonHoleCirc.hs. They supersede PR #4's
flag-based T-dagger representation (Pueir3/Phase.hs +
Pueir3/Lowering.hs, which carry T-dagger as `gateInverse = True`
on a T gate) FOR THE SERIALIZATION PATH ONLY: the flag has no
Go GateType code, so a flagged gate is not Go-serializable
(PR #4's own `goSerializableGate` returns False for it). The
native TDagger is a real GateType (code 20) with a Go code, so
it round-trips through the v2 format (verified: 2 complete
round-trips, corrected + lowered). The mathematical content is
identical (T-dagger = T^7, lowered to 7 T gates; DemonHole
N=2 logical 26 / lowered 38 on both sides), and PR #4's
kernel-side flag version is preserved untouched for the kernel
path (different type system, no code conflict). ControlledPhase
(code 21) is likewise a real gate, superseding the PUEIR-002
ControlledRz adapter (proved non-equivalent by execution:
ControlledRz moves |01> and gives e^{i theta/2} on |11>;
ControlledPhase does not move |01> and gives e^{i theta}).

## CONFLICTING_IMPLEMENTATION (0)

No file contradicts PR #4. The two T-dagger representations
(flag on the kernel's Gate type vs a distinct GateType on the
repo's GateType) are in different type systems and agree on
every executed quantity (gate counts, recurrence, lowered
counts, depths). The canonical validation contract is the same
on both sides (PR #4's Pueir3/Canonical.hs on kernel types;
this PR's canonical.go on Go types; the total duplicate-wire
fix exists on both sides as firstDuplicate / findDuplicate,
same linear-scan algorithm). The DemonHole recurrence is the
same on both sides (G(n) = 4*S(n) + G(floor(n/2)) +
G(ceil(n/2)) + 3n, S(n) = 3 + 2*S(n-1)).

## UNIQUE_VERIFICATION_EVIDENCE (58) — included

pueir-001 output (2): output/demonhole-n2.trace,
output/go-verify.txt (not in PR #4's kernel/output/).

phase14 evidence (18): evidence/PUEIR-001-phase14-continuation-
2026-12-30.txt, evidence/PUEIR-002-native-circuit-algebra-
closure-2026-12-30.txt, and 16 logs in evidence/logs/.

pueir-005 evidence (22): evidence/PUEIR-005-complete-native-
semantic-closure-2026-12-30.txt and 21 logs in evidence/logs/.

pueir-006 evidence (8): evidence/logs/driver6-ca8.log,
driver6-life512.log, driver6-boundary.log, driver6-all.log,
and the Dex outputs dex/CA8.out, dex/CABoundary.out,
dex/Life512.out, dex/LifeBoundary.out.

Dex recorded outputs (8): pueir-003/dex-out/rule30.out,
rule90.out, life.out, bell.out, compose.out, kronecker.out
(PR #4 has the .dx scripts but not the .out files),
sedp-006-execution/dex-run/CAReconcile.out, Life2D.out.

## What PR #4 has that this PR does NOT duplicate

Pueir3/Phase.hs (exact integer T-dagger phase arithmetic, k mod 8)
is PR #4 only; this work verifies the same identities by
state-vector simulation (Complex Double, 1e-9 tolerance) instead.
Pueir3/Canonical.hs (canonical contract on kernel types) is PR #4
only; this work implements the same contract on Go types
(canonical.go). Pueir3/Geometry.hs (geometry obligations) and
Pueir3/Liquid.hs (annotation enumeration) are PR #4 only; this
work does not re-implement them. Pueir3/Dex.hs (the 6 Dex cases)
is PR #4 only; this work adds the generations (CAReconcile),
the 2D extension (Life2D), and the exhaustive 528 (PUEIR-004).
closure/go/verify2.go (the Go N=2 frame verifier) is PR #4 only;
this work adds the v2 serializer (format_v2.go), not a second
verifier. closure/src/Main.hs (the PUEIR-003 driver, 78/78) is
PR #4 only; this work's drivers (driver, driver2, driver5,
driver6) are separate drivers for the native algebra, not a
second PUEIR-003 driver.

## Provenance

All byte comparisons were run against the fetched PR #4 head
11ea01c6f94947e50f7270701dbaaf2b3f88505c. The kernel files, the
Sha256 module and the Dex scripts are byte-identical to PR #4;
they are excluded from the stacked PR so that no duplicate
kernel, parser, gate hierarchy, serializer or SHA-256
implementation is added. The stacked PR targets PR #4's branch
(pueir-003-algebraic-closure) and adds only the unique and
superseding files above, under pueir/native/ — except the 9 Go
v2 files and the 9 .sexp fixtures, which are staged into PR #4's
`pueir/kernel/go/` directory (they extend the same `package main`
Turing implementation there; no copy of Turing.go is staged).
