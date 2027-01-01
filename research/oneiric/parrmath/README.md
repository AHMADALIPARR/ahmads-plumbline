# ParrMath — symbolic constraint and native arithmetic lane

The original [ParrMath v0.1.0 paclet](../../../archive/upstream/levy-characterization-lean/original/ParrMath)
is preserved under the AGPL-3.0-only upstream boundary. Its Wolfram Language
kernel defines finite-field arithmetic, AES byte transformations and a
`VerifyPolynomial` predicate using `Resolve[ForAll[vars, expr], Reals]`.
The original WLT suite explicitly invokes `CreateLibrary` and
`LibraryFunctionLoad` to compile and load ParrGF256; merely loading the
paclet does not establish native LibraryLink execution.

The two-boundary experiment could express real polynomial constraints
and ask the licensed Wolfram kernel to verify them independently. In
ONEIRIC-001 the existing finite enumerator is the executed boundary
reference; no replacement CAS, fake Wolfram SDK or claim of universal
quantifier elimination is introduced. Vanish VM artifacts and
LibraryLink shared objects are distinct executable representations.

## Native bounded regression

```sh
make check-oneiric-parrmath ONEIRIC_PARR_OUT=/private/new-parrmath-run
```

The original four source hashes are checked. The unchanged LibraryLink
translation unit is compiled first, recording its actual exit status.
In the current environment the build exits 1 because WolframLibrary.h
is unavailable, and the Wolfram executable is unavailable. The WLT,
LibraryLink loading and real-polynomial verification remain unexecuted.

The test-only adapter then extracts the four pure static functions
verbatim into the disposable build directory (not the LibraryLink ABI).
Independent carryless polynomial multiplication followed by long
division modulo 0x11B, brute-force inverses and rotate-based affine
reference are used only in the test harness. The original routines
are compiled with C99 and tested under the undefined-behavior sanitizer:

- 65,536/65,536 multiplication inputs;
- 256/256 inverse values, 256/256 S-box values;
- both inverse round trips and the S-box permutation on all 256 bytes;
- five standard known values.

Both independent clean output directories match the deterministic replay
manifest. This is bounded native arithmetic evidence only, not Wolfram
paclet qualification. No original upstream code was modified.

## Portable ABI

[PARR-PORTABLE-001](portable/README.md) reuses the very same source-locked
pure arithmetic extraction in standard C99 static and shared libraries.
It also offers bounded PUEIR and Z3 symbolic verification adapters without
Wolfram, while retaining the original paclet as a separate reference.
