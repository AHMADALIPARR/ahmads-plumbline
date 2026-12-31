# PLUMBLINE-009 — Exact symbolic polynomial calculus

Baseline: `cd1fb788bb9ddce537bc72d8693aaebbc96e17cf` (merged #17).

The existing PLUMBLINE-008 expression model, parser, evaluation fuel,
definitions, pattern substitution and native image lifecycles are extended
with exact univariate polynomial operations over Q. The variable argument
is held: a definition for x does not change the formal derivative in x.
Other scalar or polynomial definitions are resolved recursively. Unknown
coefficients, variable denominators, zero denominators, negative powers
and mismatched polynomial variables are rejected.

```text
Expression -> held polynomial grammar -> canonical coefficient vector
                                      +-> derivative (index * coefficient)
                                      +-> Horner composition
                                      +-> exact equality
                            existing Lisp / Smalltalk evaluator
                                      |
                         two native image checkpoints
                                      |
                         independent PUEIR / OmegaPoly checks
```

| Expression | Result |
|---|---|
| `(normalize (mul (add x 1) (add x -1)) x)` | `(poly x -1 0 1)` |
| `(differentiate (pow x 3) x)` | `(poly x 0 0 3)` |
| `(composepoly (pow x 2) x (add x 1))` | `(poly x 1 2 1)` |
| `(substitute (f x x) x (add y 1))` | `(f (add y 1) (add y 1))` |
| `(algebraeq (pow x 2) (mul x x) x)` | `equal` |

Use these forms inside `(eval ...)`. A `poly` contains the variable
followed by coefficients, ascending degree, with trailing zeros removed;
`(poly x)` is zero. Degree and nonnegative exponents are bounded by 32.
The existing 128-visit evaluation fuel still applies. Polynomial
normalization accepts `add`, `mul`, `div` by nonzero constant, `pow`,
`poly` and nested polynomial operations. General `substitute` is syntactic,
first-order replacement of atom occurrences, not heads, and does not
re-enter replacement terms. It does not expand named definitions or
implement binder-aware substitution. Composition resolves named
polynomial definitions and uses the same formal variable on both sides.

```sh
sh research/plumbline-009/check.sh NEW-OUTPUT-DIR
sh research/plumbline-008/check.sh NEW-REGRESSION-DIR
```

The 008 gate accepts a fixed suite selector and defaults to its
original corpus. The 007 and 008 historical evidence is unchanged.
The 009 gate reuses its native image/authority and tamper controls.
The independent reference projects rational coefficients into the
existing Goldilocks `OmegaField` and `OmegaPoly` (with denominator
invertibility checked), and compares canonical coefficient records.
This is a modular cross-check, not equality over Q. The existing
`Pueir.Elab` rational evaluator additionally checks five distinct
integer evaluation points per generated polynomial. Given the checked
degree bound of at most four for that corpus, equality at these five
points identifies each polynomial over Q. No new numerical tolerance,
runtime, compiler or formal proof discharge.

| Native evidence | Count |
|---|---:|
| Calculus / persistent state records | 70/70 |
| Generated polynomial parity | 297/297 |
| OmegaPoly projected coefficient comparisons | 297/297 |
| PUEIR exact evaluation points | 1,485/1,485 |
| Original 008 symbolic regression | 78/78 |
| Authority admissions | 0 |

This is a bounded exact polynomial calculus, not general multivariate
or transcendental differentiation, a new evaluator, or a release
authority grant. Dex and Liquid are outside its dependency path.
