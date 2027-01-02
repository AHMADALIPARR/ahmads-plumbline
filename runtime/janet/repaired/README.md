# JANET-REPAIR-002 — executable supplied-source repair

The user-supplied Janet and CMake source is the source of truth for public
function names and mathematical intent. All received bytes remain locked in
archive/upstream/user-supplied-janet/original/ with their original filenames.
The repaired modules here are the active entry points. The original BH
comment tail and CMake file(APPEND) tail were incomplete; the active files
are complete. Native FFI is configured explicitly with an actual qualified
shared library. The separate authorized BOB IDE reference supplies real
native computation; it is not asserted to be the originally supplied ABI.

## Native binding

The repaired bob_quantum.janet provides scoped RNG lifecycle, normal/integer
sampling, batches, portable little-endian 48-byte RNG-state save/restore,
bounded state initialization (zero/plus/seeded real-amplitude random),
one-qubit/controlled/rotation gates, measurement and joint probability,
normalization, amplitude readback, cloning/fidelity, single-Pauli expectation,
lattice creation/evolution/energy/snapshot/connectivity and an explicitly
defined x-directed phase correlation and unit-time field phase kick. The
bounded Hamiltonian lane supports dense diagonal real Pauli-Z products,
expectation, diagonal eigenvalues and diagonal unitary time evolution.

The supplied API's lattice-entropy requires a density operator that is not
present in the authorized BOB reference. It is explicitly rejected rather
than calling the reference connectivity ratio von Neumann entropy. The
reference's raw initial entanglement can amplify phase magnitude; the repair
uses its existing normalization method before exposing lattice state.
General sparse/MPO Hamiltonians and arbitrary Pauli-string terms are outside
the implemented reference scope. No symbols are resolved against the
missing original native ABI.

Three additional original BOB IDE Fortran sources appended to the lock
(lattice, measurement, Hamiltonian). In the isolated build copy, the
measurement module's collapse argument uses LOGICAL(lk); old state copy still
uses standard IEEE_IS_NAN. No original source modification, new application
dependency, OpenSSL or World Tick authority.

## Black-hole array model

The complete bh_arrays.janet module retains the supplied API, implements the
full t-phi Kerr block at theta=1 rad (diagonal Schwarzschild retained), checks
the block determinant, computes its inverse, and differentiates Kerr entropy
at fixed independent M and J rather than reusing Schwarzschild dS. Extremal
zero temperature is accepted; the singular extremal differential is rejected.
A separate native Fortran entropy derivative follows the supplied formula and
is loaded by Janet core FFI. The actual generated Coq file defines the metric
record and example and proves conditional negative determinant, entropy
definition and Schwarzschild first-law algebra using standard Coq real
arithmetic; not proof of physical spacetime or numerical implementation.

## Replay: executable target and installation

    make check-janet-repaired JANET_REPAIRED_OUT=/tmp/repaired-first
    make check-janet-repaired JANET_REPAIRED_OUT=/tmp/repaired-fresh
    cmp /tmp/repaired-first/canonical.sha256 /tmp/repaired-fresh/canonical.sha256

Overrides: JANET_BIN, FC, COQC_BIN, CMAKE_BIN. Native Janet 1.39.1, GNU Fortran
14.2, Coq 8.20.1 and CMake 3.31.6. The repaired CMakeLists.txt executes both
smoke entry points and coqc, then installs the two complete modules.
No false validation-only message. Original #85 numerical gates rerun; two
native builds, named examples, generated Coq and CMake target and installation
run inside each fresh replay. The raw supplied binding remains source-locked
and the corrected derivative is executable in its stated domain.
