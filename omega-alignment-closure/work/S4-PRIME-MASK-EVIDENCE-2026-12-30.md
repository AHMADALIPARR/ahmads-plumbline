# S4 sovereign-prime-mask — NATIVE COMPILER STAGE COMPLETION
Date: 2026-12-30
Status: COMPLETE (isolated workspace only; NOT pushed, NOT merged, repo untouched)
Worker: S4 stage worker, Ω-NONREC

## Deliverables (isolated workspace only)
- `omega-native-compiler/OmegaPrimeMask.hs` (module OmegaPrimeMask)
- `omega-native-compiler/OmegaPrimeMaskDriver.hs` (module Main)
- This evidence file: `omega-native-compiler/S4-PRIME-MASK-EVIDENCE-2026-12-30.md`
- Build dir: `omega-native-compiler/build-s4/` (own -hidir/-odir)

No repo file was edited. No push, no merge. Other S-stage workers
are concurrently writing into the same `omega-native-compiler/`
directory (OmegaBoundary, OmegaField, OmegaPoly, OmegaPirtm,
OmegaQuantum, OmegaResonance, OmegaPaper files appeared during
this run); this stage's files are OmegaPrimeMask*.hs + build-s4/.

## 1. Rust audit (read only, plain text; NOT executed)
Source: `sovereign-utqc/repo/sovereign-utqc/crates/sovereign-prime-mask/src/lib.rs`
(108 lines, pinned head 1071e10357339c28f8443c98d6c456a7d1715812).
No cargo/rustc on the host (verified: `which cargo rustc` exit 1);
no Rust install performed. Rust fixtures NOT RUN.

Public API in the crate:
- `P_64: [u64; 64]` — the first 64 primes, 2..311.
- `PrimeMask(pub u64)` — bit k set iff the k-th prime in P_64 is attached.
- `EMPTY` (0), `FULL` (u64::MAX).
- `and`, `or`, `xor`, `not` (bitwise); `is_prime_set(k)`,
  `set(k)`, `clear(k)`; `count_ones`; `prime_value(k)`;
  `product()` (product of set primes, u128 wrapping);
  `to_u64`.
- Tests: exactly ONE #[test] block — a proptest property
  `test_and_or_xor`: for random a, b: `a & b | a & ~b == a`.
  There are NO fixed test vectors, NO value-masking operation,
  NO key, and NO unmasking operation in the Rust crate.

Mask representation: a 64-bit set-membership bitmask indexed by
prime ordinal. It is NOT a cipher and NOT an encryption key.
Prime selection: the table is hard-coded; there is no prime
generation, search, or validation in the crate.

