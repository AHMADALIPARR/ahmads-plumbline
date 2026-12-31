# PLUMBLINE-007 — bounded persistent symbolic evaluation

```sh
sh research/plumbline-007/check.sh NEW-OUTPUT-DIR &&
sh research/plumbline-007/check-records.sh NEW-OUTPUT-DIR
```

Use existing GHC 8.10.7, SBCL 2.5.2 and GNU Smalltalk 3.2.5; GHC and
SBCL can be selected with environment variables. The native Smalltalk
launcher must be on PATH. Runtime images and compiler objects remain
local; only source, fixture and observed compact records are retained here.

The single query corpus has canonical parenthesized head/argument forms.
The controller routes its user and agent heads to existing native runtimes.
The saved SBCL object holds an explicit closed method table and the original
QA5 input rows and symbol records; each inference call invokes the existing
fresh QA5 deduction entry point from these saved rows. Exact math and
matrix shape dispatch call existing PUEIR functions. Numeric scalar
operands are checked by the bounded adapter; matrix dimensions/types by
existing PUEIR typeOf. Life uses the existing GameOfLifeBinder kernel.
The native Smalltalk image holds the original VortexAgent and the added
read-only symbolic method; restored queries do not reload method source.
No externally supplied form is evaluated as Lisp or Smalltalk code.

| Evidence | Observed |
|---|---:|
| Joint fresh evaluation parity | 23/23 |
| Lisp/Haskell dispatch | 15/15 |
| Smalltalk object/method dispatch | 8/8 |
| Original Haskell QA5 reference | 3/3 |
| Original SNAKLTALK checks | 38/38 |
| Tampered image rejection | 2/2 |
| Value/provenance/authority records verified | 23/23 |
| Authority admissions | 0 |

The independent controller checkpoint manifest binds both native images
and the pinned source manifest before evaluation. Baseline and restored
processes use the same external corpus; comparison checks exact records.
Image digests are run-specific. The canonical records separately encode
values, source-provenance references and UNADMITTED authority. They are
read-only observations, not permission to mutate authoritative state.

This establishes bounded joint read-only checkpoint equivalence, not
atomic cross-runtime transactions, arbitrary symbolic semantics, fresh
Liquid proof discharge, or live ATS/Ω/Poplog-authoritative state integration.
