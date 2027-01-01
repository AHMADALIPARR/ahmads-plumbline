# SIA-001/002 — finite information and projection arithmetic

Original source: AHMADALIPARR/consciousness-omega at
`a485781d7df7ab677a37fd32e1436f7dcb8810c9`; all 48 tracked files pinned in
original.sha256. The original license and attribution remain in the upstream
archive. This finite research qualification concerns numerical diagnostics
and exact arithmetic, not subjective experience, medical measures, or
physical consciousness claims.

## Source execution and separate adapters

The actual original nine BQN files are invoked individually with the pinned
CBQN 108379f121260e09c008230b6445080850ee4168. Four load and five reject their
historical syntax. Definition-only loading is not mathematical verification.
The historical Klong source has a parser diagnostic at line 3; the original
interpreter keeps prompting on EOF, so the check uses one bounded timeout.
Original Haskell has two unbound `e` uses in Gaussian multiplication;
the native GHC 8.10.7 reproduction is not a Liquid Haskell proof or the
historical pinned GHC 9.6.3 toolchain. All original files remain unchanged.

Two separately classified mechanical adapters are used:
- A scratch Haskell copy repairs the two coordinate-variable bindings
  `e` to `d`. It retains all other original bytes; no refinement proof
  credit is assigned.
- The Klong diagnostic changes only unsupported syntax to Klong's implicit
  x/y/z arguments and local bindings, uses an explicit positive remainder
  (undefined `mp` in the historical source), and preserves the original
  multiplication formula. The diagnostic terminates with an explicit
  exit. A diff is generated against its immutable original.

## Exact and approximate domains

`InformationReference.hs` is a base-only pure finite reference API.
`scalarProjectionParity` returns exact parity before/after multiplication,
with nonnegative scalar and a nonempty Nat list required. This is a scalar
parity invariant, not cohomology of an arbitrary topological object.
`quadraticMul q d` computes exact canonical residue coordinates in
Z_q[u]/(u²-d), for q > 0. The q=2462 quotient has zero divisors; it is not
silently described as a field. The original normalized Gaussian adapter is
tested against the exact reference at q=2462 and q=2147483647. General
coefficient-reduction fixtures additionally cover q=3,5 and d=-1,2.

The floating functions `entropyBits`, `klBits`, and `jointMIBits2`
check input distributions in exact Rational arithmetic before evaluating
numerical logarithms; invalid normalization, support and shape are
rejected. Results are approximate Double values, not proved real identities.
The zero-probability case uses the continuous extension of x log x at zero;
positive target probability with zero reference support is refused (not
a finite KL result). All nonfinite outputs fail closed.

Historical binary entropy and KL pass finite positive distribution probes.
The original Entropy(0,1) emits NaN despite exit 0. Historical MutualInfo
uses concatenation, which cannot distinguish independent and correlated
joint distributions with the same marginals; the explicit joint-entropy
control yields 0 versus 0.1887218755408675 bits for the positive 2x2 fixtures.
The original obstruction predicate receives this concatenation diagnostic;
its all-zero results are not evidence of actual subsystem reducibility.
The loss selector's 25 threshold tests are finite arithmetic, not qualified
functor or topology preservation. Phi source does not compile and is not
silently replaced. The independent typed Dex Float64 array implementation
is a separate finite numerical reference; its native decimal output has
~7 significant digits, so scaled tolerance is 5e-7, not exact equality.

At modulus q=2147483647, the independent CBQN native direct product
for a=b=q-1 yields residue 2147483644 instead of exact 1. This is a
separate reproducible precision witness, not a claimed execution of the
malformed historical finite-field source. The separate SafeMul probe
splits the second operand in radix 2^16. For canonical residues below
q each partial product is less than 2^47, within binary64 exact integer
range. The 49 tested boundary products match the exact Haskell API.
The normalized Klong arbitrary-precision implementation independently
matches 512 add/subtract/multiply results.

## Run

`sh check.sh ORIGINAL_TRACKED_TREE NEW_OUTPUT_DIR`

Environment: BQN (pinned executable), KG, KLONGPATH (native lib/image);
GHC; DEX, DEX_ROOT, DEX_SHA256, DEX_UPSTREAM_MANIFEST, DEX_CACHE_SEED
(the existing Plumbline pinned Dex backend). Original and adapter exits,
source hashes, probes, numerical parity and finite witnesses are retained.
The portable gate checks actual diagnostics and canonical outputs rather
than trusting unchanged original Makefile's masked exits. No original
proof is weakened and no experiential interpretation is admitted.
