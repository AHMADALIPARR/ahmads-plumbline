# SAE-ARITHMETIC-001 / LEARNING-EFFICIENCY-001

Original source and license retained under archive/upstream/sovereign-algorithm-engine.
Derivative arithmetic has explicit status (0 success, 1 invalid, 2 no inverse).
The existing odd-only sliding-window approach is preserved, with the actual
window capped to 6, not merely the table capacity. Negative bases normalized
with MODULO; exponent and modulus bounds checked; multiplication uses signed
int128 intermediate (GFortran selected_int_kind(38)), exact for valid int64
residues. Modular inverse uses exact wider extended Euclidean arithmetic for
both odd and even moduli. No unsupported larger limb arithmetic or
constant-time cryptographic claim.

## Arithmetic replay

    make check-sovereign-fortran SAE_OUT=/tmp/sae-first
    make check-sovereign-fortran SAE_OUT=/tmp/sae-fresh
    cmp /tmp/sae-first/canonical.sha256 /tmp/sae-fresh/canonical.sha256

8,203 BigInt oracle cases include signed extremes, zero exponent, modulus one,
invalid inputs, even moduli and noninvertible operands. Optimized and checked
native results compared separately. Original driver failures and counterexamples
are retained.

## Matched window experiment (separate from #81)

2,048 exponents across 32 groups (64 queries with shared base/modulus/hint).
Four lanes: A direct binary exponentiation; B width-4 odd table rebuilt each
query; C dynamic width odd table rebuilt each query; D restore previously
computed dynamic table once per group and reuse it. Count all modular
multiplications including D's initial construction and complete exact
recurrence validation after restoration. Tables are stored in a canonical
text file with SHA-256 check and exact validation; corrupted entry rejected.

Columns in window-metrics.tsv: lane, construction/validation multiplications,
scan multiplications, total, cumulative logical table entries generated or
restored, peak logical entries in any single table. D's actual resident array
has 32*32 slots (not just its largest table); persisted file stores only
populated odd powers. B/C use a fixed-capacity 32-slot local array. These
logical counts do not assert proportional RAM reduction. The benchmark checks
all four numerical outputs against direct and an independent BigInt oracle.
It measures arithmetic operation counts, not wall-clock learning advantage;
persistence file I/O/hash overhead is not counted as multiplications.

Dynamic window sizing is exact bit length of hint-1, minimum one, capped six
for current storage. Reuse must bind base, modulus and window width; it does
not allow dropping even candidate rules. No #81 baseline change or neural
weight update.
