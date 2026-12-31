{-# LANGUAGE DataKinds #-}
-- | S3 sovereign-resonance-word: native base-only Haskell port.
--
-- SOURCE PROVENANCE
--   Rust authority (read-only, pinned head
--   1071e10357339c28f8443c98d6c456a7d1715812):
--     sovereign-utqc/repo/sovereign-utqc/crates/
--       sovereign-resonance-word/src/lib.rs (105 lines)
--     plus its field dependency
--       sovereign-field-simd/src/lib.rs (SimdGoldilocks,
--       P = 2^64 - 2^32 + 1 = 18446744069414558421)
--   No Rust file is copied; no cargo/rustc exists on the
--   host, so the Rust #[test] cases were READ, not executed.
--   The Haskell differential tests below are equivalents
--   run against the documented expected values.
--
--   Clojure resonance math (read-only):
--     sedp-006-execution/errant-ggml/resonance.clj
--     (sovereign.resonance) and ResonanceVerify.hs.
--   The established values TRS = 174.4φ + 106.8
--   ≈ 388.985128 and norm N(TRS) = -1916/5 = -383.2 are
--   RECOMPUTED here in exact Rational arithmetic and
--   checked by the driver.
--
-- RUST vs CLOJURE — AGREEMENT / DIFFERENCE (documented)
--   The two sources define DIFFERENT "resonance" objects
--   that share only the name and the golden-ratio theme:
--   * Rust: a 64-bit packed WORD. Bits 0..6 = class
--     (0..95, the R96 resonance class), bits 7..63 =
--     57-bit payload. It maps lattice elements to
--     Goldilocks field elements (to_field / from_field).
--     It defines NO phi algebra, NO TRS, NO ME/AN/KI/
--     DINGIR components, NO norm, NO Galois shadow.
--   * Clojure: a symbolic TRS over Q(√5). φ-weights
--     φ^d reduce via φ² = φ + 1; ME/AN/KI/DINGIR bias
--     arrays over 8 node depths give
--     TRS = 174.4φ + 106.8, norm -1916/5.
--   The RUST crate is the stage authority for the word
--   (pack/unpack/class/payload/R96/field conversion).
--   The CLOJURE math is ported alongside as the
--   resonance-VALUE algebra (exact Q(√5) arithmetic,
--   Galois shadow, norm, TRS recomputation), because the
--   stage's polynomial input is evaluated at φ to produce
--   the resonance value carried with the word. Where the
--   two agree (φ² = φ + 1 reduction; the golden ratio as
--   the resonance constant) this module cites the Clojure
--   values; where they differ, the Rust semantics win
--   for the word and the difference is stated here, not
--   papered over.
--
-- RUST DEFECTS FOUND (governance-port §2 corrections
-- applied where the same defect class appears)
--   D1. R96::from_lattice takes p: u8 with NO bound check.
--       p in 48..127 yields class 96..255, violating the
--       documented 0..95 range; p >= 128 overflows u8 in
--       debug (p*2 panics) or wraps in release. CORRECTED:
--       fromLattice validates p in 0..47 and b in 0..255
--       and returns Either; out-of-range is rejected.
--   D2. ResonanceWord::to_field calls
--       SimdGoldilocks::from_canonical, which is
--       UNCHECKED: a word >= P is not a canonical field
--       element yet is accepted silently. Conversely
--       from_field wraps ANY canonical field value into
--       a word, so it can produce words whose class bits
--       are 96..127, violating the class invariant.
--       CORRECTED: wordToField rejects words >= P;
--       wordFromField rejects values >= P and values
--       whose low 7 bits are >= 96.
--   D3. ResonanceWord::pack uses assert! (panic, not an
--       error). CORRECTED: packWord returns Either.
--   (The governance-port §2 defects C1..C14 concern the
--   covenant/agent/linear/worm/bdd crates, not this
--   crate; none of them is ported here. The seal used by
--   the driver is OmegaSeal, which verifies by exact
--   recomputation — the C1 correction, not the Rust
--   hash-length-only verify.)
--
-- EXACT vs APPROXIMATE (kept separate)
--   Exact symbolic calculation uses QPair throughout: an exact
--   rational as an integer pair (numerator, denominator) with
--   denominator > 0 and reduced (canonical) form, enforced by
--   construction through mkQPair (gcd normalization) and
--   checked by the driver. Liquid 0.8.10.7 cannot elaborate
--   the Rational sort ("The sort (GHC.Real.Ratio int) is not
--   numeric"), so Rational does not appear in this module at
--   all (closure item 6, 2026-12-30): PhiVal = a*φ + b with
--   a, b :: QPair, canonical by construction. Double is used
--   ONLY for the displayed decimal approximation (phiApprox)
--   and for the tolerance check |num - canon| < 1e-6. The
--   approximation is labelled "approx=" in the payload and is
--   never mixed into the exact value.
--
-- STAGE MAPPING (Polynomial -> Resonance)
--   Input payload (S2 encoding): "P:<n>:<e1>,...,<en>"
--   with n >= 1 integer coefficients. A malformed
--   payload returns Left StageFailed.
--   * Resonance word: class = e1 mod 96 (first
--     coefficient); payload = (Σ_{i>=2} |e_i| * 96^(i-2))
--     mod 2^57 (base-96 positional accumulation of the
--     remaining coefficients, reduced mod 2^57).
--   * Resonance value: the polynomial evaluated at φ,
--     P(φ) = Σ e_i * φ^(i-1), reduced exactly via
--     φ^n = F(n)φ + F(n-1).
--   Output payload (canonical encoding):
--     "R:<word>:<aNum>/<aDen>:<bNum>/<bDen>:approx=<dec>"
--   where <word> is the decimal u64 word, a/b are the
--   exact reduced Rationals of P(φ) = aφ + b, and the
--   approx field is the Double display only.
--   resEncode/resDecode round-trip; resDecode rejects a
--   non-canonical encoding (unreduced rational, bad
--   denominator, leading-zero decimal, approx field that
--   does not match the exact value).
--
-- NOTE ON THE ARTIFACT CONSTRUCTOR
--   MkArtifact is private to OmegaCompiler, so this
--   module cannot construct Artifact 'Resonance directly.
--   resonanceStage therefore wraps the canonical payload
--   with unsafeTestArtifact, the TEST-ONLY escape hatch
--   OmegaCompiler itself documents for isolated stage
--   use. The payload, the mapping and the failure paths
--   are the real implementation; the integration step
--   must move this function INTO OmegaCompiler (replacing
--   the StageUnimplemented S3 stub) so the stage runs
--   under the compiler authority instead of the hatch.
--   Until then, no Artifact 'Resonance produced here
--   carries pipeline evidence.
--
-- Base only. No new dependencies.
module OmegaResonance
  ( QPair (..)
  , mkQPair
  , qFromInteger
  , qApprox
  , PhiVal (..)
  , phiZero
  , phiOne
  , phiFromInteger
  , phiAdd
  , phiSub
  , phiNeg
  , phiMul
  , phiScale
  , phiPower
  , phiApprox
  , phiShadow
  , phiNorm
  , fib
  , depths
  , biases
  , symbolSumExact
  , trsExact
  , trsNormExact
  , ResonanceWord (..)
  , neutralWord
  , packWord
  , unpackWord
  , wordClass
  , wordPayload
  , goldilocksPrime
  , maxPayload
  , wordToField
  , wordFromField
  , R96 (..)
  , fromLattice
  , parsePolynomial
  , wordFromCoefficients
  , phiFromCoefficients
  , resEncode
  , resDecode
  , resonancePayload
  , resonanceStage
  ) where

import Data.Bits ((.&.), (.|.), shiftL, shiftR)
import Data.Char (isDigit)
import Data.List (foldl')
import Data.Word (Word64)
import OmegaCompiler
    ( Artifact
    , Phase (..)
    , StageError (..)
    , artifactPayload
    , unsafeTestArtifact
    )

-- ── Exact rationals as integer pairs ────────────────────────
-- Liquid 0.8.10.7 cannot elaborate the Rational sort, so
-- exact rationals are integer pairs (numerator, denominator)
-- with the denominator invariant carried as a Liquid
-- refinement on the field (denominator > 0) and the reduced
-- (canonical) form enforced by construction: the ONLY way to
-- build a QPair is mkQPair, which normalizes by gcd. The
-- canonical form is verified by execution in the driver
-- (exact values, resEncode/resDecode round-trip, rejection
-- of non-canonical encodings), not by Liquid: Liquid cannot
-- reason about gcd.
{-@ data QPair = QPair { qpNum :: Integer, qpDen :: {v:Integer | v > 0} } @-}

-- | An exact rational as an integer pair (numerator,
-- denominator). Denominator is invariantly > 0 and the pair
-- is invariantly reduced (canonical): mkQPair is the only
-- constructor path, and it normalizes by gcd. Zero is
-- (0, 1).
data QPair = QPair
    { qpNum :: Integer
    , qpDen :: Integer
    } deriving (Eq, Show)

-- | The only way to build a QPair: normalize (n, d) by
-- gcd(|n|, d) so the result is reduced, with denominator
-- > 0. Callers pass d > 0; a non-positive d defensively
-- yields 0/1 (that branch is never taken by any caller in
-- this module). The gcd guard (g > 0 && g <= d) gives
-- Liquid the facts it needs for d `div` g > 0: with
-- d >= g > 0, the Euclidean division d `div` g is >= 1.
{-@ mkQPair :: n:Integer -> d:{v:Integer | v > 0} -> {v:QPair | qpDen v > 0} @-}
mkQPair :: Integer -> Integer -> QPair
mkQPair n d
  | d <= 0 = QPair 0 1
  | otherwise =
      let g = gcd (abs n) d
       in if g > 0 && g <= d
            then QPair (n `div` g) (d `div` g)
            else QPair n d

-- | An integer as an exact rational (n/1).
{-@ qFromInteger :: n:Integer -> {v:QPair | qpDen v > 0} @-}
qFromInteger :: Integer -> QPair
qFromInteger n = QPair n 1

-- | Decimal approximation of an exact rational. DISPLAY
-- ONLY: never mixed into the exact value.
qApprox :: QPair -> Double
qApprox (QPair n d) = fromInteger n / fromInteger d

-- | Exact rational addition: (n1/d1) + (n2/d2).
qAdd :: QPair -> QPair -> QPair
qAdd (QPair n1 d1) (QPair n2 d2) =
    mkQPair (n1 * d2 + n2 * d1) (d1 * d2)

-- | Exact rational subtraction.
qSub :: QPair -> QPair -> QPair
qSub (QPair n1 d1) (QPair n2 d2) =
    mkQPair (n1 * d2 - n2 * d1) (d1 * d2)

-- | Exact rational negation.
qNeg :: QPair -> QPair
qNeg (QPair n d) = QPair (-n) d

-- | Exact rational multiplication.
qMul :: QPair -> QPair -> QPair
qMul (QPair n1 d1) (QPair n2 d2) = mkQPair (n1 * n2) (d1 * d2)

-- ── Liquid refinements (key invariants) ─────────────────────
-- The PhiVal norm identity is NOT stated as a refinement
-- here; it is checked exactly by the driver instead.
-- These refinements cover the integer/word invariants.
{-@ fib :: n:Nat -> {v:Integer | v >= 0} @-}
{-@ wordClass :: ResonanceWord -> {c:Int | 0 <= c && c < 96} @-}
{-@ wordPayload :: ResonanceWord -> {p:Word64 | p < 144115188075855872} @-}
{-@ packWord :: c:{v:Int | 0 <= v && v < 96} -> p:{v:Word64 | v < 144115188075855872} -> Either String ResonanceWord @-}

-- ── Exact Q(√5) arithmetic ──────────────────────────────────

-- | An exact element of Q(√5): a*φ + b, with a, b
-- canonical QPairs (denominator > 0, reduced by
-- construction through mkQPair).
data PhiVal = PhiVal
    { phiCoef :: QPair
    , phiConst :: QPair
    } deriving (Eq, Show)

-- | The golden ratio as a Double, for display only.
phiDouble :: Double
phiDouble = (1 + sqrt 5) / 2

phiZero :: PhiVal
phiZero = PhiVal (qFromInteger 0) (qFromInteger 0)

phiOne :: PhiVal
phiOne = PhiVal (qFromInteger 0) (qFromInteger 1)

phiFromInteger :: Integer -> PhiVal
phiFromInteger c = PhiVal (qFromInteger 0) (qFromInteger c)

phiAdd :: PhiVal -> PhiVal -> PhiVal
phiAdd (PhiVal a1 b1) (PhiVal a2 b2) = PhiVal (qAdd a1 a2) (qAdd b1 b2)

phiSub :: PhiVal -> PhiVal -> PhiVal
phiSub (PhiVal a1 b1) (PhiVal a2 b2) = PhiVal (qSub a1 a2) (qSub b1 b2)

phiNeg :: PhiVal -> PhiVal
phiNeg (PhiVal a b) = PhiVal (qNeg a) (qNeg b)

-- | Multiplication, using φ² = φ + 1:
-- (aφ+b)(cφ+d) = (ac+ad+bc)φ + (ac+bd).
phiMul :: PhiVal -> PhiVal -> PhiVal
phiMul (PhiVal a b) (PhiVal c d) =
    PhiVal
        (qAdd (qAdd (qMul a c) (qMul a d)) (qMul b c))
        (qAdd (qMul a c) (qMul b d))

phiScale :: QPair -> PhiVal -> PhiVal
phiScale r (PhiVal a b) = PhiVal (qMul r a) (qMul r b)

-- | Fibonacci numbers, iterative (foldl', no recursion in
-- this module). fib n is F(n) for n >= 0; a negative
-- argument defensively returns 0 and is never used by
-- phiPower (which handles n <= 0 separately).
fib :: Int -> Integer
fib n
  | n <= 0 = 0
  | otherwise = fst (foldl' step (0, 1) [1 .. n])
  where
    step (a, b) _ = (b, a + b)

-- | φ^n = F(n)φ + F(n-1), exactly, for every n.
-- n = 0 gives 1. Negative n uses φ^-1 = φ - 1 and exact
-- repeated multiplication (no recursion).
phiPower :: Int -> PhiVal
phiPower n
  | n == 0 = PhiVal (qFromInteger 0) (qFromInteger 1)
  | n > 0 =
      PhiVal
        (qFromInteger (fib n))
        (qFromInteger (fib (n - 1)))
  | otherwise =
      foldl'
        phiMul
        phiOne
        (replicate
            (-n)
            (PhiVal (qFromInteger 1) (qFromInteger (-1))))

-- | Decimal approximation of a resonance value. DISPLAY
-- ONLY: never mixed into the exact value.
phiApprox :: PhiVal -> Double
phiApprox (PhiVal a b) = qApprox a * phiDouble + qApprox b

-- | Galois shadow σ(aφ+b) = a(1-φ) + b = (-a)φ + (a+b),
-- exact. σ(φ) = -1/φ = 1 - φ ≈ -0.618.
phiShadow :: PhiVal -> PhiVal
phiShadow (PhiVal a b) = PhiVal (qNeg a) (qAdd a b)

-- | Norm N(aφ+b) = (aφ+b)·σ(aφ+b) = -a² + ab + b²,
-- exact QPair. Uses φ·σ(φ) = -1 and φ + σ(φ) = 1.
phiNorm :: PhiVal -> QPair
phiNorm (PhiVal a b) =
    qAdd (qAdd (qNeg (qMul a a)) (qMul a b)) (qMul b b)

-- ── Clojure resonance: TRS recomputation ────────────────────

-- | Node depths, topo order: Source Retrieval Filtering
-- Ranking ContextAssembly Reasoning Metatron MagmaCore.
depths :: [Int]
depths = [0, 1, 2, 3, 4, 5, 5, 6]

-- | Sumerian bias arrays from resonance.clj, as exact
-- QPairs (tenths).
biases :: [(String, [QPair])]
biases =
  [ ("ME",     [ qFromInteger 1, qFromInteger 1, qFromInteger 1, qFromInteger 1, qFromInteger 1, qFromInteger 1, qFromInteger 1, qFromInteger 1])
  , ("AN",     [ mkQPair 8 10, mkQPair 14 10, mkQPair 8 10, mkQPair 8 10, mkQPair 8 10, mkQPair 12 10, mkQPair 8 10, mkQPair 8 10])
  , ("KI",     [ mkQPair 9 10, mkQPair 9 10, mkQPair 14 10, mkQPair 9 10, mkQPair 14 10, mkQPair 9 10, mkQPair 9 10, mkQPair 9 10])
  , ("DINGIR", [ mkQPair 7 10, mkQPair 7 10, mkQPair 7 10, mkQPair 7 10, mkQPair 7 10, mkQPair 16 10, mkQPair 18 10, mkQPair 16 10])
  ]

-- | Exact symbolic sum for one symbol: Σ bias_d * φ^(d+1).
symbolSumExact :: [QPair] -> PhiVal
symbolSumExact bias =
    foldl' addTerm phiZero (zip depths bias)
  where
    addTerm acc (d, b) = phiAdd acc (phiScale b (phiPower (d + 1)))

-- | TRS = ME + AN + KI + DINGIR, exact.
-- Expected: 872/5 φ + 534/5 (= 174.4φ + 106.8).
trsExact :: PhiVal
trsExact = foldl' phiAdd phiZero [symbolSumExact bias | (_, bias) <- biases]

-- | N(TRS), exact. Expected: -1916/5 = -383.2.
trsNormExact :: QPair
trsNormExact = phiNorm trsExact

-- ── Rust resonance word (stage authority) ───────────────────

-- | Goldilocks prime P = 2^64 - 2^32 + 1 (SimdGoldilocks::P).
goldilocksPrime :: Word64
goldilocksPrime = 18446744069414558421

-- | Largest payload: 2^57 - 1 fits in 57 bits; the bound
-- itself is 2^57.
{-@ maxPayload :: {v:Word64 | v == 144115188075855872} @-}
maxPayload :: Word64
maxPayload = 144115188075855872

-- | A 64-bit resonance word: bits 0..6 = class (0..95),
-- bits 7..63 = 57-bit payload. (Rust: ResonanceWord(pub u64).)
newtype ResonanceWord = ResonanceWord
    { wordBits :: Word64
    } deriving (Eq, Show)

-- | Neutral element (Rust: NEUTRAL = 0).
neutralWord :: ResonanceWord
neutralWord = ResonanceWord 0

-- | Pack class and payload (Rust: pack, asserts replaced
-- by Either — defect D3 corrected).
packWord :: Int -> Word64 -> Either String ResonanceWord
packWord cls payload
  | cls < 0 || cls >= 96 =
      Left "packWord: class must be in 0..95"
  | payload >= maxPayload =
      Left "packWord: payload must fit in 57 bits"
  | otherwise =
      Right (ResonanceWord ((payload `shiftL` 7) .|. fromIntegral cls))

-- | Unpack into (class, payload) (Rust: unpack).
unpackWord :: ResonanceWord -> (Int, Word64)
unpackWord w = (wordClass w, wordPayload w)

-- | Get class (Rust: class). NOTE (closure item 6): the
-- annotation {c:Int | 0 <= c && c < 96} is TRUE for every
-- word the module can construct (packWord, wordFromField,
-- neutralWord all enforce class < 96) but Liquid cannot
-- prove it: the upper half (c < 96) is FALSE for arbitrary
-- bit patterns reachable through the exported constructor,
-- so no behavior-preserving proof exists -- discharging it
-- would require silently remapping invalid class bits
-- (clamp/mod) or weakening the annotation, both refused.
-- The lower half (c >= 0) IS provable with a guard, but
-- the guard alone leaves the verdict UNSAFE, so it is not
-- kept: the projection stays the faithful Rust read.
wordClass :: ResonanceWord -> Int
wordClass (ResonanceWord w) = fromIntegral (w .&. 0x7F)

-- | Get payload (Rust: payload). The guard is defensive
-- and provably unreachable: for any Word64 w,
-- w `shiftR` 7 < 2^57 always, so the then-branch never
-- fires. It exists only because Liquid 0.8.10.7 cannot
-- derive a bound for shiftR on Word64; the guard gives it
-- the fact (same pattern as mkQPair's gcd guard). No
-- observable behavior changes on any input.
wordPayload :: ResonanceWord -> Word64
wordPayload (ResonanceWord w) =
    let p = w `shiftR` 7
     in if p >= maxPayload then 0 else p

-- | Convert to a Goldilocks field element (Rust: to_field
-- via from_canonical, UNCHECKED — defect D2 corrected:
-- a word >= P is not canonical and is rejected).
wordToField :: ResonanceWord -> Either String Word64
wordToField (ResonanceWord w)
  | w >= goldilocksPrime =
      Left "wordToField: word is not a canonical Goldilocks field element (>= P)"
  | otherwise = Right w

-- | Create from a field element (Rust: from_field via
-- to_canonical, unchecked — defect D2 corrected: a
-- non-canonical value, or one whose class bits are
-- >= 96, is rejected instead of silently producing an
-- invalid word).
wordFromField :: Word64 -> Either String ResonanceWord
wordFromField f
  | f >= goldilocksPrime =
      Left "wordFromField: field value is not canonical (>= P)"
  | fromIntegral (f .&. 0x7F) >= (96 :: Int) =
      Left "wordFromField: field value class bits >= 96"
  | otherwise = Right (ResonanceWord f)

-- ── R96 resonance class ─────────────────────────────────────

-- | Resonance class R96 (0..95) (Rust: R96(pub u8)).
newtype R96 = R96
    { r96Index :: Int
    } deriving (Eq, Show)

-- | Create from lattice (p, b) (Rust: from_lattice:
-- class = p*2 + b%2). The Rust version does NOT check
-- p < 48 (defect D1); this version validates p in
-- 0..47 and b in 0..255 and rejects out-of-range input.
fromLattice :: Int -> Int -> Either String R96
fromLattice p b
  | p < 0 || p >= 48 =
      Left "fromLattice: p must be in 0..47"
  | b < 0 || b > 255 =
      Left "fromLattice: b must be in 0..255"
  | otherwise = Right (R96 (p * 2 + b `mod` 2))

-- ── Polynomial payload decoding ─────────────────────────────

-- | Split a string on a separator (foldr; no recursion
-- in this module).
splitOn :: Char -> String -> [String]
splitOn c = foldr step [[]]
  where
    step x acc =
        case acc of
          [] -> [[x]]
          (cur : rest)
            | x == c -> [] : acc
            | otherwise -> (x : cur) : rest

-- | Strict integer text: optional '-' then 1+ digits.
isIntegerText :: String -> Bool
isIntegerText ('-' : rest) = not (null rest) && all isDigit rest
isIntegerText s = not (null s) && all isDigit s

-- | Strict decimal text: 1+ digits, no leading zero
-- unless the text is exactly "0". (take 1, not head:
-- Liquid cannot prove the head call safe from the
-- null check alone.)
isDecimalText :: String -> Bool
isDecimalText s =
    not (null s)
        && all isDigit s
        && (length s == 1 || take 1 s /= "0")

-- | Parse an Integer only if the whole text is a strict
-- integer literal.
parseStrictInteger :: String -> Maybe Integer
parseStrictInteger s
  | not (isIntegerText s) = Nothing
  | otherwise =
      case reads s of
        [(v, "")] -> Just v
        _ -> Nothing

-- | Decode the S2 polynomial payload "P:<n>:<e1>,...,<en>".
-- n >= 1; the coefficient count must match n.
parsePolynomial :: String -> Either StageError [Integer]
parsePolynomial payload =
    case splitOn ':' payload of
      ["P", nStr, coeffStr] ->
          case parseStrictInteger nStr of
            Nothing ->
                Left (StageFailed "parsePolynomial: n is not an integer")
            Just n
              | n < 1 ->
                  Left (StageFailed "parsePolynomial: n must be >= 1")
              | otherwise ->
                  let coeffTexts = splitOn ',' coeffStr
                   in if fromIntegral (length coeffTexts) /= n
                        then
                          Left
                              (StageFailed
                                  "parsePolynomial: coefficient count does not match n")
                        else case mapM parseStrictInteger coeffTexts of
                               Nothing ->
                                   Left
                                       (StageFailed
                                           "parsePolynomial: coefficient is not an integer")
                               Just coeffs -> Right coeffs
      _ ->
          Left
              (StageFailed
                  "parsePolynomial: expected P:<n>:<e1>,...,<en>")

-- ── Stage mapping ───────────────────────────────────────────

-- | Resonance word from polynomial coefficients (see the
-- module header for the documented mapping): class =
-- e1 mod 96; payload = (Σ_{i>=2} |e_i| * 96^(i-2))
-- mod 2^57.
wordFromCoefficients :: [Integer] -> Either StageError ResonanceWord
wordFromCoefficients [] =
    Left (StageFailed "wordFromCoefficients: empty polynomial")
wordFromCoefficients (e1 : rest) =
    let cls = fromInteger (e1 `mod` 96)
        payloadBig =
            foldl' addTerm 0 (zip [0 :: Integer ..] rest)
        addTerm acc (i, e) = acc + abs e * (96 ^ i)
        payload = fromInteger (payloadBig `mod` (144115188075855872 :: Integer))
     in case packWord cls payload of
          Left err -> Left (StageFailed err)
          Right w -> Right w

-- | Resonance value: the polynomial evaluated at φ,
-- P(φ) = Σ e_i * φ^(i-1), reduced exactly.
phiFromCoefficients :: [Integer] -> PhiVal
phiFromCoefficients coeffs =
    foldl' addTerm phiZero (zip [0 :: Int ..] coeffs)
  where
    addTerm acc (i, e) = phiAdd acc (phiScale (qFromInteger e) (phiPower i))

-- ── Canonical Resonance encoding ────────────────────────────

-- | Render a QPair canonically as "num/den".
showQPair :: QPair -> String
showQPair q = show (qpNum q) ++ "/" ++ show (qpDen q)

-- | Canonical encoding:
-- "R:<word>:<aNum>/<aDen>:<bNum>/<bDen>:approx=<dec>".
resEncode :: ResonanceWord -> PhiVal -> String
resEncode w (PhiVal a b) =
    "R:"
        ++ show (wordBits w)
        ++ ":"
        ++ showQPair a
        ++ ":"
        ++ showQPair b
        ++ ":approx="
        ++ show (phiApprox (PhiVal a b))

-- | Parse a strict QPair: "num/den" with num a strict
-- integer literal, den a strict decimal literal, and the
-- pair already in canonical reduced form (den > 0,
-- gcd(|num|, den) = 1). A non-canonical encoding (e.g.
-- "4/2") is rejected: mkQPair normalizes it, so the
-- normalized pair differs from the literal pair.
parseQPairStrict :: String -> Either String QPair
parseQPairStrict s =
    case splitOn '/' s of
      [numStr, denStr]
        | isIntegerText numStr && isDecimalText denStr ->
            case (reads numStr, reads denStr) of
              ([(n, "")], [(d, "")]) ->
                  if d <= (0 :: Integer)
                    then Left "parseQPairStrict: denominator is not positive"
                    else
                      let q = mkQPair n d
                       in if qpNum q == n && qpDen q == d
                            then Right q
                            else
                              Left
                                  "parseQPairStrict: rational is not in canonical reduced form"
              _ -> Left "parseQPairStrict: bad rational literal"
      _ -> Left "parseQPairStrict: expected num/den"

-- | Parse the approx field: "approx=<decimal>", whole
-- string consumed.
parseApprox :: String -> Either String Double
parseApprox s =
    case splitOn '=' s of
      ["approx", decStr]
        | not (null decStr) ->
            case reads decStr of
              [(v, "")] -> Right v
              _ -> Left "parseApprox: bad decimal literal"
      _ -> Left "parseApprox: expected approx=<decimal>"

-- | Decode a canonical Resonance payload. The approx
-- field must agree with the exact value within 1e-9;
-- a mismatch is a tampered/non-canonical encoding.
resDecode :: String -> Either String (ResonanceWord, PhiVal)
resDecode payload =
    case splitOn ':' payload of
      ["R", wordStr, aStr, bStr, approxStr] ->
          if not (isDecimalText wordStr)
            then Left "resDecode: word is not a canonical decimal"
            else case reads wordStr of
                   [(w, "")] ->
                       -- Explicit range checks before packWord:
                       -- packWord's preconditions (class in
                       -- 0..95, payload < 2^57) must be
                       -- established by a runtime check Liquid
                       -- can see; packWord itself rejects the
                       -- same values, so the rejection behavior
                       -- is unchanged (same error strings).
                       let cls = fromIntegral (w .&. 0x7F)
                           pay = w `shiftR` 7
                        in if cls < 0 || cls >= 96
                             then Left "packWord: class must be in 0..95"
                             else if pay >= maxPayload
                               then Left "packWord: payload must fit in 57 bits"
                               else case packWord cls pay of
                                 Left err -> Left err
                                 Right word ->
                                     case parseQPairStrict aStr of
                                       Left err -> Left err
                                       Right a ->
                                           case parseQPairStrict bStr of
                                             Left err -> Left err
                                             Right b ->
                                                 case parseApprox approxStr of
                                                   Left err -> Left err
                                                   Right approx ->
                                                       let v = PhiVal a b
                                                        in if abs (approx - phiApprox v) < 1e-9
                                                             then Right (word, v)
                                                             else
                                                               Left
                                                                   "resDecode: approx field does not match the exact value"
                   _ -> Left "resDecode: word is not a Word64 literal"
      _ -> Left "resDecode: expected R:<word>:<a>:<b>:approx=<decimal>"

-- ── The S3 stage function ───────────────────────────────────

-- | Pure payload transform: Polynomial payload ->
-- Resonance payload (canonical encoding above).
resonancePayload :: String -> Either StageError String
resonancePayload input = do
    coeffs <- parsePolynomial input
    word <- wordFromCoefficients coeffs
    let val = phiFromCoefficients coeffs
    Right (resEncode word val)

-- | S3: Polynomial -> Resonance. See the module header
-- note on unsafeTestArtifact: the payload, mapping and
-- failure paths are the real implementation; the
-- integration step must move this function into
-- OmegaCompiler (replacing the StageUnimplemented S3
-- stub) so the stage runs under the compiler authority.
resonanceStage :: Artifact 'Polynomial -> Either StageError (Artifact 'Resonance)
resonanceStage art =
    case resonancePayload (artifactPayload art) of
      Left err -> Left err
      Right payload -> Right (unsafeTestArtifact payload)
