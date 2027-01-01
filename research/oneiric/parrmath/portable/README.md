# PARR-PORTABLE-001 — portable ParrMath computational boundary

The original AGPL paclet, C LibraryLink translation unit and Wolfram tests
remain unchanged. `extract.sh` checks their four SHA-256 identities and
extracts the four original pure static arithmetic functions verbatim into
the build directory. `parrmath.c` exports a small C99 interface without
the proprietary Wolfram SDK or any second active arithmetic kernel.

## Build and verify

```sh
make build-parr-portable PARR_PORTABLE_OUT=/private/new-build
make check-parr-portable PARR_PORTABLE_OUT=/private/new-verified-build
GHC=/path/to/ghc Z3=/path/to/z3 \
  make check-parr-symbolic PARR_SYMBOLIC_OUT=/private/new-symbolic-run
```

The build emits `parrmath.h`, `libparrmath.a` and `libparrmath.so`.
The static and shared library each expose the same four C functions:

- `parr_gf_mul`
- `parr_gf_inv`
- `parr_aes_sbox`
- `parr_aes_inv_sbox`

A uint32 input outside 0–255 or a null output pointer returns a documented
error without writing the result. The original zero-inverse convention
returns zero, not a claimed multiplicative inverse. This is a bounded
mathematical kernel, not a claim of constant-time or side-channel-qualified
production cryptography.

## Observed qualification

| Architecture | Static archive bytes | Shared ELF bytes | Execution |
|---|---:|---:|---|
| x86-64 | 4,060 | 15,136 | Native GCC 14.2 |
| AArch64 | 5,268 | 69,472 | GCC 14.2 cross build, QEMU user-mode 10.0.13 execution |

Both independent builds on each architecture produced identical respective
library bytes. All four canonical replay manifests agree across architectures:
65,536 multiplication results, 256 inverses, 256 forward S-box/inverse
round trips, 256 reverse round trips and nine invalid argument controls.
The prior independent polynomial-reference and UBSan subgate remains the
arithmetic foundation. Neither ELF reports a DT_NEEDED entry, and both
export exactly the four listed interfaces.

The AArch64 run used the extracted Debian cross compiler, cross libc,
binutils and QEMU package bundle. Specify the corresponding `CC`, `AR`,
`NM`, `READELF`, `CC_SETUP_FLAGS` and `RUNNER` for cross replay.
The native ELF is AArch64, but execution is emulated on an x86 host; no
physical Jetson benchmark or ARM hardware qualification is implied.

Five measured cold-process samples per library type, each doing
4,194,304 multiplication calls, used the existing wait4 host measurement
harness. The benchmark binaries match the final build bytes.

| Execution | Static median | Shared median | Peak host RSS |
|---|---:|---:|---:|
| Native x86-64 | 77.250 ms | 51.839 ms | 512 KiB |
| AArch64 QEMU | 263.730 ms | 493.774 ms | 12,524 / 12,532 KiB |

The QEMU numbers include emulation overhead and must not be extrapolated
to ARM hardware. These are five observed whole-process samples rather than
a general static-vs-shared performance ranking.

## Symbolic boundary

`ParrSymbolic.hs` uses the existing PUEIR S-expression parser and
Vanish/PUEIR exact reference. It does not evaluate polynomials itself.
The `pueir` mode accepts the existing bounded `vanish` and conditional
certificate records. The `smt` mode translates a restricted polynomial
grammar to QF_NRA SMT-LIB with explicit real variables (x, y, z), integer
and rational constants, bounded powers, addition, subtraction and
multiplication. Supported requests include:

```text
(identity (vars x y) (pow (+ x y) 2)
          (+ (+ (* x x) (* 2 (* x y))) (* y y)))
(feasible (vars x y) (eq x 1) (eq y (sub 1 x)))
```

`solve.sh` calls the existing external Z3 solver with a bounded timeout.
It maps unsatisfiable identity negation to IDENTITY_VERIFIED, satisfiable
negation to COUNTEREXAMPLE_EXISTS, and feasibility results separately.
Unsupported syntax, oversized input, missing solver, timeout or ambiguous
solver output returns UNKNOWN. The parser accepts no arbitrary SMT commands.
The 6/6 PUEIR and 12/12 solver-adapter fixture outcomes replay exactly.
One actual counterexample to x²=x is x=1/2. A feasible constraint result
does not certify uniqueness. All answers are UNADMITTED for execution
authority.

This is a specific polynomial subset, not a replacement for general
Wolfram Resolve. The original licensed Wolfram reference host, WLT
execution and LibraryLink ABI remain outstanding. No proprietary SDK
headers or engine files are redistributed. No new learning engine,
interpreter or authority registry is required.
