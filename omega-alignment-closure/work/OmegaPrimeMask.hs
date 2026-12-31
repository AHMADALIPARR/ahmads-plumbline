{-# LANGUAGE DataKinds #-}
-- | S4 sovereign-prime-mask: native base-only Haskell port.
--
-- SOURCE (read only, plain text; NOT executed -- no cargo/rustc
-- on the host):
--   sovereign-utqc/repo/sovereign-utqc/crates/sovereign-prime-mask/src/lib.rs
--   (108 lines, pinned head 1071e10357339c28f8443c98d6c456a7d1715812)
--   crate: 64-bit prime mask for prime-gated indexing.
--
-- WHAT THE RUST CRATE ACTUALLY IS (audit):
--   * P_64: the first 64 primes (2..311).
--   * PrimeMask(u64): bit k set iff the k-th prime in P_64 is
--     "attached". It is a SET-MEMBERSHIP bitmask, not a cipher.
--   * Operations: EMPTY (0), FULL (u64::MAX), and/or/xor/not,
--     is_prime_set/set/clear (by index k), count_ones,
--     prime_value(k), product (product of the set primes),
--     to_u64.
--   * Tests: exactly ONE #[test] block -- a proptest property
--     test_and_or_xor: for random a, b: a & b | a & ~b == a.
--     There are NO fixed test vectors, NO value-masking
--     operation, NO key, and NO unmasking operation in the
--     Rust crate. The Rust fixtures were NOT RUN (no toolchain).
--     All differential checks below compare against expected
--     values read from the Rust source.
--
-- PORT-DEFINED EXTENSION (labelled, not Rust-defined):
--   The Rust crate has no operation that masks a VALUE. The
--   stage needs one, so this module defines it: masking a
--   value is XOR with the mask word (maskValue), and unmasking
--   is the same XOR (xor is an involution). This is the
--   standard use of the crate's xor operation applied to a
--   value; it is NOT claimed to be a Rust-defined operation.
--
-- SECURITY PROPERTY AND LIMITS (do not overclaim):
--   * What the mask provides: a deterministic, reversible
--     (with the same mask) obfuscation of the masked integers
--     by XOR. Knowing the mask (or the prime set it encodes)
--     recovers the value exactly; the mask is carried IN THE
--     PAYLOAD (prime list + mask bits), so anyone holding the
--     payload can unmask it. The mask hides nothing from a
--     holder of the payload.
--   * What it does NOT provide: it is NOT encryption. There
--     is no secret key, no randomness, no authentication, and
--     no confidentiality against anyone who sees the payload.
--     XOR with a fixed known mask is trivially reversible, and
--     masking two values with the same mask leaks their XOR.
--     The stage's purpose is prime-gated INDEXING (which
--     primes are attached to a resonance value), exactly as
--     the Rust crate's docstring says -- not secrecy.
--   * The seal (SHA-256 via OmegaSeal) provides integrity of
--     the sealed record, not confidentiality of the payload.
--
-- DOCUMENTED CORRECTIONS to defective Rust semantics
-- (governance-port evidence SS2, C1-C14, read first; the
-- prime-mask crate has no analogue of C1-C14, but it has its
-- own silent-failure defects, corrected here and labelled):
--   * C-PM1: Rust set/clear silently return self for k >= 64.
--     Port: setPrime/clearPrime return Maybe (Nothing out of
--     range) -- a silent no-op becomes an explicit failure.
--   * C-PM2: Rust prime_value returns 0 for k >= 64. 0 is not
--     a prime; the sentinel is indistinguishable from a value.
--     Port: primeValue returns Maybe Integer (Nothing out of
--     range).
--   * C-PM3: Rust product uses wrapping_mul on u128. The
--     product of the first 64 primes vastly exceeds 2^128, so
--     it wraps silently and the result is not the product.
--     Port: maskProduct uses exact unbounded Integer -- no
--     wrapping, the result IS the product.
--   * C-PM0: Rust has no value masking/unmasking at all; the
--     task brief's "masking a value with a prime-derived mask"
--     is a port-defined extension (see above), not a Rust op.
--
-- STAGE MASK (deterministic, fixed): the S4 stage mask is
-- the PrimeMask with bits set for every prime < 100, i.e.
-- indices k = 0..24 (primes 2..97). Mask word = 2^25 - 1
-- = 33554431. The rule (primes < 100) is fixed and stated
-- here so S5 can unmask without any out-of-band key: the
-- mask and its prime list travel in the payload.
--
-- INPUT ENCODING (S3 resonance, as documented in the S3
-- brief): "R:<a_num>/<a_den>:<b_num>/<b_den>" where a and b
-- are exact Rationals (a_num, b_num signed Integers;
-- a_den, b_den positive Integers). The input is decoded to
-- normalized Rationals; a malformed payload is Left
-- StageFailed. If the actual S3 encoding differs when
-- integration happens, the integration adapts this decoder;
-- the exact format accepted is the one documented here.
--
-- OUTPUT ENCODING (canonical, defined here for S5):
--   "PM:<maskBits>:<primeCSV>:<ma_num>/<a_den>:<mb_num>/<b_den>"
--   maskBits = decimal mask word (0 <= m < 2^64)
--   primeCSV = comma-separated primes set in the mask, in
--     increasing index order (e.g. "2,3,5,...,97")
--   ma_num   = a_num XOR maskBits (raw masked numerator;
--     carried RAW, not normalized, so unmasking is exact --
--     see maskResonance note below)
--   a_den, b_den = the original (positive) denominators,
--     carried unchanged: denominators are scale, not value,
--     and masking them could produce 0 or a negative
--     denominator, which is not a valid Rational.
-- maskDecode validates: "PM:" prefix, four colon fields,
-- mask range, primeCSV EXACTLY equal to the primes of the
-- set bits (a mismatched list is rejected), denominators > 0.
-- maskEncode/maskDecode round-trip exactly.
--
-- RECURSION: this module defines NO directly-recursive
-- top-level function (all iteration is via foldl'/map/
-- filter/list comprehensions over the fixed 64-element
-- table). See the recursion audit in the evidence/driver.
--
-- Base only. No new dependencies.
module OmegaPrimeMask
  ( PrimeMask (..)
  , p64
  , emptyMask
  , fullMask
  , maskBits
  , maskAnd
  , maskOr
  , maskXor
  , maskNot
  , isPrimeSet
  , setPrime
  , clearPrime
  , countOnes
  , primeValue
  , maskProduct
  , maskValue
  , unmaskValue
  , maskWithPrime
  , unmaskWithPrime
  , stageMask
  , stagePrimeList
  , MaskedResonance (..)
  , maskResonance
  , unmaskResonance
  , maskEncode
  , maskDecode
  , decodeResonance
  , primeMaskStage
  , primeMaskSeal
  , emptyMaskValue
  , fullMaskValue
  ) where

