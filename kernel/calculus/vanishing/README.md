# VANISH-LISP interface

Pinned original: `fcb8413ac38b1e39f91d3b95e6731fb11b061325`, preserved in
`archive/upstream/vanishing-calculator/original` with its original AGPL
license and all 123 tracked files, including historical proof and binary
pipeline evidence.

The connected interface uses existing Common Lisp and the Plumbline
calculus image. No new numerical engine, evaluator, execution authority
or runtime dependency is installed. Historical Racket, Emacs Lisp,
POP-11, XSLT and ELF sources are preserved separately.

## Use

```sh
sh kernel/calculus/vanishing/run.sh requests.sexp /tmp/vanish-run
make check-vanishing VANISH_OUT=/tmp/vanish-check
# Optional original source compatibility/diagnostic gate; no installation:
make check-vanishing-upstream VANISH_UPSTREAM_OUT=/tmp/vanish-original LEAN_HOME=/path/to/lean
```

One request per line. Examples use the original surface spelling:

```lisp
(vanish (- x x))
(vanish (- (pow x 4) 1))
(cert (target (- (pow x 4) 1))
  (generators (- (pow x 2) 1))
  (quotients (+ (pow x 2) 1))
  (remainder 0)
  (verdict 1))
```

Serialize the certificate on a single line for the bounded adapter.
The adapter supports a deliberate subset: integer literals of magnitude
at most 1,000,000, one formal variable `x`, binary addition and product,
unary/binary subtraction, powers with exponent 0–8, degree ≤32 and bounded
expression size and weight. No arbitrary Lisp evaluation, definitions,
actions, external process calls or proof/seal requests are accepted from
the request file. It translates to existing `algebraeq` commands in
`kernel/calculus`; the original symbolic kernel computes the answer.
The image used for repeated readback is a fresh stock Plumbline image,
not an altered interpreter.

| Result | Meaning |
|---|---|
| IDENTICALLY_ZERO | Exact integer-polynomial canonical equality with zero |
| NOT_IDENTICALLY_ZERO | Polynomial not identically zero; it may vanish at particular inputs |
| CONDITIONAL_IDENTITY | Matched target and sum of supplied cofactor/generator products, literal zero remainder, matched list lengths |
| INVALID_CERTIFICATE | Supplied product identity not equal to target |
| REJECTED / ABSTAIN | Unsupported, malformed, resource-limited or unqualified input |

These are bounded computational observations, not automatically emitted
Lean proof terms or operational permissions. All outputs carry
`UNADMITTED`. The `verdict` field is checked as a certificate claim
and never used as proof. Independent base-only Haskell invokes the
existing PUEIR exact arithmetic at 33 integer points for supported
polynomials of degree ≤32. A polynomial of bounded degree that agrees
at more distinct points than its degree is identically equal.
The reference adapter spells standalone subtraction as a distinct
symbol before using the existing PUEIR parser; the parser source is unchanged.

The original Lean proof-carrying contract, `ValidCert`, is universal:
the identity holds in each environment, the cofactor/generator lengths
match, and the remainder is literally zero. `cert_soundness` concludes
target vanishing under the generator vanishing assumptions.
Digest consistency of an ELF container alone does not establish this
proposition. The separately audited original loader accepted an invalid
witness after it was re-sealed; that negative control is retained.
The original C signed overflow controls are also preserved as
out-of-domain diagnostics, not failure of the exact Lisp arithmetic.

Native original checks use Lean 4.35.0 compatibility, not the pinned
historical 4.12.0 environment. The original Emacs/Racket/POP-11/Elixir/XSLT
pipeline was not qualified in its entirety. Self-rewriting demo scripts
were executed only on disposable copies, then verified byte-for-byte
restored; never load them into the live Plumbline world.

See [measured evidence](../../../evidence/vanishing) and
[`upstream-audit/README.md`](upstream-audit/README.md).
