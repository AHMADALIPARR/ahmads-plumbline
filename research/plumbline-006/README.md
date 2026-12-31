<!-- SOVEREIGN LEVIATHAN NODE LICENSE
License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust. -->

# PLUMBLINE-006 — Dex oracle qualification

Baseline: merged #13, `898f21f19ac99680809f091b8e86d2917a8d966f`.
No historical parser, source fixture, Dex compiler or PUEIR evaluator is replaced.

```text
Original source -> audited bounded translation -> pinned native Dex
                                                     |
                      independently computed reference + decoded result
                                                     |
                      numerical contract -> Ω -> ATS bound admission
```

| Gate | Requirement |
|---|---|
| Provenance | Pinned upstream archive and source files, LLVM 12, GHC 8.10.7, Stack 3.11.1, independently pinned executable hash |
| Execution | Actual native result lines, input perturbations, reject parse diagnostics |
| Translation | Original files retained, each bounded translation/extension identified |
| Equivalence | Exact Boolean/integer values and shape; explicit floating precision and tolerance |
| Admission | Independently bound reference and all relevant gates, not a Dex self-report |

## Numerical contract

Historical `Pueir3.Dex.valuesMatch` uses <= absolute tolerance; historical
`DexValue.numApproxEq` uses < with absolute 1e-6. Neither is changed.
The new qualification comparator reuses the original printed-value parser's
shape, checks the complete input and decimal lexemes, and never converts
exact integers through binary64. Shape (including tuple/list), exact
Boolean leaves and exact integer leaves must match. Integer-valued 2x2
matrix fixtures use exact original PUEIR rational matrix results; the
Dex Float32 implementation is not claimed to implement arbitrary integers.

Floating policy: reference binary64, observed declared binary32 or binary64,
finite values only. Decimal inputs round directly to their declared format;
overflow and nonzero underflow to zero reject, signed zero compares equal.
For finite decoded values, use exact rational arithmetic on the represented
numbers:

`abs(a-b) <= atol + rtol*max(abs(a),abs(b))`

with nonnegative exact rational tolerances; the proposed float fixture policy
is atol=rtol=1/1000000. Exact inclusive boundary and just-outside controls
are distinct. No tolerance is applied to Rule 30/90, Life or integer-valued
matrix fixtures. Existing independent Haskell gate semantics and exact matrix
kernels supply the Bell/compose/Kronecker references. Historical strict
tolerance checks remain diagnostics, not a veto on a newly qualified float.

The original `mooreStep` identity and its translation return the vertical
blinker. The independent Game of Life binder returns the horizontal blinker.
This is a required negative witness, not a Life pass. Later Life2D and Life512
are separate implementations. The original PUEIR Main5 and Main6 drivers
replay independent Haskell/circuit references; archived Dex output is not
fresh Dex execution.

## Execution

```sh
sh research/plumbline-006/check.sh
# after the original pinned toolchain actually produces a verified executable:
# supply DEX, DEX_ROOT, DEX_SHA256, DEX_SOURCE_ARCHIVE, DEX_LLVM_ARCHIVE,
# DEX_STACK_ARCHIVE, DEX_LLVM_CONFIG and DEX_STACK from trusted build evidence.
sh research/plumbline-006/check-fresh.sh NEW_OUTPUT_DIR
```

The fresh entry point verifies archive and source pins, runs native
input-dependent checks, strict comparison, and independently computes
reference results before generating bound ATS verdict records. Historical
trace-byte equality is reported separately from mathematical equivalence.
The controller, not Dex, owns the executable hash and reference frames.
The ATS experiment consumes only a local capability, not production authority.

The numerical/archived gate has native controls; the 32 synthetic five-gate
combinations accept exactly one and attempted forged positive frames are
rejected when the independently bound reference rejects. All six archived
workloads are denied admission; existing recorded outputs cannot establish
fresh execution. Fresh compiler provenance and runtime results are credited
only on successful execution of the fresh gate.

Toolchain checkpoint evidence records the independently anchored GHC
compatibility fingerprint; compiled artifacts are retained outside the
repository on persistent backing storage, not committed as binary blobs.