import Data.Bits (bit, popCount, testBit, xor, (.&.), (.|.))
import Data.List (foldl', intercalate)
import Data.Ratio (denominator, numerator, (%))
import qualified OmegaCompiler as OC
import OmegaSeal (StageSeal, genesisSeal, sealStage, verifySeal)

-- ── The Rust P_64 table, verbatim ───────────────────────────

-- | The first 64 primes, exactly as P_64 in the Rust crate
-- (2..311, in order). The table is data, not computed: the
-- crate hard-codes it, and so does this port. The Liquid
-- refinement states its length (64), which the list-index
-- checks below need: Liquid cannot otherwise prove
-- k < len p64 for the guarded primeValue index.
{-@ p64 :: {v:[Integer] | len v == 64} @-}
p64 :: [Integer]
p64 =
    [ 2, 3, 5, 7, 11, 13, 17, 19, 23, 29
    , 31, 37, 41, 43, 47, 53, 59, 61, 67, 71
    , 73, 79, 83, 89, 97, 101, 103, 107, 109, 113
    , 127, 131, 137, 139, 149, 151, 157, 163, 167, 173
    , 179, 181, 191, 193, 197, 199, 211, 223, 227, 229
    , 233, 239, 241, 251, 257, 263, 269, 271, 277, 281
    , 283, 293, 307, 311
    ]

-- | 2^64 - 1, the FULL mask word.
fullWord :: Integer
fullWord = 18446744073709551615

-- ── The mask type ───────────────────────────────────────────

-- | A 64-bit prime mask. The Integer is invariantly in
-- [0, 2^64). The constructor is exported (unlike Artifact):
-- any Integer in range is a valid mask -- the Rust crate
-- likewise accepts any u64 -- so there is no invariant to
-- protect by hiding it. Out-of-range values are never
-- constructed: every constructor below masks to 64 bits.
-- (Closure item 7: a {-@ measure maskBits @-} was tried
-- and REVERTED -- Liquid 0.8.10.7 rejects it at
-- elaboration ("Bad Measure Specification", unbound
-- symbol), and refined emptyMask/fullMask types naming
-- maskBits fail the same way. The projection stays
-- uninterpreted for Liquid; see the refinements comment
-- at the end of this module.)
newtype PrimeMask = PrimeMask Integer deriving (Show, Eq)

-- | The mask word. Rust: to_u64.
maskBits :: PrimeMask -> Integer
maskBits (PrimeMask m) = m

-- | Empty mask. Rust: EMPTY = 0.
emptyMask :: PrimeMask
emptyMask = PrimeMask 0

-- | Full mask. Rust: FULL = u64::MAX.
fullMask :: PrimeMask
fullMask = PrimeMask fullWord

-- | Bitwise AND. Rust: and.
maskAnd :: PrimeMask -> PrimeMask -> PrimeMask
maskAnd (PrimeMask a) (PrimeMask b) = PrimeMask (a .&. b)

-- | Bitwise OR. Rust: or.
maskOr :: PrimeMask -> PrimeMask -> PrimeMask
maskOr (PrimeMask a) (PrimeMask b) = PrimeMask (a .|. b)

-- | Bitwise XOR. Rust: xor.
maskXor :: PrimeMask -> PrimeMask -> PrimeMask
maskXor (PrimeMask a) (PrimeMask b) = PrimeMask (a `xor` b)

-- | Bitwise NOT within 64 bits. Rust: not (!u64, already
-- 64-bit). The complement is masked to 64 bits so the
-- result stays in [0, 2^64).
maskNot :: PrimeMask -> PrimeMask
maskNot (PrimeMask a) = PrimeMask (fullWord `xor` a)

-- | Is bit k set? Rust: is_prime_set. Rust parity for
-- k >= 64 (or k < 0): False. Documented, not corrected:
-- the Boolean answer "not set" is the correct answer for
-- an out-of-range index, and callers that need an error
-- use setPrime/clearPrime/primeValue (Maybe).
isPrimeSet :: PrimeMask -> Int -> Bool
isPrimeSet (PrimeMask m) k
    | k < 0 || k >= 64 = False
    | otherwise = testBit m k

-- | Set bit k. CORRECTION C-PM1: Rust silently returns
-- self for k >= 64; this port returns Nothing.
setPrime :: Int -> PrimeMask -> Maybe PrimeMask
setPrime k (PrimeMask m)
    | k < 0 || k >= 64 = Nothing
    | otherwise = Just (PrimeMask (m .|. bit k))

-- | Clear bit k. CORRECTION C-PM1: Rust silently returns
-- self for k >= 64; this port returns Nothing.
clearPrime :: Int -> PrimeMask -> Maybe PrimeMask
clearPrime k (PrimeMask m)
    | k < 0 || k >= 64 = Nothing
    | otherwise = Just (PrimeMask (m .&. (fullWord `xor` bit k)))

-- | Count set bits. Rust: count_ones.
countOnes :: PrimeMask -> Int
countOnes (PrimeMask m) = popCount m

-- | The k-th prime value. CORRECTION C-PM2: Rust returns 0
-- for k >= 64 (0 is not a prime); this port returns Nothing.
primeValue :: Int -> Maybe Integer
primeValue k
    | k < 0 || k >= 64 = Nothing
    | otherwise = Just (p64 !! k)

-- | Product of the set primes. CORRECTION C-PM3: Rust uses
-- wrapping_mul on u128, which silently wraps (the product
-- of the first 64 primes far exceeds 2^128). This port
-- uses exact unbounded Integer: the result IS the product.
-- Implemented by zipping the index range with the table
-- (no (!!) on a computed index: Liquid cannot prove the
-- fold index in range for [0..63]).
maskProduct :: PrimeMask -> Integer
maskProduct mask =
    foldl' step 1 (zip [0 .. 63] p64)
  where
    step acc (k, p)
        | isPrimeSet mask k = acc * p
        | otherwise = acc

-- ── Port-defined value masking (C-PM0) ─────────────────────

-- | Mask a value with the mask word: XOR. PORT-DEFINED
-- (the Rust crate has no value-masking operation). XOR is
-- an involution: unmaskValue m (maskValue m x) == x for
-- every Integer x. This is obfuscation, NOT encryption
-- (see the module header: no secret, no randomness, the
-- mask travels in the payload).
maskValue :: PrimeMask -> Integer -> Integer
maskValue (PrimeMask m) x = x `xor` m

-- | Unmask a value: the same XOR. maskValue and
-- unmaskValue are the same function; the two names exist
-- so call sites state their intent.
unmaskValue :: PrimeMask -> Integer -> Integer
unmaskValue = maskValue

-- | Mask a value with a single prime as the key: the value
-- XOR the prime. The prime MUST be a member of p64;
-- otherwise Nothing (an arbitrary integer is not a
-- prime-gated key). Unmasking with a different prime does
-- NOT recover the original (x xor p xor q == x only when
-- p == q).
maskWithPrime :: Integer -> Integer -> Maybe Integer
maskWithPrime prime x
    | prime `elem` p64 = Just (x `xor` prime)
    | otherwise = Nothing

-- | Unmask a value masked with a prime key: the same XOR.
-- Returns Nothing when the prime is not in p64.
unmaskWithPrime :: Integer -> Integer -> Maybe Integer
unmaskWithPrime = maskWithPrime

-- ── The S4 stage mask ───────────────────────────────────────

-- | The stage mask: bits set for every prime < 100, i.e.
-- indices k = 0..24 (primes 2..97). Mask word = 2^25 - 1
-- = 33554431. Fixed and documented so S5 can unmask from
-- the payload alone; no out-of-band key exists.
stageMask :: PrimeMask
stageMask = PrimeMask (foldl' step 0 [0 .. 24])
  where
    step acc k = acc .|. bit k

-- | The primes set in the stage mask, in index order.
stagePrimeList :: [Integer]
stagePrimeList = [p | (k, p) <- zip ([0 ..] :: [Int]) p64, k < 25]

-- ── Masked resonance ────────────────────────────────────────

-- | A masked resonance value. The masked numerators are
-- carried RAW (not normalized): masking replaces the
-- numerator n by n XOR mask, and the masked Rational
-- (n XOR mask) % d would normalize (dividing by
-- gcd(n XOR mask, d)), losing the exact masked numerator
-- and breaking unmasking. Carrying the raw integers makes
-- unmasking exact. Denominators are carried unchanged
-- (positive, as decoded).
data MaskedResonance = MaskedResonance
    { mrMask :: PrimeMask
    , mrANum :: Integer
    , mrADen :: Integer
    , mrBNum :: Integer
    , mrBDen :: Integer
    } deriving (Show, Eq)

-- | Mask a resonance pair (a, b) with a mask: each
-- numerator is XORed with the mask word; denominators are
-- unchanged. The input Rationals are normalized (as
-- decoded); the output carries raw masked numerators.
maskResonance :: PrimeMask -> (Rational, Rational) -> MaskedResonance
maskResonance mask (a, b) =
    MaskedResonance
        { mrMask = mask
        , mrANum = maskValue mask (numerator a)
        , mrADen = denominator a
        , mrBNum = maskValue mask (numerator b)
        , mrBDen = denominator b
        }

-- | Unmask a masked resonance: XOR each masked numerator
-- with the mask word and rebuild the Rationals. Nothing
-- when a denominator is not positive (a malformed masked
-- record -- maskDecode already rejects those, so this is
-- defence in depth).
unmaskResonance :: MaskedResonance -> Maybe (Rational, Rational)
unmaskResonance mr
    | mrADen mr <= 0 || mrBDen mr <= 0 = Nothing
    | otherwise =
        Just
            ( unmaskValue (mrMask mr) (mrANum mr) % mrADen mr
            , unmaskValue (mrMask mr) (mrBNum mr) % mrBDen mr
            )

-- ── Canonical encodings ─────────────────────────────────────

-- | Split a string on a separator (fold-based; no
-- top-level recursion).
splitOn :: Char -> String -> [String]
splitOn sep input =
    foldr step [""] input
  where
    step c acc@(first : rest)
        | c == sep = "" : acc
        | otherwise = (c : first) : rest
    step _ [] = [""]

-- | Parse a decimal Integer, consuming the whole string.
-- A leading '-' is accepted; anything else is rejected.
parseInteger :: String -> Maybe Integer
parseInteger s =
    case reads s of
      [(n, "")] -> Just n
      _ -> Nothing

-- | Parse a "num/den" Rational component. The denominator
-- must be positive; the numerator may be any Integer.
-- The Rational is normalized by (%): 2/4 decodes to 1/2.
parseRationalPart :: String -> Maybe Rational
parseRationalPart part =
    case splitOn '/' part of
      [numS, denS] ->
        case (parseInteger numS, parseInteger denS) of
          (Just n, Just d)
            | d > 0 -> Just (n % d)
            | otherwise -> Nothing
          _ -> Nothing
      _ -> Nothing

-- | Decode the S3 resonance encoding
-- "R:<a_num>/<a_den>:<b_num>/<b_den>".
decodeResonance :: String -> Maybe (Rational, Rational)
decodeResonance payload =
    case splitOn ':' payload of
      ["R", aPart, bPart] ->
        case (parseRationalPart aPart, parseRationalPart bPart) of
          (Just a, Just b) -> Just (a, b)
          _ -> Nothing
      _ -> Nothing

-- | The prime list of a mask, in increasing index order,
-- as a comma-separated string (the primeCSV field).
-- Implemented by zipping the index range with the table
-- (no (!!) on a computed index: Liquid cannot prove the
-- comprehension index in range for [0..63]).
primeCSV :: PrimeMask -> String
primeCSV mask =
    intercalate "," (map show [p | (k, p) <- zip [0 .. 63] p64, isPrimeSet mask k])

-- | Canonical PrimeMask payload encoding:
-- "PM:<maskBits>:<primeCSV>:<ma_num>/<a_den>:<mb_num>/<b_den>".
maskEncode :: MaskedResonance -> String
maskEncode mr =
    "PM:"
        ++ show (maskBits (mrMask mr))
        ++ ":"
        ++ primeCSV (mrMask mr)
        ++ ":"
        ++ show (mrANum mr)
        ++ "/"
        ++ show (mrADen mr)
        ++ ":"
        ++ show (mrBNum mr)
        ++ "/"
        ++ show (mrBDen mr)

-- | Decode a PrimeMask payload. Validates: "PM:" prefix
-- (four colon fields), mask word in [0, 2^64), primeCSV
-- EXACTLY equal to the primes of the set bits (a list that
-- does not match the bits is rejected), denominators > 0.
-- A mismatched prime list, an out-of-range mask, or a
-- non-positive denominator is Nothing, not a silent fix.
maskDecode :: String -> Maybe MaskedResonance
maskDecode payload =
    case splitOn ':' payload of
      ["PM", maskS, csv, aPart, bPart] ->
        case parseInteger maskS of
          Just m
            | m >= 0 && m < 2 ^ (64 :: Int) ->
                let mask = PrimeMask m
                 in if primeCSV mask /= csv
                      then Nothing
                      else case (splitOn '/' aPart, splitOn '/' bPart) of
                        ([aNumS, aDenS], [bNumS, bDenS]) ->
                          case
                            ( parseInteger aNumS
                            , parseInteger aDenS
                            , parseInteger bNumS
                            , parseInteger bDenS
                            ) of
                            (Just aNum, Just aDen, Just bNum, Just bDen)
                              | aDen > 0 && bDen > 0 ->
                                  Just
                                    (MaskedResonance mask aNum aDen bNum bDen)
                              | otherwise -> Nothing
                            _ -> Nothing
                        _ -> Nothing
            | otherwise -> Nothing
          _ -> Nothing
      _ -> Nothing

-- ── The S4 stage function ───────────────────────────────────

-- | S4: Resonance -> PrimeMask.
--
-- NOTE ON CONSTRUCTION: OmegaCompiler keeps the Artifact
-- constructor private and exports no PrimeMask smart
-- constructor, so this stage builds its output with
-- unsafeTestArtifact -- the TEST-ONLY escape hatch the
-- Omega driver itself uses in isolation. That is stated
-- here, not hidden: the artifact carries no pipeline
-- evidence beyond this stage having run, and the
-- integration that wires S4 into OmegaCompiler must
-- replace unsafeTestArtifact with the real MkArtifact
-- construction inside OmegaCompiler. A malformed payload
-- is Left StageFailed (never a mock success).
primeMaskStage :: OC.Artifact 'OC.Resonance -> Either OC.StageError (OC.Artifact 'OC.PrimeMask)
primeMaskStage art =
    case decodeResonance (OC.artifactPayload art) of
      Nothing ->
        Left
            (OC.StageFailed
                "primeMaskStage: malformed Resonance payload (expected R:<a_num>/<a_den>:<b_num>/<b_den>)")
      Just pair ->
        Right
            (OC.unsafeTestArtifact
                (maskEncode (maskResonance stageMask pair)))

-- ── Sealing ─────────────────────────────────────────────────

-- | The native world image digest bound into S4 seals: the
-- SHA-256 of the saved Poplog world image
-- (poplog/world/world.img), as recorded in
-- poplog/world/world.img.sha256 and in OmegaCompiler
-- (omegaWorldDigest, not exported -- copied here with its
-- provenance stated). A hash alone cannot restore the
-- world; it binds the seal to that image.
s4WorldDigest :: String
s4WorldDigest =
    "c3e78ce0205adc2dbdcf715d16d8c0d60ace6232035403c14fea9636d5607834"

-- | Seal an S4 stage output: stage id 4, genesis previous
-- seal (the pipeline's earlier stages are unimplemented
-- and produce no seal, so the chain starts at genesis
-- here), evidence "primeMask:PASS", policy version 1, the
-- native world image digest. The seal is verified by
-- recomputation inside primeMaskSeal: a seal that does not
-- verify is never returned (the function returns Nothing).
-- The seal is integrity only: it does not make the payload
-- confidential (see the module header).
primeMaskSeal :: String -> Maybe StageSeal
primeMaskSeal payload =
    let sealed =
            sealStage 4 genesisSeal payload "primeMask:PASS" 1 s4WorldDigest
     in if verifySeal sealed then Just sealed else Nothing

-- ── Liquid refinements ──────────────────────────────────────
-- The two annotations below state the intended invariants
-- (empty mask word is 0; full mask word is 2^64 - 1). They are
-- TRUE definitionally and VERIFIED BY EXECUTION in the driver
-- (diff:empty-mask-bits-0, diff:full-mask-bits-2^64-1), but
-- Liquid CANNOT discharge them: it treats maskBits as an
-- uninterpreted function and does not unfold the newtype
-- projection (verified in isolation: the same two annotations
-- in a standalone file are LIQUID: UNSAFE, constraints 6, 7).
-- They are kept as stated invariants, NOT weakened to a
-- tautology to get SAFE, and NOT claimed as Liquid-verified.
-- The xor involution (unmask(mask(x)) == x) is likewise
-- verified by EXECUTION in the driver (round-trip checks over
-- concrete values, including negatives and large integers),
-- not by Liquid: Liquid treats xor as uninterpreted and
-- cannot prove the involution.
--
-- CLOSURE ITEM 7 (2026-12-30) -- exact re-verification.
-- The S4 evidence file's claim that the full-module run
-- fails with "7 constraints, ALL in the imported Sha256.hs"
-- does NOT reproduce: in the runs below, no Sha256.hs
-- constraint appears when checking this module (Liquid does
-- not re-check imported module bodies in this configuration).
-- Baseline re-run on the unmodified copy:
--   * with --no-termination: UNSAFE, exit 1, 5 mismatches,
--     ALL in this module (constraints 313, 331, 338, 339,
--     393: primeCSV/maskProduct/primeValue (!!) index bounds
--     plus the two annotations above).
--   * without --no-termination: UNSAFE, exit 1, 4 mismatches
--     (338, 339, 331, 393).
-- Fixes applied in this copy (no weakening, no suppression):
--   * p64 carries {-@ p64 :: {v:[Integer] | len v == 64} @-},
--     which discharges primeValue's (!!) bound (393).
--   * maskProduct and primeCSV iterate by zipping [0..63]
--     with p64 instead of indexing p64 !! k, discharging
--     the fold/comprehension index bounds (331, 313).
--   * emptyMaskValue/fullMaskValue are stated via a case on
--     the constructor (same value); the measure variant was
--     tried and REVERTED -- {-@ measure maskBits @-} fails
--     at elaboration in Liquid 0.8.10.7 ("Bad Measure
--     Specification", unbound symbol), and refined
--     emptyMask/fullMask types naming maskBits fail the
--     same way.
-- After the fixes: LIQUID: UNSAFE, exit 1, exactly 2
-- failing constraints (360, 366) -- the two annotations
-- above, Liquid's newtype-projection limitation. No other
-- constraint fails. Sha256.hs checked ALONE (module-only)
-- is independently UNSAFE, exit 1, 5 mismatches: constraint
-- 156 (totality error on the non-exhaustive [a0..h0v] = h
-- pattern in compress, lines 170-175) and constraints 228,
-- 231, 234, 237 (schedule's ws !! (i-2)/(i-7)/(i-15)/(i-16):
-- Liquid knows i > 0 but not i >= 16, so it cannot prove
-- the indices non-negative; go starts at i = 16 but that
-- invariant is not carried as a refinement). Fixing those
-- would mean editing the shared PUEIR common Sha256.hs
-- (used by the frozen OmegaSeal) or copying it here (a
-- duplicate implementation, forbidden): OUT OF SCOPE for
-- this closure, recorded as outstanding with the exact
-- failures above. The S4 module itself is otherwise clean:
-- its driver is 78/78, exit 0.

-- | The empty mask word is 0, definitionally. (Closure
-- item 7: stated via a case on the constructor; the case
-- form alone does NOT discharge the constraint -- Liquid
-- still relates the value to the uninterpreted emptyMask
-- constant. It is kept because it exposes the projection
-- instead of hiding it behind maskBits; the measure
-- variant that would discharge it fails at elaboration,
-- see above.)
{-@ emptyMaskValue :: {v:Integer | v == 0} @-}
emptyMaskValue :: Integer
emptyMaskValue = case emptyMask of PrimeMask m -> m

-- | The full mask word is 2^64 - 1, definitionally.
-- (Closure item 7: same constructor-case form as
-- emptyMaskValue; same remaining limitation, see above.)
{-@ fullMaskValue :: {v:Integer | v == 18446744073709551615} @-}
fullMaskValue :: Integer
fullMaskValue = case fullMask of PrimeMask m -> m
