# Native observation semantics and parity

Flat synthetic observation validator and abstract parity machine ported from
Bio-Semantics, with independent C99 reference. This is a reusable computational
validation component, not a clinical or biological model. Preserve the original
declared MPL-2.0 port boundary and source locks. The full typed artifact-lineage
schema remains unqualified; validation does not authorize material ingestion.

```sh
make check-semantic-observations BIO_SEMANTICS_UPSTREAM=/path/to/pinned/upstream BIO_SEMANTICS_OUT=/tmp/semantics
```

See [source lock, replay and qualification](../../../../research/bio-semantics/README.md).
The historical source paths resolve to these exact bytes through relative symlinks.
The existing PUEIR admission remains the serialization boundary. No Stan,
MiniZinc or Python runtime is introduced.
