# BIO-SEMANTICS-001 — native semantic validation and parity

Upstream: [SNAPKITTYWEST/bio-semantics](https://github.com/SNAPKITTYWEST/bio-semantics/tree/c1e104ac48982641207cb684c5c9cac832fdf852),
revision `c1e104ac48982641207cb684c5c9cac832fdf852`. Original authors:
Ahmad Ali Parr and Jessica L. Williams. The upstream README declares a
choice of Boost, AGPL, or MPL terms, with additional language; standalone
port files use the upstream-declared MPL-2.0 option. The upstream declaration
and contents remain untouched. No combined-work license or distribution
rights determination is made. `source-lock.tsv` binds all ten upstream
blobs, including both HTML views, TypeScript specification, Python sources,
and RPG/JCL templates, by Git blob and SHA-256. The originals are retained
at their pinned upstream revision; no Python, TypeScript, Stan or MiniZinc
runtime is needed for this port, and no original source is overwritten.

## Source-level compatibility

`native/semantics.go` ports the implemented flat-dataset validator and
six-transition parity machine from `src/semantics.py`. It uses only the Go
standard library. Preserve the distinction between present canonical count
`"0"` and missing count with explicit reason, nullable metadata, exact
identifier identity, declared conditions, integer adapter upper bound,
finite numeric fields, positive exposure, and normalization source IDs.
Validation never mutates or rewrites the input. The command reports the
SHA-256 of original bytes, observation count, synthetic flag and
`VALIDATED_FLAT_UNADMITTED`; it does **not** certify ingestion/provenance,
perform numerical inference or impute missing data. Python's finite-number
check is mirrored at the existing binary64 adapter boundary without
coercing the serialized value. Duplicate JSON keys, malformed transport,
trailing JSON, excessive nesting and file size are additionally rejected
before the flat validator runs. Unknown flat fields remain untouched as in
the original dict-level API. This is not the separately proposed TypeScript
`ExpressionObservation` schema. The port does not claim general JSON or
Python runtime equivalence. Six source test methods were translated and
executed in Go; original Python was not executed.

The parity machine implements the source transition table with explicit
even/odd/accept state, unchanged input cells and one formerly blank output
cell. For n input bits, exactly n+1 transitions and logical n+1 tape cells;
the physical implementation scans the immutable input and retains one
output cell without copying the tape. Invalid encodings reject before any
transition. The independent C99 scalar counting oracle computes parity
modulo two, not the transition table. Compare all binary words through
length 11 (4,095) plus two 4,095/4,096-bit controls. Four outputs per word:
parity, transitions, tape cells and auxiliary cells. All are exact integers.

Reuse the original Plumbline PUEIR `--tensor-admit` and `--tensor-check`
with `SYMBOLIC_TRANSFER`, `INT` and fixed source/word-plan digests. Admit
only independently matched abstract bit-parity facts. One explicit false
parity result is retained in the separate counterexample stream. No actual
gene measurements, inferred biological facts, policy weights, clinical
claims, ATS lease or World Tick admission. No biological or diagnostic
prediction was implemented.

## Contract obligations and existing Plumbline interfaces

| Upstream component | Port status |
|---|---|
| Flat `validate_dataset` | Native Go, original six test methods ported |
| `ptm_parity` | Native Go table; independent C99 reference and PUEIR admission |
| `spec/types.ts` tagged observation schema | Specification only; flat input intentionally distinct |
| Source-byte provenance, sample/gene refs, inclusion map, synthetic descendants | Not asserted by flat validator; future explicit source/artifact policy through existing Go admission |
| Checked u32/i32 profiles | Specified upstream, not implemented by this port; existing exact algebra/checked arithmetic remain independent |
| Stan and MiniZinc | No executable model source in pinned upstream; no new solver/runtime |
| Quipper | Existing Go Turing/PUEIR circuit representation available; no circuit or quantum execution from this port |
| HTML index and dashboard | Existing upstream views; dashboard contains illustrative JS panels, not native solver evidence |
| RPG/JCL templates | Original unexecuted templates; map declared stages to existing Go JCL only after separate operational semantics |

For future experience shards, reuse the semantic distinctions (observed,
inferred, derived, predicted, constrained, encoded, executed) as declared
record metadata. They are not interchangeable; source validity and solver
status remain separate from process exit. This port does not magically
complete the original Gate 1 specification or the later engine/integration
gates. Preserve failed and missing observations explicitly, do not recast
synthetic results as biological evidence.

## Native reproduction

From repository root with Go 1.24.4 and GNU C 14.2.0, use the exact upstream
checkout at the pinned revision (read-only). `GO` and `CC` override tools.

```sh
sh research/bio-semantics/replay.sh /path/to/bio-semantics /tmp/biosem-first
sh research/bio-semantics/replay.sh /path/to/bio-semantics /tmp/biosem-fresh
cmp /tmp/biosem-first/canonical.sha256 /tmp/biosem-fresh/canonical.sha256
cmp research/bio-semantics/canonical.sha256 /tmp/biosem-first/canonical.sha256
```

The two actual fresh runs passed Go tests/vet, checked (UBSan) and optimized
C99, 4,097/4,097 abstract parity cases and 16,388/16,388 output components;
4,097 positive and one counterexample frame read back by existing PUEIR.
All 18 canonical artifact digests matched. All ten original upstream files
matched exact source locks before and after each run. No raw generated
corpus or native binary committed. See `qualification.tsv` and
`canonical.sha256` for measured results.
