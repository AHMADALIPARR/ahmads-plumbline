# Guarded motif proof binding

Run `make check-mutmal-proof-binding` with Coq 8.20.1, a C99 compiler, and standard shell utilities. The verifier uses Plumbline's existing native SHA-256 implementation, not OpenSSL.

| Contract | Scope |
|---|---|
| Saturation | Exact signed bounded MAC; separately clamped operands; zero-weight skip |
| Motif | Five residues; valid indices; ternary motif coefficients |
| Guard | Sum of absolute input magnitudes bounds every intermediate; otherwise preserve ordered evaluation |
| Instruction | Pure projection instruction advances the abstract PC and appends its result |
| Checkpoint | Resumption at a prefix boundary is equivalent to continuous execution of the same abstract instruction sequence |
| Binding | Externally pinned digest covers ISA identity, statement, public program/state source and compiled proof objects |
| Reuse | Recheck identity of previously verified certificate; never substitute for kernel checking an unseen proof |

The synthetic public fixture deliberately exercises saturation and all four prefix cut points of a three-instruction sequence. The original MAC and guarded algebra are formal integer models; **not** a verified implementation of the entire MUTMAL ISA, host C compiler or private GGUF. No actual private artifact, operands, source, proof index, receipt identity or proof objects are part of this tree.

The replay compiles and checks all statements, uses `coqchk` on the actual objects, rejects wrong theorem/program/initial-state types and independently rejects changed or rehashed bindings against the fixed external anchor. Proof identity and proof validity are separate. The generated benchmark compares fresh fixture compilation with rechecking cached identities after a trusted kernel check; not a P0 learning benchmark or a general runtime speedup. No WORM authority or new runtime dependencies.
