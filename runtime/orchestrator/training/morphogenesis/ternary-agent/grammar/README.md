# TERNARY-AGENT-003 — single-operator symbolic Life

Based on merged #71 (`8f5a9f37f5a2ca025a8af6308966622fa2f513c5`,
merged as `e74e1dcf8b3ea41600238bd140b99c297b67b566`). Original
TERNARY-AGENT-001 sources and all 48 nonminimum-hold observations remain
locked. The original #71 synchronous counterexample remains intact;
Conway's synchronous rule does not inherit sequential energy monotonicity.

## Syntax and semantics

Canonical expression syntax uses exact trit literals −1, 0, 1, variables
v0 through v8, and the single operator `(T s a b)`. v0 is the center;
v1..v8 are the remaining Moore-neighborhood entries in row-major order.
T selects a for s=−1, b for s=1, and for s=0 returns a when a=b and
0 otherwise. All 27 possible input triples are qualified; the generic
evaluator accepts neutral trits, but the classical Life boundary rejects
neutral or any other invalid input rather than treating it as dead.

The exact-count reduction C(i,k) is expressed solely by the primitive:

```text
C(0,0) = 1; C(0,k≠0) = -1; C(i,k<0) = -1
C(i,k) = T(v_i, C(i-1,k), C(i-1,k-1))
L = T(v0, C(8,3), T(C(8,2), C(8,3), 1))
```

C99 interns bounded AST/DAG nodes and emits a canonical expanded
S-expression; Haskell builds an independent expression tree and validates
a strict, bounded parser/readback. Constant selectors and identical
branches reduce under the general ternary semantics, not only Boolean
ones. The rendered Life expression has 399 T nodes and 3,852 bytes
including its terminating newline. This is representation size, not
native instruction count or a claimed compression/speed advantage.
The exact same grammar bytes reparse and produce the same truth table.
Haskell `eval` also evaluates the bounded general T subset with a
nine-trit environment; it does not accept other operator symbols,
incorrect arity or out-of-range variables. This does not establish
functional completeness across the entire ternary domain.

## Classical Life via the existing nucleus

For n alive neighbors and c=(v0+1)/2, r=2−(2n−6+c)^2. Across the
512 classical input neighborhoods r is never zero and spans −119..2.
The normalized bias b=sign(r) is exactly −1 or +1. At Q=16 and m=8,
the original potential is E(y)=−4by. Its unique minimum is the
classical Life rule. The C adapter includes the unchanged original
`agent.c` in its translation unit (renaming only the regression
entry point with a preprocessor macro) and invokes its original
`minima(8,b)` and `step(...)` functions. Raw r is **never** passed
to the original nucleus; no arithmetic-domain extension is made.
The grammar and original nucleus are compared on every evolved cell.

Independent Fortran uses direct B3/S23 count semantics and exact
normalized-energy minimization, not the C AST evaluator. The Haskell
reference invokes the repository's existing
`Liquid.GameOfLifeBinder.nextState` for the 512 local checks and
`dexStepFlat` for synchronous population evolution. The unchanged
binder has dead borders; periodic grids use a wrapped one-cell
halo around the input, then extract the evolved interior. This
uses the original binder rather than claiming its native boundary
is toroidal. The original Dex Life identity placeholder is not
executed or claimed to implement Life.

## Synchronous trajectory controls

30 paired boundary plans (15 dead-border and 15 periodic), including
block, blinker, glider, pulsar, single-cell extinction, empty grid,
edge-crossing fixture and eight seeded random grids per boundary.
Inputs are signed-string population cells `-` and `+`; no neutral
symbol is accepted. Validate every generation against the old immutable
input, not in-place sequential updates. The independent report checks
known periods/displacement and extinction, and requires the edge-crossing
fixture to distinguish periodic and dead borders. The C, checked C,
Fortran, checked Fortran and original Haskell trajectories agree.
No comparison of synchronous energy across generations is made.

## Formal qualification

The standalone Coq development `verify/ternary-agent/SymbolicLife.v`
machine-checks selector consensus, inversion and Boolean selection;
classical grammar equivalence and raw-bias sign equivalence over all
512 Boolean neighborhoods; normalized bias domain; unique minima for
nonzero raw and normalized bias. All eight assumption audits close
under the global context. The proof covers the specified mathematical
objects, not the C/Haskell parser, compiler or full hardware execution.

## Admission and persistence

The unchanged Go PUEIR tensor verifier binds independently qualified
truth table, neighborhood and evolved population-row observations to
source and reference hashes in three shards. Three synthetic altered
observations are kept in counterexample streams, never positive.
The persistence projection verifies every frame's exact output, key
and unique digest against the executed records. The original BIO-001
Lisp/QA5 persistence adapter stores canonical grammar and plans,
final populations, and complete ordered snapshots with frame digests.
Three representative verified IDs feed the existing QA5 index; the
synthetic commitment request is denied and the restored core answers a
fresh supported query. Recover the grammar from the actual restored
image, reparse, and regenerate all 512 outputs. This is qualified
persistence, not training a new policy or an authoritative tick commit.

## Reproduction

```sh
make check-ternary-symbolic-life SYMBOLIC_LIFE_OUT=/tmp/life-first
make check-ternary-symbolic-life SYMBOLIC_LIFE_OUT=/tmp/life-fresh
cmp /tmp/life-first/canonical.sha256 /tmp/life-fresh/canonical.sha256
```

Existing CC, FC, GHC, GO, SBCL and COQC toolchains select native
compilers, no Python or application dependencies added. Original
C99/Fortran regression and SHA-locked #70/#71 fixtures remain unchanged.
No new physical/biological claims, learned weights, FIRRTL synthesis or
World Tick commitments. Public evidence:
`evidence/training/morphogenesis/ternary-agent/symbolic-life/`.

## Observed qualification

GNU GCC/Fortran 14.2, GHC 9.6.6, Coq 8.20.1, Go 1.24.4 and SBCL 2.5.2
executed on Linux x86-64. The original binder's preexisting unused-import
warnings were retained.

| Gate | Actual result |
|---|---:|
| Primitive truth table | 27/27 |
| Classical neighborhoods and normalized sign | 512/512 |
| Unique normalized minima | 512/512 |
| Living / dead outputs | 140 / 372 |
| Original nucleus and nonminimum holds | 4,851/4,851 and 48/48 |
| Paired population plans | 30 |
| Generation snapshots | 416/416 |
| Evolved generations | 386 |
| Evolved cells | 59,474/59,474 |
| All snapshot cells (including initial) | 63,764/63,764 |
| Pattern controls | 13/13 |
| Coq assumption audits | 8/8 closed |
| PUEIR positive / negative | 5,069 / 3 |
| Restored grammar replay | 512/512 |
| Fresh canonical artifacts | 70/70 |

`life.sexp` is the exact observed canonical expression (both clean
executions match it). The Haskell generic evaluator's separate neutral
examples and all 12 invalid local, grid and grammar controls behaved as
required. Both optimized and checked/UBSan native streams matched.
