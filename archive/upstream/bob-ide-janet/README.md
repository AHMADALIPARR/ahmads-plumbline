# BOB IDE Janet reference recovery

User explicitly authorized this additional reference after supplying unrelated
Janet snippets. Source pinned at SNAPKITTYWEST/bob-ide commit
78636c275a1b7c032944c3f9be360d1053764c0e. Original MIT license, original
Janet binding, incomplete C header, original ABI source, and five core
Fortran modules preserved exactly (nine Git blobs). This reference is not
claimed to be the backend of the user's pasted binding.

Original header terminates mid-declaration. Actual Fortran bob_rng_create
returns a pointer and accepts an int64 seed; header declares status-return
and pointer-to-pointer; the user binding has another prototype. Actual
bob_state_create takes dimension and label, not qubit count/initial code.
Actual H enum is 4; pasted H enum is 0. RNG uniform is a Fortran method,
not the declared C export. Never call the contradictory signatures.

Original bob_state fails strict compilation on ISNAN; reference replay
builds a temporary copy with standard IEEE_IS_NAN imported and substituted.
RNG intentionally compiled with explicit -fwrapv to model modulo-2^64
arithmetic on this GNU Fortran backend. No general lattice/Hamiltonian/ABI
qualification. No mixing with existing PUEIR admission, QA5 authority or
Marlborg mutable runtime. All original files remain unchanged.

The executable repair additionally recovers the original lattice, measurement
and Hamiltonian module blobs (twelve original blobs total). The measurement
build copy changes the incompatible default logical literal to LOGICAL(lk).
The bounded state/RNG/lattice/diagonal-Hamiltonian adapter is documented under
runtime/janet/repaired; the original supplied ABI is still not inferred.
