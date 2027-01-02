# SAE-FORTRAN-001 — original source recovery

Pinned source: https://github.com/AHMADALIPARR/sovereign-algorithm-engine/tree/be30c8558d441f0c6e89176e877187a6b852596e
Tree 47ed5e9260fe82064706780023c710b6e54cd85b.

All three Fortran kernels, original README, LICENSE, and Fortran benchmark
are byte-identical in original/. Six Git blob identities are recorded.
Original SnapKitty Opaque Source License and attribution are preserved.
This is a research derivative, not relicensing or commercial authorization.

Original strict GFortran 14.2 syntax checks failed for each complete driver:
modexp's driver lacks visible int64; modinv uses mixed-kind MOD arguments;
retry lacks free-form continuation markers and its driver lacks real64.
Isolated original modexp module returns 25 for 5^13 mod 100 (README driver
expected 45), and bounds checking rejects hint=128/exponent=127 due to odd
table index 63 exceeding 31. The original modular inversion under permissive
GNU mode returns 4 for 3 mod 10, not the inverse 7. Preserve these witnesses.
The original modular multiply is single-limb, potentially overflowing;
the advertised 1024-bit multi-limb path is not implemented. No Lean proof
credit is transferred to this derivative.

Native bounded derivative roles: kernel/math/fortran/sovereign-algorithm
(exact signed-int64 modular arithmetic and independent window benchmark),
runtime/orchestrator/training/objective-selection/retry (seeded numerical
policy derivative). No integrated learning or cryptographic security claim.
