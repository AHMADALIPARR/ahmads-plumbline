# JANET-BH-ARRAYS-001 — pure numerical qualification

Source is the user's supplied bh_arrays.janet fragment, not BOB IDE.
Derivative extracts its complete diagonal Schwarzschild metric and
thermodynamic definitions, converts semicolon comments to Janet comments,
adds a bounded physical mass/spin wrapper and restricts first-law-check
to Schwarzschild. The metric uses theta=1 rad as supplied, not pi/2.
The supplied approximate diagonal Kerr tensor is not a full rotating
Kerr metric (missing off-diagonal component); it is not executed here.
Kerr horizon and thermodynamic scalar formulas are tested independently
within the bounded spin domain, including the extremal zero-temperature case.
Original Kerr first-law code applies a Schwarzschild entropy differential
and is not qualified. The original Coq emitter contains Admitted and bare
proof declarations: preserve as documentation, no formal proof credit.
No native bh_numerics library or matching ABI supplied; no invented FFI.

256 Schwarzschild metric/thermodynamics rows and 256 Kerr thermodynamics
rows against independent C99 expressions, 4,608 numeric components, five
invalid controls. The metric inverse, determinant and Schwarzschild
differential first-law calculation are numerical checks, not empirical
black-hole evidence or a general mathematical proof. Run via check-janet-bob.
