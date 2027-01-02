# TERNARY-AGENT-004 — finite reverse constraints and proof-directed repair

Based on merged TERNARY-AGENT-003 (`c572bd8f62d80ee678b4744f648cb9a4e3e97e3d`,
merged as `2e2ed51a69e911efd24a8b4a4d1eda77fc16da02`).
The original ternary nucleus, symbolic Life source, 48 nonminimum holds,
and synchronous counterexample remain locked. The existing Haskell
grammar module and C interpreter are reused by generating importable
copies that only change their module/export declaration and executable
entry-point name respectively. They are not replaced.

## Exact reverse relation

All inputs and outputs are balanced trits −1, 0, +1. For an output
set Y encoded as a three-bit mask, the backwards operator is the exact
preimage R_T(Y)={(s,a,b) : T(s,a,b) in Y}. Exercise all 8 output subsets
against all 27 triples (216 membership observations), including 81
singleton input/output combinations. The finite reverse composition
law is R_(g∘f)(Y)=R_f(R_g(Y)). Exhaustively test all 27 functions
from trits to trits, every ordered pair and all eight output masks:
5,832 equality records / 17,496 membership checks. This is a
relational preimage law, **not** a claim that the grammar has
been equipped with a Reverse Derivative Category or a numerical gradient.

The AST preimage evaluator is a bottom-up relation over complete
three-variable binding environments. For an App, join the three
child relations on the **same full environment**, then union the
satisfying triples. No variable occurrence has an independent
assignment. Compare all eight output masks against independent
exhaustive forward evaluation for the bounded expression library and
explicit shared-variable fixtures. Empty output sets and opposing
obligations on one variable are explicitly rejected.

## Bounded one-site program repair

The classical training domain has exactly eight inputs (left, center,
right), in ascending binary order; −1 denotes dead/false, +1 alive/true.
Variable v0=left, v1=center, v2=right; unused bindings are neutral.
For each failed candidate, compute a residual output-set obligation
backwards along **one occurrence path**. At each T node, evaluate
both unchanged siblings in the same environment and enumerate the
child outputs that would satisfy its parent's obligation. Replacements
must meet every residual constraint across the declared domain.
Changing one occurrence does not imply changing other references to
the same variable.

The finite library is fixed before selection: all six literals/variables,
all one-T expressions built from those leaves with the original
reduction laws, and the negation of each reduced shallow expression
(as another T). Deduplicate by AST and use canonical render order.
Enumerate every distinct replacement at every occurrence of the
two deliberately faulty seed ASTs, including the root. For each
candidate compare the reverse residual verdict against exhaustive
forward evaluation of the **same complete candidate space**.
The chosen admissible patch minimizes (result AST size, replacement
size, path lexicographic order, canonical expression) within that
bounded space. There is no assertion of universal minimum, faster
runtime, unrestricted program synthesis, or learned ranking.

| Rule | Seed | Selected certified expression |
|---|---|---|
| 30 | `(T v0 (T v1 v2 1) (T v1 v2 1))` | `(T v0 (T v1 v2 1) (T (T v1 v2 1) 1 -1))` |
| 90 | `(T v0 v2 v2)` | `(T v0 v2 (T v2 1 -1))` |

Rule numbers are independently evaluated as eight-bit truth tables;
the selected symbolic expressions are verified against the full
classical domain, not just an originating counterexample.
The Haskell runner emits the exact canonical candidate AST plus
a postfix transport of its constants, variables and T nodes.
The independent C99 interpreter calls the original #72 ternary
selector; Fortran independently executes the postfix transport.
Both reject invalid opcodes and stack underflow; checked and optimized
runs must match all eight outputs of every candidate. The original
Conway expression is re-evaluated through the untouched native grammar
and existing Haskell reference, compared to the pinned #72 digest.

## Curry–Howard certificates

