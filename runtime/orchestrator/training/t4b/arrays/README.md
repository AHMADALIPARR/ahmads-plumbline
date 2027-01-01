# T4B finite native Dex array fixtures

The seven original Dex sources and their archived coverage ledger remain
unchanged. This lane applies fixed-shape, compiler-dialect translations of
QuantumCA_APL and CategoryTheory using the explicit periodic stencil
convention of the existing CAReconcile fixture. It is not a general parser for
the original dialect.

    outer-subtract            2 x 3, noncommutative outer order
    scan-neutral / scan-padded 3, source fold with z padding (not general scan)
    reduce-sum / norm-after   scalar, exact dyadic sum / squared scalar norm
    stencil-ring              3 x 3, radius one, periodic edges
    rule-amp                  8 x 2, original bit-index table (not Wolfram 30)
    threshold-*               3, scalar affine step with strict > 1/2 threshold
    compose-rect              2 x 2, inner dimension 3
    identity*                 2 x 2, left/right identity on asymmetric input
    compose-ab/ba             2 x 2, order-sensitive controls
    kron-ab/ba                4 x 4, row-major Kronecker order controls

The source-padded scan uses z=10 to distinguish it from a true exclusive-suffix
prefix fold. All numeric values in this bounded suite are exactly
representable in the Dex float format. The independent Haskell reference
uses Rational, the existing Pueir.Elab matrix/kernel operations and
Pueir.ExactAlgebra matrix composition. It checks all shapes and entries,
with zero tolerance. Threshold CA is a classical scalar update, not a norm-
preserving unitary nor Born measurement; its seed norm squared is 1 and
one step has norm squared 2.

Run the optional lane against an independently qualified Dex executable
and authentic pinned prelude (Dex binary digest required). Outputs are
written only to a new output directory.

    DEX=/absolute/dex DEX_ROOT=/absolute/dex-source DEX_SHA256=... \
      GHC=/absolute/ghc sh runtime/orchestrator/training/t4b/arrays/check.sh /tmp/new-array-run

The native trace is parsed as nested finite decimal arrays; result count,
exact shape and every value must match. A zero compiler exit is not a
sufficient condition. Native and reference TSV provenance fields identify
their source SHA-256, and the executable digest is checked separately.
Linux timing/RSS is external child-process wall time and wait4 peak RSS,
including startup and prelude evaluation; no throughput or generalized
quantum-computing claim follows from it.

Independent reference records are emitted before native execution. Reference
timing includes that process and exact computation; match-time separately
measures native trace parsing and comparison.

Native incompatible-shape negative control: composition requiring
a 3×2 second input accepts the 3×2 input, then rejects the 2×3 replacement
with explicit expected and actual finite-axis types. Dex exit 0 alone is
not evidence of acceptance; the gate requires the compiler's type rejection.
