# C3-RECOVERY-001

Pinned upstream: https://github.com/SNAPKITTYWEST/c3-kernel/tree/ed20aaf1d782174585e3aeb568d69135ac4892d4 (tree 7334c19791ed4238c4a0e49c7dbb31dbabfa5f31).
All 11 tracked blobs are preserved under original/ with root MIT license. Original GitHub workflow is archived, not activated. All 15 obligations remain open in the original obligation ledger.

## Source audit
Only three Scala source files are present. They import c3.kernel.solver.cad and c3.kernel.core, neither present; no standalone native Scala build or proof-checker validation is credited. The existing README describes additional language lanes not present in this tree. Specific code observations:
- VirtualSubstitution tests boundary points and negative infinity; x>0 AND x<1 has no valid boundary point. Test representatives of every open interval as well as endpoints.
- ExtendedReal.Finite takes Rational while bounds contain VSPoint; the original source needs explicit handling of algebraic points and infinitesimal semantics.
- FormulaSimplifier.mergeSignConditions collects atoms across disjunction/negation and replaces their relations globally; this does not preserve general Boolean semantics (p>0 OR p<0).
- EliminationOrder may reorder mixed quantifiers and lists outermost first; correct elimination must preserve semantics and eliminate innermost first.
- Projection sign tests evaluate algebraic-number interval midpoints; missing sample coordinates can be assigned zero sign. Neither is certified exact sign determination.
- ProofChecker.checkStep returns true for every recorded step and skips parametric checks; extraction converts rationals via toDouble. A trace is not a certificate. No admission authority is granted.

## Independent executable slice
See compiler/constraints/affine: bounded ground, one-variable affine elimination using existing Perl core Math::BigRat, independent C99 oracle and fresh replay. It implements a finite sign-cell partition for conjunctions or disjunctions of rational affine atomic comparisons, not a full port of missing CAD/core. It is intentionally separated from original Scala, DSSS typed lowering, PUEIR admission, and general CAD/QE.
