# Symbol Interface Contract — v1

Versioned S-expression interchange for Monarch interoperation.
Monarch itself is NOT modified by this contract. Implementations:
`kernel/logic/qa5/symbol-interface.lisp` (SBCL) and
`kernel/logic/qa5/symbol-interface.rkt` (Racket). Fixtures:
`tests/fixtures/symbol-interface/`. Checks:
`kernel/logic/qa5/check-symbol-interface.lisp` / `.rkt`
(`make check-symbol-interface`).

## 1. Transport and safety

- Input is S-expression DATA, read only. The Lisp reader runs with
  `*read-eval*` bound to NIL; Racket's `read` yields data only.
  No ingested form is ever evaluated. `(eval ...)` and `#.(...)`
  are rejected as unknown / unreadable input.
- Unknown form keywords are rejected. There is no silent fallback
  and no defaulting: a form that fails validation aborts ingestion.

## 2. Schema (v1)

All forms are lists. Symbol IDs are symbols of the form `S<digits>`
(e.g. `S001`). A symbol must be declared with `(symbol ID)` before
any form refers to it. Single-valued attributes may be defined at
most once per symbol; a repeat definition is an error.

| Form | Meaning |
| ---- | ------- |
| `(symbol S001)` | Declare symbol S001. |
| `(topology S001 toroidal)` | Topology; one of `toroidal`, `spherical`, `planar`, `hyperbolic`. |
| `(density S001 4/81)` | Exact rational density. Integers allowed. |
| `(unit-fractions S001 (21 567))` | List of non-negative integers. |
| `(symmetry S001 rotate-90)` | Symmetry label (symbol). |
| `(equivalent S001 S002)` | Geometric equivalence (symmetric at query time). |
| `(transforms S001 S003)` | Directed transform to another symbol. |
| `(semantics S001 unassigned)` | Semantic assignment; `unassigned` is explicit. |

Example (complete, valid):

```lisp
(symbol S001)
(topology S001 toroidal)
(density S001 4/81)
(unit-fractions S001 (21 567))
(symmetry S001 rotate-90)
(symbol S002)
(semantics S002 unassigned)
(equivalent S001 S002)
(symbol S003)
(semantics S003 unassigned)
(transforms S001 S003)
(semantics S001 unassigned)
```

## 3. Exact rational arithmetic

- Densities are exact rationals (`4/81`, never `0.0493827`).
  A float anywhere a rational is required is rejected.
- `density * 81 = 4` for `4/81` holds exactly in both implementations.
- No floating-point substitution for exact fractions, anywhere.

## 4. Entry/exit polarity

- `(symbol ID)` is the entry point: no attribute, equivalence or
  transform may refer to an undeclared symbol.
- `(semantics ID ...)` is the exit point: ingestion is incomplete
  until EVERY declared symbol carries an explicit semantics form.
  There is no implicit semantic assignment.

## 5. Geometric vs semantic equivalence

- `(equivalent S001 S002)` states GEOMETRIC equivalence only.
- It never implies semantic equivalence. Semantics is a separate
  attribute, queried separately (`symbol-semantics`), and may be
  `unassigned` for equivalent symbols. Implementations must not
  copy, merge or infer semantics across an `equivalent` edge.

## 6. Deterministic serialisation

- One form per line; symbols in ascending ID order; attributes in
  the canonical order: `topology`, `density`, `unit-fractions`,
  `symmetry`, `equivalent`, `transforms`, `semantics`. All
  `(symbol ...)` declarations are emitted first, so serialised
  output re-ingests under the strict declare-before-use rule even
  when an attribute of an early symbol refers to a later one.
  Values print upper-case (Common Lisp convention), so both
  implementations produce byte-identical output.
- Serialisation round-trips: ingesting serialised output and
  re-serialising yields the identical string (checked).

## 7. Proof provenance

- This contract carries data only. Any derivation that produces
  symbol records must record its provenance (source, engine,
  proof reference) outside the record itself; the interchange
  format does not invent provenance, and no record is accepted as
  proved merely because it was ingested.

## 8. Versioning

- The contract version is `1`, printed as a comment header
  (`;; symbol-interface v1`) in serialised output. A future v2
  must change the version and keep v1 ingestion intact.
