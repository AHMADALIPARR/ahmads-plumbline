# TERNARY-AGENT-002 — bounded collective differentiation

A distinct computational research lane on the merged TERNARY-AGENT-001
(`17090a86bba9e80a88b22bf3f3f45a1c58532a86`, merge
`1cd768ac6b9284963ddb291eff27b2b569271a5c`). The original isolated
nucleus, 48 nonminimum-hold fixtures and qualified adaptive #69 sources
remain unchanged. The existing PUEIR exact tensor admission and the
BIO-001 Lisp/QA5 persistence adapter are reused without altering their
implementations.

## Mathematical contract

Population states are abstract balanced trits x in {-1,0,+1} on simple,
undirected graphs of 2..8 vertices. Parameters are fixed per case:
Q=16, −16<=m<=32, −16<=b<=16, −8<=J<=8. Edges are unique and counted
once. With all other sites fixed, changing i from x to y changes the
global energy by exactly

```
E(x) = sum_i [(16-2m_i) x_i^2 - 4b_i x_i]
       - J sum_{undirected edges {i,j}} x_i x_j
Delta E = (16-2m_i)(y^2-x^2)
          - 4 b_i (y-x)
          - J (y-x) sum_{j adjacent to i} x_j
```

The site-local minimization therefore cannot increase the fixed-parameter
global energy on a sequential update. A hold also has Delta E=0 even if
its state is not a minimum. Equal-energy transitions need not converge
to a unique state; nonincrease alone is not a convergence theorem.
For the declared limits, absolute global energy is bounded by
8*(48+64)+28*8=1120, safely within signed 32-bit integer range.

| Lane | Coupling coefficient | Multiple minima |
|---|---|---|
| P0 | 0 | Hold prior trit, explicit abstention |
| P1 | 0 | Seeded selection among minima |
| P2 | Case J | Same seeded selection |

Status 0 is abstention, 1 is unique-minimum proposal, 2 is seeded
tie resolution; a proposal may leave a trit unchanged. Zero-valued
state is never treated as abstention.

All three share exactly the same graph, m, b, initial state and update
order, and draw stream. The checked plan generator uses core Perl
Digest::SHA with domain-separated deterministic rejection draws. Four
sweeps visit every site exactly once in each sweep. The 146 base cases
comprise one explicit two-site witness, 16 seeded cases across each of
four graph families (path, ring, complete, disconnected pairs), and
all 81 initial width-four ring states in an unbiased fixed-parameter
control. Both positive and negative J and the zero-J control are
included. The two inverted runs use the same site order and reflected
draw 5−u, with u in 0..5. Since the number of minima divides six, this
reverses the chosen minimum's rank and avoids accidental symmetry
breaking by a non-reflected RNG. Inversion negates x and b, preserves
energy, and reflects the three-bit minimum mask. P1 and P2 coincide
on zero-J cases.

## Native implementation and independence

C99 uses edge scanning and local integer energies. Fortran uses a
symmetric adjacency matrix and dense dot-product global energy.
The independent base-only Haskell oracle enumerates the three possible
successor populations and compares their **full global energies**.
A further Perl checker independently recomputes the energy and chosen
action from every complete before/after state, checks graph-state
continuity and the reflected paired history. Optimized and bounds/
UBSan-checked C99 and Fortran streams must agree with Haskell exactly.

The synchronous lane is *not* treated as a sequential trajectory.
The explicit first-case witness has x=(+1,−1), m=(8,8), b=(+1,−1),
J=8 and one edge. Both sites uniquely prefer the opposite trit when
evaluating against the old state. Simultaneously changing to (−1,+1)
raises E from 0 to 16. Haskell and an independent AWK calculation
produce the same witness. It is evidence against general synchronous
energy nonincrease, not a claim that every synchronous update increases
energy.

## Evidence admission and restoration

The existing Go tensor verifier binds a source identity to the exact
Haskell reference and admits C99 trace vectors (all original and reflected
transitions), split into three lane shards to respect its existing
16,384-row bound. Each has a separately modified synthetic negative
record. No unsupported/unauthorized records enter positive shards.
The Perl projection requires exact output, signature, unique digest and
complete history for every admitted frame. It exports the full graph
plans, final populations and ordered histories with frame digests into
three canonical JSON records for the existing BIO-001 Lisp persistence
adapter, whose graph/controller/lineage slots carry those components.
The adapter seeds three representative admitted observations in QA5,
compares its proof ledger to the existing Haskell reference, denies a
synthetic commit request, and saves a native SBCL core. Fresh recovery
must reproduce all three JSON records byte for byte, reproduce the
active QA5 index and answer a fresh supported query. This is persistence,
not P3, learned ranking, authorization to commit, or a new learner.

## Reproduction

```sh
make check-ternary-coupling COUPLING_OUT=/tmp/coupling-first
make check-ternary-coupling COUPLING_OUT=/tmp/coupling-fresh
cmp /tmp/coupling-first/canonical.sha256 /tmp/coupling-fresh/canonical.sha256
```

Existing CC, FC, GHC, GO and SBCL select native toolchains. Core Perl
and AWK are already available in the repository's execution stack.
No external application dependencies, biological claims, FIRRTL
synthesis/equivalence, neural weights, real resource allocation or
committed World Ticks. P3 is separate. Canonical manifests exclude
run-specific live heap bytes; each actual core has its own digest.
Public evidence is aggregate only at
`evidence/training/morphogenesis/ternary-agent/coupling/`.

## Native observations

Actual GCC and GNU Fortran 14.2, GHC 9.6.6, Go 1.24.4 and SBCL 2.5.2
on Linux x86-64. All 16,656 sequential transitions matched across
C99, Fortran, independently evaluated full-global-energy Haskell,
and the checked C99/Fortran builds. 8,328 inversion-paired checks,
876 complete final populations and 16,656 PUEIR positive observations
were recovered; three deliberately false observations were retained
as counterexamples. No sequential energy increases occurred.

The following counts are for **unreflected** trajectories only, 146
cases with 2,776 update attempts per lane and 694 final cells:

| Lane | State changes | Ambiguous minima | Abstentions | Nonminimum holds | Strict energy decreases | Final neutral cells |
|---|---:|---:|---:|---:|---:|---:|
| P0 | 155 | 1,852 | 1,852 | 560 | 155 | 252 |
| P1 | 1,183 | 1,852 | 0 | 0 | 295 | 117 |
| P2 | 578 | 440 | 0 | 0 | 367 | 86 |

P1 differs from P0 in 127/146 final populations; P2 differs from P1 in
114/146. P1 and P2 agree for all 428 unreflected zero-coupling updates
(and their 428 reflected equivalents). The reduced ambiguity in P2
is specific to these paired inputs. Different J changes the global
objective, so aggregate energy drops across policies are not directly
comparable. An observed state change is not a proof of intelligence,
convergence or physical morphogenesis. No P3/learning claim.
