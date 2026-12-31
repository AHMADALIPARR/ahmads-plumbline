# PLUMBLINE-001 — Symbolic density and symmetry

Frozen commit `1af27f826a13345517fe83e395ff43a319c7cc2d`; tree
`17178974d0493057b3a76cd676f6b3d8dbd2f3a6`. No compiler, QA5,
Vortex, Poplog or existing world source modified.

```sh
make check-plumbline-001
# Authentic GNU Smalltalk and Poplog installations are required for:
make check-plumbline-001-worlds
```

`ORIGINAL` is the existing QA5 `load-example-theory` (Socrates). The
other cases are explicit synthetic finite ground/unary Horn fixtures.
Rules have one positive antecedent and conclusion, universally quantified
over constants. Negative facts are explicit signed literals. Contradictory
fixture has no rules: native QA5 derives the empty clause; query credit is
withheld rather than treating everything as derivable.

| Metric | Definition |
|---|---|
| UNIQUE_FACTS | distinct signed input ground unit facts |
| VERIFIED_FACTS | ground facts with valid ancestry and actual native resolvent replay; independent closure parity required; 0 when contradictory |
| DERIVABLE_FACTS | distinct newly derived ground unit facts (excluding input) |
| CONTRADICTIONS | ground predicate/constant pairs with both signs |
| DUPLICATE_FACTS | submitted fact occurrences minus unique input facts; native rejected duplicates counted |
| SERIALIZED_BYTES | sorted ASCII FACT, RULE and DERIVED TSV lines, no case prefix, including LF |
| KNOWLEDGE_DENSITY | (unique + derived signed ground facts) / serialized bytes, exact rational |
| QUERY_COVERAGE | entailed ground queries / predefined queries; unanswered is not false |
| INFERENCE_STEPS | accepted noninput clauses in native saturation, including intermediate rules/empty clause; excludes attempts and separate query replay |
| KNOWLEDGE_REUSE | sum of distinct leaf input facts per derived ground proof minus union size |
| SUBMITTED_BYTES | input F and R rows including duplicates, case/query excluded |

The Haskell reference independently computes finite Horn closure without
QA5 code. The Lisp runner uses original `resolve`, `resolution-search`,
and independent fresh `qa5-ask` per consistent query. QA5 proof replay
checks that original parents resolve to each retained ground proof node.
The reference and Lisp agree on every canonical fact/rule/query and common
metric record. Proof costs are native QA5 observations, not independent
Haskell inference counts. Scope is the declared fragment, not unrestricted
first-order equivalence or externally verified truth.

| Case | Facts (explicit+new) | Verified | Duplicates | Bytes | Density | Coverage | Steps | Reuse |
|---|---:|---:|---:|---:|---|---|---:|---:|
| ORIGINAL | 1+1 | 2 | 0 | 68 | 1/34 | 1/2 | 1 | 0 |
| BASE | 3+5 | 8 | 0 | 241 | 8/241 | 2/3 | 8 | 3 |
| RENAME | 3+5 | 8 | 0 | 241 | 8/241 | 2/3 | 8 | 3 |
| REORDER | 3+5 | 8 | 0 | 241 | 8/241 | 2/3 | 8 | 3 |
| EQUIVALENT | 3+5 | 8 | 0 | 241 | 8/241 | 2/3 | 8 | 3 |
| DUPLICATE | 3+5 | 8 | 3 | 241 | 8/241 | 2/3 | 8 | 3 |
| BROKEN_RULE | 3+2 | 5 | 0 | 151 | 5/151 | 5/12 | 2 | 0 |
| CONTRADICTION | 2+0 | 0 | 0 | 46 | 1/23 | 0/1 | 1 | 0 |

RENAME uses a bijection of equal-length symbols and checks inverse-mapped
fact/query records; REORDER reverses inputs; EQUIVALENT reverses rule
literals and alpha-renames variables; DUPLICATE adds three facts and one
rule to the input but canonical storage is unchanged (103→176 submitted
bytes). BROKEN_RULE removes one rule; CONTRADICTION retains its explicit
conflicting literals but grants zero query/verified credit. Both have
deliberate negative controls. The native symbol-interface fixtures retain
idempotent serialized tables and exact S001 density 4/81; geometric
equivalence does not assign semantics.

Native SBCL core save restores the actual QA5 clause set, proof ancestors,
logical counters and symbol table in a new process, compares snapshot bytes,
and answers a fresh query. Hash authentication rejects a modified core
before loading; the generated core is not committed. Existing
[Smalltalk and Poplog world restoration](world-restoration/README.md)
uses their actual native image machinery separately.

Evidence: [shared canonical records](../../evidence/knowledge/shared.tsv) (201 lines),
[native observations](../../evidence/knowledge/native.tsv), [snapshot hash](../../evidence/knowledge/sbcl-snapshot.sha256),
[original world restoration](world-restoration/observed.tsv).
Original Rust governance contracts are a separate source-fidelity audit;
there is no Rust QA5 implementation in the frozen tree.
