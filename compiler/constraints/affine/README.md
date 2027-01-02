# C3-AFFINE-001 — exact bounded virtual-substitution reference

Companion to DSSS typed selector lowering and archived original C3 Scala QE sources. No new dependencies: Perl core Math::BigRat plus C99 reference. Not a replacement for the missing upstream CAD or C3 dependent-type kernel.

For each rational atom ax+b rel 0, its sign is constant in each open interval partitioned by the sorted roots of all nonconstant atoms. Evaluate the Boolean join at each root and each open-interval representative (including both tails). The existence/universality result is respectively any/all of the cell labels. Explicitly supports one real quantified variable, conjunction or disjunction, 1–8 affine atoms, six relations and bounded decimal integer/rational encodings; no floating point. Constant cases use one representative. No claim of nested quantifiers, general AST, nonlinear, parametric, or certificate completeness.

Run `sh compiler/constraints/affine/replay.sh`. Perl 5.40.1 and C99 UBSan independently compare 11,664 cases (all ordered pairs of 54 atoms, both joins and both quantifiers). The oracle evaluates a fixed half-integer grid that covers every possible root and interval for coefficients -1..1 without sharing the partition procedure. Six additional exact edge cases and seven malformed controls. Two fresh replays match. No PUEIR proof credit or World Tick authority.