`verify/ternary-agent/reverse-semantics/ReverseSemantics.v` formalizes
the preimage membership relation, composition, structural backward
soundness/completeness, shared-variable consistency, consensus rewrite,
and a one-hole context's exact residual law. The dependent pair
`Certified rule` binds an expression to a proof of its value on all
three Boolean inputs. Haskell emits a Coq file representing the **exact
selected ASTs**, and native Coq constructs both dependent pairs by
exhaustive proof. All seven semantic assumptions audits plus the two
selected proofs must close under the global context. There is no
proof credit for the native parser, PUEIR implementation or timing
optimality; the 18 finite reference matches are not 18 Coq proof terms.

## Admission and actual native restoration

Reuse the existing Go PUEIR exact tensor admission in separate shards:
primitive preimage and composition equality observations, and one
whole eight-output vector per candidate program (not independent
successful cells of a failed program). The latter has positive frames
only if the entire specification matches; refuted candidate programs
go exclusively into the counterexample stream. Independent C99,
Fortran and Haskell observed vectors must agree before classification.
The projection checks exact candidate identity, complete vectors,
reference outputs, frame digests, and all admitted/refuted counts.
The existing BIO-001 Lisp/QA5 persistence adapter stores proof source,
selected expressions and all 18 qualified programs, plus a **separate**
record of all 3,246 refutations. QA5 seeds only the two selected
positive frame identities. The synthetic commitment request is denied.
Fresh core recovery reproduces entire certificate, program and
refutation payloads, re-executes both selected ASTs and re-compiles
the actual recovered Coq files.

## Reproduction

```sh
make check-ternary-proof-learning REVERSE_OUT=/tmp/reverse-first
make check-ternary-proof-learning REVERSE_OUT=/tmp/reverse-fresh
cmp /tmp/reverse-first/canonical.sha256 /tmp/reverse-fresh/canonical.sha256
```

Existing CC, FC, GHC, GO, COQC and SBCL select native toolchains.
No new application dependencies; the existing binder's harmless
unused-import warnings remain visible. Whole-program accuracy is
separate from runtime cost. Learned repair ranking, learned weights,
hardware equivalence, physical/biological inference, real actions and
World Tick commitments remain out of scope.

## Observed native qualification

GCC/GNU Fortran 14.2, GHC 9.6.6, Go 1.24.4, Coq 8.20.1, SBCL 2.5.2.
The C99/Fortran checked and optimized streams exactly match native
Haskell for all 216 preimage rows, 5,832 composition rows and
26,112 candidate-cell observations. 239 expression fixtures over
all 27 three-variable environments and 8 output masks generated
51,624 exact preimage membership checks with no discrepancy.
The original Conway 512-cell truth table digest matched.

| Rule | Candidate occurrences | Whole-program correct | Refuted | Distinct correct ASTs |
|---|---:|---:|---:|---:|
| 30 | 2,331 | 6 | 2,325 | 6 |
| 90 | 933 | 12 | 921 | 12 |
| Total | 3,264 | 18 | 3,246 | 18 |

Reverse residual filtering and exhaustive forward validation agree
on every occurrence candidate. The selected Rule 30 program has
13 expanded AST nodes; Rule 90 has 7. Both exact selected ASTs have
native Coq certificates in `verify/ternary-agent/reverse-semantics/Selected.v`.
The selected expressions and finite-domain vectors are retained in
`learning/synthesis/certified-rules.tsv`. The proof check does not depend
on the claimed success counts. Nine assumption audits close, including
two dependent-pair certificates; after native SBCL restoration the
actual recovered proof source is compiled again and the selected ASTs
are re-evaluated (16/16 classical output bits).
PUEIR readback retains 6,048 reverse-relation observations, 18 whole
program positives and 3,246 whole program refutations. No partial
cell agreement is counted as program correctness. All negative
controls were rejected and the synthetic QA5 commit request was denied.
This qualifies controlled proof-directed repair, not learned
search superiority or general proof synthesis.
