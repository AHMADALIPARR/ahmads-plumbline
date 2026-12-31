# World ticks — snapshot identity contract

Historical `reference-world-dump.rs` retains the supplied Rust prototype
(including original names and comments); it is archival, not compiled.
The active implementation is C99 and uses the existing SHA-256 primitive.
No Rust dependency, interpreter, replacement journal, or worker identity
registry is introduced.

A world tick identifies a **committed checkpoint**, distinct from a
scheduler tick or a cellular generation. The canonical manifest binds:

- tick, registry epoch, lease serial, generation;
- claimed heap total/live cell counts and binding count;
- previous manifest digest, registry identity digest, authenticated deed
  digest, runtime/source identity digest, and existing journal anchor;
- lengths and SHA-256 digests of the entire native Lisp image,
  controller snapshot and lattice bytes (in that order).

The encoding is the ASCII domain PLUMBLINE-WORLD-TICK-1, seven unsigned
64-bit big-endian integers, five fixed 32-byte digests, then three
(unsigned 64-bit big-endian length, 32-byte digest) pairs. Each component
must be nonempty and at most 256 MiB. Wall-clock time is not part of the
deterministic digest. Stats are bound as metadata, not inferred from the
opaque image. No agent-name allowlist is used.

The original Rust Phase 1 fingerprint hashes only metadata and retains
dumps in a vector. It is not a full snapshot integrity or durable
restoration proof. The C99 manifest covers all supplied bytes. A digest
alone is not a signature, trusted anchor, or authorization.

```sh
make check-world-ticks
```

The gate builds with the existing C99 SHA-256 source, tests deterministic
encoding, byte and metadata tampering, missing/oversized components,
and anchored predecessor linkage, and compares the manifest digest to
the independent sha256sum utility. Native replay is not credited at import.

## Existing runtime boundary

The caller must obtain quiescent native snapshots from the existing
Lisp image/checkpoint and generation runtime; this module does not
serialize an opaque controller, raw pointers, or Lisp heap objects.
A verified manifest only proves that supplied bytes match an externally
authenticated digest. It does not establish a complete valid snapshot.

Use the existing ATS authority registry and persistent journal for
lease issuance, consumption, epoch restoration, atomic publication and
durable object storage. The previous manifest link is not the authority
journal head; both are bound separately. A next-epoch link does not
authorize restore. The historical snapshot at a prior tick can be
inspected, but reactivation needs the existing restore/epoch protocol.
The linear successor contract does not implement a rollback or branching
vault. Never reuse a consumed lease.

Next integration: bind native SBCL images, the complete controller
serialization, and the committed lattice under a single transaction;
verify independently anchored receipt and all bytes before restore;
advance the epoch and invalidate old leases using the existing authority
engine; test uninterrupted vs restored cellular evolution. Only then
connect the original frontend `lisp_checkpoint` and `lisp_stats` handlers
to real committed tick records. No fabricated seal, replay, or restoration
credit.