## 2. Defects found / corrections (governance evidence §2 read first)
The prime-mask crate has no analogue of C1–C14, but it has its
own silent-failure defects, corrected here and labelled C-PM0–C-PM3:
- C-PM0 (missing operation, not a bug): the Rust crate has NO
  operation that masks a VALUE. "Masking a value with a
  prime-derived mask" is a PORT-DEFINED extension: maskValue is
  XOR with the mask word (the crate's xor applied to a value);
  unmasking is the same XOR (xor is an involution). Labelled in
  the module header as port-defined, not Rust-defined.
- C-PM1: Rust `set`/`clear` silently return self for k >= 64.
  Port: `setPrime`/`clearPrime` return `Maybe` (Nothing out of
  range). A silent no-op becomes an explicit failure.
- C-PM2: Rust `prime_value` returns 0 for k >= 64; 0 is not a
  prime and the sentinel is indistinguishable from a value.
  Port: `primeValue` returns `Maybe Integer` (Nothing out of range).
- C-PM3: Rust `product` uses `wrapping_mul` on u128. The product
  of the first 64 primes vastly exceeds 2^128, so it wraps
  silently and the result is not the product. Port: `maskProduct`
  uses exact unbounded Integer — no wrapping; the result IS the
  product (verified: full-mask product > 2^128).
- NOT corrected (Rust parity, documented): `isPrimeSet` returns
  False for k >= 64 — "not set" is the correct Boolean answer
  for an out-of-range index; callers needing an error use the
  Maybe functions.

## 3. Security property and limits (do not overclaim)
- Provides: deterministic, reversible (with the same mask)
  obfuscation of the masked integers by XOR. Knowing the mask
  (or the prime set it encodes) recovers the value exactly.
- Does NOT provide: NOT encryption. No secret key, no randomness,
  no authentication, no confidentiality against anyone who sees
  the payload. The mask AND its prime list travel IN the payload,
  so anyone holding the payload can unmask it. XOR with a fixed
  known mask is trivially reversible, and masking two values with
  the same mask leaks their XOR. The stage's purpose is
  prime-gated INDEXING (which primes are attached to a resonance
  value), exactly as the Rust docstring says — not secrecy.
- The SHA-256 seal (OmegaSeal) provides integrity of the sealed
  record, not confidentiality of the payload.

## 4. Stage mask (fixed, deterministic)
Bits set for every prime < 100, i.e. indices k = 0..24
(primes 2..97). Mask word = 2^25 - 1 = 33554431. The rule is
fixed and stated so S5 can unmask from the payload alone; no
out-of-band key exists.

## 5. Input / output encodings
INPUT (S3 resonance, as documented in the S3 brief):
  `R:<a_num>/<a_den>:<b_num>/<b_den>`
  a, b exact Rationals; numerators signed Integers, denominators
  positive Integers. Decoded to normalized Rationals (2/4 -> 1/2).
  Malformed payload -> Left StageFailed. If the actual S3 encoding
  differs at integration time, the integration adapts this decoder.
OUTPUT (canonical, defined here for S5):
  `PM:<maskBits>:<primeCSV>:<ma_num>/<a_den>:<mb_num>/<b_den>`
  maskBits = decimal mask word (0 <= m < 2^64); primeCSV =
  comma-separated primes set in the mask, increasing index order;
  ma_num = a_num XOR maskBits (RAW masked numerator, carried raw
  not normalized — a normalized masked Rational would lose the
  exact masked numerator and break unmasking); denominators
  carried unchanged (masking them could produce 0 or a negative
  denominator, which is not a valid Rational).
  maskDecode validates prefix, four colon fields, mask range,
  primeCSV EXACTLY equal to the primes of the set bits, and
  denominators > 0. maskEncode/maskDecode round-trip exactly.

Example (actually run):
  input:  `R:1744/10:1068/10`  (a = 872/5, b = 534/5)
  output: `PM:33554431:2,3,5,7,11,13,17,19,23,29,31,37,41,43,47,53,59,61,67,71,73,79,83,89,97:33553559/5:33553897/5`
  (872 xor 33554431 = 33553559; 534 xor 33554431 = 33553897.)
  seal:   `2a38ab469df762c53f973ddf2b0e063fbb481b60b1ea4f4da5686ba881b9fdfc`
  (stage id 4, genesis prev seal, evidence "primeMask:PASS",
  policy 1, world digest c3e78ce0…7834, verified by recomputation.)

## 6. Construction caveat (stated, not hidden)
OmegaCompiler keeps the Artifact constructor private and exports
no PrimeMask smart constructor, so `primeMaskStage` builds its
output with `unsafeTestArtifact` — the TEST-ONLY escape hatch
the Omega driver itself uses in isolation. The artifact carries
no pipeline evidence beyond this stage having run, and the
integration that wires S4 into OmegaCompiler must replace
`unsafeTestArtifact` with the real MkArtifact construction
inside OmegaCompiler. (Also: the Phase data constructor
`PrimeMask` collides with this module's `PrimeMask` newtype, so
the module imports OmegaCompiler qualified as OC.)

## 7. Results (actually run)
- GHC build: `--make -Wall -O2 -hide-all-packages -package base`,
  GHC 8.10.7, own -hidir/-odir build-s4. Exit 0, **0 warnings**.
  Clean rebuild from `rm -rf build-s4` also exit 0, 0 warnings.
- Driver: `build-s4/omega-prime-mask-driver`, exit 0.
  **TOTAL: 78 passed, 0 failed, out of 78.**
  Differential 34 (Rust-source expected values + the proptest
  property on 5 concrete pairs; Rust tests NOT RUN), round-trip
  15, stage 12, determinism 3, seal 4, negative 10.
  First run was 77/78: the single failure was the driver's own
  wrong expectation (P_64[32] asserted as 131; the table, matching
  the Rust source, has 137 at index 32 — 127 is index 30, 131 is
  index 31). The table was right; the test expectation was fixed.
  Re-run after the fix: 78/78. A second clean rebuild produced
  byte-identical driver output (diff empty).
- Determinism: stage run twice on `R:1744/10:1068/10` gives
  bit-for-bit identical payloads; seals twice give identical
  hashes (2a38ab46…9fdfc).
- Seal: `primeMaskSeal` returns Just; `verifySeal` True by
  recomputation; hash is 64 lowercase hex; stage id 4.
- Negative controls: 10/10 rejected by real failure paths —
  malformed resonance, zero denominator, wrong-prime unmask
  differs, wrong-mask unmask differs, tampered seal artifact
  rejected, tampered seal hash rejected, primeCSV mismatch
  rejected, out-of-range prime index rejected, non-prime key (4)
  rejected, out-of-range mask word rejected.

## 8. Liquid refinements — LIQUID: UNSAFE (exit 1), reported exactly
Command (as specified in the brief, plus the -i paths the module's
imports require): `liquid --ghc-option=-hide-all-packages
--ghc-option=-package --ghc-option=base` with -i for W, the frozen
omega-acceptance dir, sovereign-utqc/hs, errant-ggml, and the
Sha256 dir; fixpoint dir in PATH; LANG=C.utf8. Full log:
`/tmp/s4-liquid.log` (136 lines).
- Overall verdict: LIQUID: UNSAFE, exit 1. 7 failing constraints.
- ALL 7 are in the IMPORTED dependency
  `/home/hatch/tmp/pr5/pueir/common/src/Sha256.hs` (lines 113–175):
  constraint ids 156 (totality error on a pattern match),
  217 (list-length reasoning in the compression function),
  239/236/233/230 (message-schedule index arithmetic `i - 16`,
  `i - 15`, `i - 7`, `i - 2` — Liquid cannot prove the index
  non-negative), 294 (an Int bound). NONE is in OmegaPrimeMask.hs.
- The target module itself printed `LIQUID: SAFE (0 constraints
  checked)`: Liquid generated 0 checkable constraints for this
  module's two annotations in the full run — they were NOT
  verified there, only not flagged.
- Isolation test of the exact two annotations (same definitions,
  standalone file `/tmp/s4-liq-standalone.hs`, base only):
  LIQUID: UNSAFE, 2 failing constraints (ids 6, 7) — Liquid
  treats `maskBits` as an uninterpreted function and does not
  unfold the newtype projection, so it cannot prove
  `maskBits emptyMask == 0` even though it holds definitionally.
  A `{-@ measure maskBits @-}` variant (`/tmp/s4-liq-standalone2.hs`)
  fails identically (same 2 constraints). The annotations were
  NOT weakened to a tautology (e.g. `emptyMaskValue = 0`) to get
  SAFE — that would prove nothing about the mask.
- The xor involution (unmask(mask(x)) == x) was never submitted
  to Liquid; it is verified by EXECUTION in the driver only.
- Net: the two stated invariants are TRUE and execution-verified
  (driver checks diff:empty-mask-bits-0, diff:full-mask-bits-2^64-1,
  diff:stageMask-bits-2^25-1), but NOT Liquid-verified. The
  UNSAFE verdict is driven by the imported SHA-256 implementation
  and by Liquid's inability to unfold the newtype projection.
  No refinement was weakened.

## 9. Recursion audit (this module only, verified by grep)
- DIRECT_RECURSION = 0. No top-level function calls itself.
  (`unmaskValue = maskValue` is an alias to a different
  function, not a self-call; `maskValue`'s body is `x xor m`.)
  Iteration is via foldl'/foldr/map/list comprehensions over
  the fixed 64-element table.
- TRANSITIVE_RECURSION = no module-level transitive recursion
  through this module's own functions. The module transitively
  calls base-library combinators whose library implementations
  are recursive (map, foldl', foldr, intercalate, zip, reads,
  show, (++)); and non-recursive imported stage/seal functions
  (OmegaSeal.sealStage/verifySeal, OC.artifactPayload). No
  recursive function defined in this module is reachable from
  any other function in this module, because none exists.

## 10. Eleven per-stage fields
SOURCE_PROVENANCE=Rust lib.rs (108 lines, pinned head
  1071e10357339c28f8443c98d6c456a7d1715812), read as plain text,
  NOT executed (no cargo/rustc); governance corrections §2 read.
TYPED_INPUT=Artifact 'Resonance, payload "R:<a_num>/<a_den>:<b_num>/<b_den>" (exact Rationals).
TYPED_OUTPUT=Artifact 'PrimeMask, payload "PM:<maskBits>:<primeCSV>:<ma_num>/<a_den>:<mb_num>/<b_den>".
NATIVE_EXECUTION=GHC 8.10.7 --make -Wall -O2 -hide-all-packages -package base; exit 0, 0 warnings; driver exit 0.
DIFFERENTIAL_TESTS=34/34 vs Rust-source expected values + proptest property on 5 concrete pairs; Rust tests NOT RUN (no toolchain).
LIQUID_REFINEMENTS=UNSAFE (exit 1). Full-module run: 7 failing
  constraints, ALL in imported Sha256.hs (lines 113–175), NONE in
  OmegaPrimeMask.hs; target module printed SAFE (0 constraints
  checked) — the 2 annotations generated no checkable constraints
  there. Isolation: the same 2 annotations standalone are UNSAFE
  (2 constraints) — Liquid treats maskBits as uninterpreted and
  does not unfold the newtype projection; a measure variant fails
  identically. No refinement weakened. Invariants verified by
  execution instead (driver checks diff:empty-mask-bits-0,
  diff:full-mask-bits-2^64-1, diff:stageMask-bits-2^25-1).
DETERMINISM_CHECKS=3/3 (stage payload twice identical, seal hash twice identical, maskValue twice identical).
SHA256_SEAL=2a38ab469df762c53f973ddf2b0e063fbb481b60b1ea4f4da5686ba881b9fdfc (stage 4, genesis prev, "primeMask:PASS", policy 1, world digest c3e78ce0…7834); verified by recomputation.
NEGATIVE_CONTROLS=10/10 rejected.
DIRECT_RECURSION=0
TRANSITIVE_RECURSION=None at module level; only base-library combinators (map/foldl'/foldr/intercalate/zip/reads/show) whose library definitions are recursive.
BENCHMARK_RESULTS=NOT_RUN (no benchmarking authorized or performed).
