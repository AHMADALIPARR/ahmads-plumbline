# VANISH-LISP native audit

Original `AHMADALIPARR/vanishing-calculator`,
`fcb8413ac38b1e39f91d3b95e6731fb11b061325`. The 123 tracked files,
including both license files and original certificates, are hash locked in
original.sha256. No original is edited by the replay.

## Scope and native interfaces

The root and nested `vanishing_calculator.lisp` have identical original
SHA256 d8ed5d66a30f4a1f13037272188deeac900bef019d96bde65d4fb6056f4b60fb.
These are self-rewriting demonstration artifacts, not the symbolic calculus.
The native SBCL 2.5.2 replay runs only disposable independent file copies,
four hide/restore transitions per copy. Fibonacci(10), Primes(30) and
Factorial(5) outputs are checked; every restoration returns the complete
original file byte-for-byte. Base64 is an encoding, not secrecy or an
authenticated execution boundary. The demonstration is never used as a
live Plumbline evaluator.

The actual VANISH-LISP mathematical architecture is distinct:

- `elisp/vanish.el`: limited local rewrite normalizer, symbolic derivative,
  substitution and tri-state predicate `vl-vanish-p`. A non-reduced
  expression is unresolved, not falsified. Original ERT tests are preserved,
  but not run in this environment: Emacs recovery was blocked, and no new
  runtime was installed.
- `scheme/vanish.rkt`: Scheme mirror of the declarative rules and S-expression,
  XML and OpenMath emitter. The Racket/Elixir/XSLT and POP-11 lanes are not
  executed here. No fresh full pipeline ADMIT is claimed.
- `math/poly.h` and `math/poly.c`: bounded sparse native polynomial
  representation with int64 coefficients and at most 256 interned variable
  names. Native operations are not a verifier over unlimited mathematical
  integers. The instrumented negative fixtures intentionally exceed the
  stated small-integer domain; UBSan reports signed overflow on add,
  multiplication and negation. This demonstrates the need for range
  preconditions, not native fail-closed rejection by the uninstrumented
  original.
- `lean/Vanish/Certificate.lean`: `ValidCert c` requires matched generator/
  cofactor lengths, literal zero remainder, and the target identity under
  every integer environment. `cert_soundness` proves the conditional
  zero-locus consequence. It does not trust certificate XML labels, or
  arbitrary hashes in an ELF.

## Qualification

The original Lean pin is 4.12.0. The available native Lean 4.35.0 compatibility
execution builds the original source and certificate tests unchanged; actual
version is recorded separately. The 13 original correspondence theorem
assumption checks print only propext and Quot.sound (or no axioms).
Separate CertificateControls.lean proves three concrete invalid certificate
cases (wrong cofactor, unequal lengths, nonzero remainder), with native
assumption audit. These statements use original ValidCert directly and do
not alter its definition.

The four archived certificate XML files contain target/program sections
whose original eight source hashes match when extracted byte-for-byte.
Using these archived bytes (not newly generated XSLT results), the original
C ELF writer and loader execute four cases; VM outcomes are:

| Example | Unconditional VM result |
|---|---|
| ex1 | zero, exit 0 |
| ex2 | residual x^4 - 1, exit 1 |
| ex3 | residual x - y, exit 1 |
| ex4 | zero, exit 0 |

The archived lowered instruction stream is identical to actual Lean
compiler output on the four examples. The ex2 cofactor certificate proves
a different, conditional proposition: x^4 - 1 = (x^2 + 1)(x^2 - 1),
so the target is zero when the generator is zero. A nonzero polynomial
normal form is not a pointwise universal inequality. The original C VM
does not eliminate the ideal generator at runtime.

Linked ex1+ex4 passes. A one-byte AST mutation in an ELF copy rejects
with a real digest mismatch. The separately marked invalid-witness
fixture changes a certificate's remainder to 1 and re-seals it: native
loader and VM still accept integrity of the resulting file on the
unconditionally zero ex1. This directly distinguishes `VERIFY_PROOF`
section hashing from mathematical certificate verification. No such
payload qualifies for authoritative admission. The independent Lean
nonzero-remainder control is rejected as a valid certificate.

## Replay

`sh check.sh ORIGINAL_REPOSITORY NEW_OUTPUT_DIR`

Requires existing SBCL (SBCL, possibly SBCL_HOME), native Lean toolchain
(LEAN_HOME), and GCC/Clang-compatible C compiler (CC). No package manager,
external runtime installation, or new math evaluator is used. The native
C control harness invokes the original polynomial API. All raw diagnostic
logs are retained; 27 deterministic replay artifacts include original
certificate-derived ELF binaries and proof/operation receipts, excluding
path-specific and timing-dependent output. This bounded test is not a
substitute for the original full admission pipeline.
