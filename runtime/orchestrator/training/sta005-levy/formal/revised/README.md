# STA-005 formal repair candidate

This AGPL-3.0-only derivative retains Ahmad Ali Parr's frozen source and
attribution. The original 30-file archive and historical failing ledgers
are not modified. The three original compiling modules are imported
unchanged. The revised package adds the missing Lake root module and
repairs the RKernels implementation and namespace layout.

Changes: explicit field parameters and natural-number embedding;
decidable equality/order supplied by the caller; left-endpoint prefix
values; structural window recursion with an explicit zero-width
convention; excess kurtosis subtracts three; two-sided empirical CDF
distance requires a supplied CDF; innovation subtraction is pairwise;
Boolean comparison uses decide. The reserved identifier matches becomes
diagnosticsMatch. The historical modeled residual retains its original
meaning; a separate observed-residual theorem states the needed record
hypothesis. The singleton QV theorem now refers to the actual kernel,
not a reflexive equality. No new axiom, sorry, or admitted proof is used.

All 12 previously unresolved declaration names are present in the
revised module and audited, plus four focused proof obligations. The
legacy deterministic reflexivity theorem remains reflexivity; it is not
new stochastic proof credit. R agreement predicates remain predicates,
not concrete cross-language proof certificates. The original stochastic
interface axioms and unresolved general probability statements are
unchanged. No claim about biology, physics, or experiential mapping.

## Native replay

From repository root, with an installed Lean 4.36.0 distribution:

    LEAN_BIN=/absolute/path/to/lean make check-sta005-levy-formal STA005_FORMAL_OUT=/new/output

The full `make check-sta005-levy` target also requires this revised gate
in addition to the historical scoped qualification.

The gate builds a new staged package with Lake, checks all four compiled
modules and the root import, prints assumptions for all 16 named
declarations, rejects project axioms/admissions, and verifies the
original source manifest before and after. No historical status changes
until a fresh native replay succeeds. The original-source replay is
intentionally still nonzero; the repaired derivative is a separate
build. This candidate has not been compiled in the authoring runtime
(Lean unavailable). Do not count it as discharged until native replay.
