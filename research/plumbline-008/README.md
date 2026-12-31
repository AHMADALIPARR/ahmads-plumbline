# PLUMBLINE-008 — Unified Symbolic Evaluation

Baseline: `d5f5c0c4188be32aef582441c38cc5469d60752d` (merged #16).

```text
HEAD(args...)  <=>  (head args...)
     |
     +-- explicit expression grammar
     +-- persistent definitions / attributes / ordered rules
     |
     +-- SBCL object world + original QA5
     +-- Smalltalk object world + original VortexAgent
     |
     +-- exact canonical result + source manifest + UNADMITTED
     +-- native checkpoint / continue / checkpoint / continue
```

| Form | Semantics |
|---|---|
| `(define x expr)` | Store a delayed definition; replace the previous definition for x. |
| `(attribute h eager)` | Evaluate arguments left to right before matching. Default. |
| `(attribute h hold)` | Match raw arguments without evaluating them. |
| `(attribute h orderless)` | Evaluate, then sort arguments by canonical text. |
| `(rule (h $a $b) expr)` | Append a first-order rule; first matching rule wins. |
| `(eval expr)` | Return canonical value, reject, or limit. |
| `(state)` | Sorted definitions and attributes, ordered rules, unadmitted marker. |
| `(authority)` | Compare retained native authority state with its baseline. |

Atoms are exact integers, reduced rationals, or lowercase identifiers;
compound expressions have a literal head. Unknown heads and symbols remain
symbolic. Pattern variables bind entire subexpressions; repeated variables
require structural equality. Substitution is first-order, with unbound
right-hand variables rejected. Built-in `add` and `mul` are associative,
commutative, flattened, and combine exact numeric terms (including identity
and zero rules); `div` is binary and rejects a zero denominator after
argument evaluation. No host-language evaluation of input forms.
For the bounded grammar, input lines are limited to 512 characters and
evaluation to 128 node visits. This is not a general termination proof,
a complete computer algebra system, or a resource-isolation guarantee.

```sh
sh research/plumbline-008/check.sh NEW-OUTPUT-DIR
```

The gate runs merged #16 unchanged, then checks a single canonical command
corpus against independent Lisp and Smalltalk implementations. Both
checkpoint images retain the evaluator and definitions. The second
checkpoint is created after redefinition and new rules; the continuation
contains fresh expressions. Restore loads the saved implementation, not
its source. The PUEIR scalar evaluator independently checks the exact
arithmetic grid. Image/input hashes are verified before restore; image
hashes are run-specific.

Lisp compares retained QA5 clauses and symbol records before fresh QA5
queries, and checks the restored base after those queries. Smalltalk
compares the actual VortexAgent encoding, knowledge, goals, consumed
state, lease, evidence and trace with its saved baseline. The evaluator
does not call authority-mutating methods. Definitions and rules are
computational workspace data, not admitted facts or capabilities.

| Evidence | Count |
|---|---:|
| Uninterrupted / two-checkpoint parity | 78/78 |
| Fresh commands after first checkpoint | 58 |
| Fresh commands after second checkpoint | 9 |
| Independent PUEIR exact scalar records | 352/352 |
| Rejected commands | 12 |
| Fuel-exhausted evaluations | 3 |
| Native authority snapshot checks per runtime | 4 |
| Tampered image or continuation rejection | 3/3 |
| Authority admissions | 0 |

Canonical replay records and exact observed digests are in `evidence/`.
Native images remain local. Dex, Liquid, LLMs, compiler changes and
production authority commitment are outside this experiment.
