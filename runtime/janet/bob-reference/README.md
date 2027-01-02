# JANET-BOB-REFERENCE-001

This is a narrowly scoped Janet core FFI adapter to the actual separately
authorized BOB IDE Fortran reference. It does not implement the unqualified
FFI from the user's supplied code.

- Janet 1.39.1 core ffi/context and ffi/defbind, no ffi/module package or extra
  runtime dependency; GNU Fortran 14.2 shared library.
- Original create, reseed, destroy and gate methods used; tiny native
  adapter exports the existing uniform method and bounds state creation/readback.
- Explicit dimensions of 1–4 qubits, initial computational zero state;
  original BOB H/Z/X gate codes, guarded readback, deterministic scoped
  cleanup using Janet defer. Not exposed as an arbitrary-pointer validation
  service; native pointers have ordinary process-local ABI lifetime.
- Independent unsigned C99 reference: 1,024 exact RNG samples (including
  reseeding equivalence) and 392 complex amplitude pairs for H/Z/H/X
  trajectories. Invalid indices, invalid dimensions, invalid gate and null RNG
  controls rejected. Two checked/optimized native builds. No RNG entropy,
  cryptographic security, quantum device, complete VM or learning improvement
  claim.

    make check-janet-bob JANET_OUT=/tmp/janet-first
    make check-janet-bob JANET_OUT=/tmp/janet-fresh
    cmp /tmp/janet-first/canonical.sha256 /tmp/janet-fresh/canonical.sha256

Override JANET_BIN and FC if needed. The replay uses the user's separate pure
black-hole numerical derivative as an independent workload and records original
failures. No CMake target silently marks untested bindings verified. No
OpenSSL, changes to #81 or World Tick commitments.
