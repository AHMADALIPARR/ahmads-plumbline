# Generalized symbolic cellular curriculum (TERNARY-AGENT-005)

The existing ternary selector and expression grammar are the only executable
primitive and syntax. No changes to the qualified Conway or reverse-learning
implementations. `original/reference.pl` is the supplied 3,533-byte independent
Perl reference, preserved unchanged; its original output is replayed.

| Domain | Rule count | Ordered neighborhoods per rule |
|---|---:|---:|
| Elementary binary | 256 | 8 |
| Ternary totalistic | 2,187 | 27 |
| Encoded ternary totalistic, illegal input codes | 2,187 | 37 |

Binary table index is `4*l+2*c+r` on bit codes, with bit 0 encoded as -1 and bit
1 as +1. Ternary totalistic rule ID is a little-endian base-3 table of seven
digits indexed by the sum of the three codes. Each code is a two-rail pair
(-1 = 00, neutral = 01, +1 = 10; 11 is illegal). The compiler emits three
canonical expressions: validity, output high rail, output low rail. It must
check validity before decoding either output rail.

`canonicalization/Cellular.hs` uses the existing `Expr`, `mkT`, `eval`,
`render` and `parseCanonical`. The C99 compiler uses the existing native
`literal`, `variable`, `tnode`, `intern`, `eval` and `render` from a
source-locked build copy. Same-branch elimination is valid even for neutral
selectors; native node interning shares identical subexpressions. The
canonical wire representation is the existing expanded S-expression syntax,
not a claim of minimal AST size or storage compression.

The independent Fortran reference computes the table by integer division
and modulo, not by interpreting the generated AST. It also computes ordered
paired-state trajectories on a periodic three-cell ring for four specified
rules: modular XOR analogues with coefficients (1,0,1), (1,1,1), weighted
(2,1,1), and the original seven-entry totalistic table (0,1,2,1,0,2,1).
For each current state c, the second-order transition sends (p,c) to
(c,F(c)-p mod 3). Its inverse uses F(c)-n mod 3. The first-order rule need not
be reversible.

The review boundary is finite, not general ternary functional completeness.
The Coq compiler proof covers Boolean decision-tree evaluation with
same-branch elimination, and proves that scalar T-expressions preserve the
information ordering 0 <= -1, 0 <= +1 (the exact-zero detector is impossible).
Dual rails allow arbitrary Boolean truth tables on encoded inputs, but this
replay specifically qualifies elementary binary and ternary totalistic
families. It does not enumerate outer-totalistic or unrestricted ternary
rules. Hardware/FIRRTL equivalence, CBQN performance, learned synthesis
ranking, biological or physical interpretation and World Tick authority
are outside this gate.

## Replay

```sh
make check-ternary-cellular-grammar CELLULAR_OUT=/tmp/cellular-first
make check-ternary-cellular-grammar CELLULAR_OUT=/tmp/cellular-fresh
cmp /tmp/cellular-first/canonical.sha256 /tmp/cellular-fresh/canonical.sha256
```

Requires the existing Perl, C99, Fortran, GHC base, Coq, Go and SBCL toolchains.
The original #72 Conway and #73 reverse relations are replayed against their
pinned canonical hashes. Optimized and UBSan/bounds-checked native streams
must match the Haskell canonical compiler and independent finite reference.

PUEIR admits a whole truth-table observation (one row per rule) and a whole
paired-state observation (one row per pair), not an independent proof credit
for each component. Encoded output -1 in the transport frame is an explicit
invalid-code sentinel, never a valid trit code (valid codes are 0,1,2).
The three synthetic refutations are retained separately. Existing BIO001
Lisp memory stores program bytes, admitted frame identities, proof sources
and paired histories, with selected admitted identities seeding QA5.
Restoration reruns canonical parsing/evaluation, native paired states and
Coq compilation. All output artifacts remain local except the summary and
hash manifests; no learned weights or execution-authority commitments.
