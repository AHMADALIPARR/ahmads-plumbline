# TERNARY-AGENT-001 — finite bifurcation nucleus

The uploaded 4,594-byte prototype is preserved under `original/`, with all
four original manifest entries intact. Archive SHA-256:
`79650591cdc8c4f7c0ddf151e3824cb00d5b78b3a9136e98d92b423eadfe9f66`.
This is a computational derivative, not a recovered DBM implementation,
not a biological model, and not a hardware-equivalence claim.

Encoding: 0, 1, 2 represent balanced trits −1, 0, +1. Code 3 is invalid.
Scale Q=16, m=−16..32, b=−16..16; local potential is
E(x)=(16−2m)x²−4bx. The discrete zero-bias threshold is m=8 (mu=1/2),
not the continuous pitchfork threshold mu=0. A unique minimum proposes a
local transition; multiple minima retain the old trit and report explicit
abstention, even when the old trit is not a minimizer. Neutral and
abstention are different fields. No state commitment or physical model.

## Native replay

```sh
make check-ternary-bifurcation TERNARY_OUT=/tmp/ternary-first
make check-ternary-bifurcation TERNARY_OUT=/tmp/ternary-fresh
cmp /tmp/ternary-first/canonical.sha256 /tmp/ternary-fresh/canonical.sha256
```

`CC` and `FC` select existing C99 and Fortran compilers (GNU 14.2 used).
The reproduction invokes the original programs unchanged in optimized and
UBSan-checked builds; Fortran additionally uses bounds/runtime checks.
The independent AWK oracle calculates all three energy inequalities in
canonical parameter/input order. It checks the emitted bit mask, status,
next trit, and energy nonincrease for every finite transition; it also
rejects a tampered row and truncated stream. There is no Python runtime.

| Contract | Native result |
|---|---:|
| Original source locks | 4/4 |
| C99 / Fortran output rows | 4,851/4,851 |
| Checked and optimized byte parity | 4,851/4,851 |
| Independent energy inequalities | 4,851/4,851 |
| Unique-minimum proposals | 4,704 |
| Ambiguous decisions | 147 |
| Ambiguous nonminimum holds | 48 |
| Energy-increasing updates | 0 |
| Oracle negative controls rejected | 2/2 |
| Fresh canonical artifacts | 7/7 |

The original check additionally exercises 27 valid balanced additions, 37
invalid binary encodings, STI involution, 243 packed bytes and 13 illegal
packed bytes, and all 1,024 five-trit binary patterns.

## Preserve stability versus permission

The [48 permanent regression rows](../../../../../../../evidence/training/morphogenesis/ternary-agent/nonminimum-retention.tsv)
are generated independently from the finite energy inequalities and must
match the original implementation on every fresh run. They are
counterexamples to the assertion that every retained state is a minimizer;
they are **not** counterexamples to sequential energy nonincrease.
Their old state remains unchanged under the qualified abstention contract.
Never silently replace it with a preferred branch.

The next lane may compare the existing hold policy with explicit seeded
resolution, neighborhood-derived bias and qualified historical evidence,
using bounded abstract mathematical populations. Those are separate
research proposals, not implemented here. A symmetric coupled global
energy would require distinct qualification for synchronous versus
sequential updates. The original FIRRTL generator was not part of the
uploaded archive; no hardware execution or synthesis, new formal theorem
credit, PUEIR admission, persistent memory, learning, or World Tick
commitments are claimed. The merged adaptive baseline (#69) remains
byte-identical.

All public evidence: `evidence/training/morphogenesis/ternary-agent/`.
