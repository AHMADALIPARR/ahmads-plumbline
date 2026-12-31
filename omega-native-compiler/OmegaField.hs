{-# LANGUAGE DataKinds #-}
-- | S1 sovereign-field-simd — Goldilocks finite-field arithmetic,
-- base-only Haskell port of the SCALAR semantics.
--
-- SOURCE PROVENANCE (read as plain text, pinned head
-- 1071e10357339c28f8443c98d6c456a7d1715812):
--   sovereign-utqc/crates/sovereign-field-simd/src/lib.rs (274 lines)
--   sovereign-utqc/crates/utqc-goldilocks/src/lib.rs (190 lines)
-- No Rust file is copied, imported, loaded, or executed. No
-- cargo/rustc exists on this host; the Rust #[test] cases were
-- read, not executed (see the driver: every differential check
-- is labelled as a reference-authority comparison, not an
-- executed Rust test).
--
-- PRIME (confirmed identical in BOTH Rust files):
--   p = 2^64 - 2^32 + 1 = 18446744069414584321
--   sovereign-field-simd: SimdGoldilocks::P = 18_446_744_069_414_584_321
--   utqc-goldilocks:      Goldilocks::P      = 18_446_744_069_414_584_321
--
-- SCALAR vs SIMD (stated openly, do not overclaim):
--   This module ports and verifies the SCALAR field arithmetic
--   only. SIMD_EXECUTION=NOT_RUN. GHC 8.10.7 on x86_64 does not
--   auto-vectorize this Integer arithmetic into SIMD, and this
--   module claims no SIMD performance. The Rust crate's own
--   "SIMD" paths are scalar u128 arithmetic in disguise (see
--   DEFECTS below): batch_mul_sse2 processes 2 elements at a
--   time and batch_mul_avx2 processes 4 at a time, both with
--   plain (u128 * u128) % p — no SSE2/AVX2 intrinsics — and
--   batch_mul dispatches only to the SSE2 path (the AVX2 path
--   is dead unless batch_mul_avx2_path is called directly).
--   None of those paths was executed here.
--
-- DEFECTS FOUND IN THE RUST FIELD SEMANTICS (corrected, not
-- silently ported):
--   D1. from_canonical is UNCHECKED (sovereign-field-simd):
--       SimdGoldilocks::from_canonical(val) stores val
--       without any range check, so a value >= p can enter
--       the type and break every later operation's invariant
--       (e.g. utqc-goldilocks add assumes inputs < p and
--       subtracts p at most once). CORRECTED: this module
--       exposes NO unchecked constructor. fieldElem always
--       canonicalizes (mod p); fieldListDecode and
--       fieldFromDecimal REJECT out-of-range values.
--   D2. "SIMD" batch paths are scalar (see above), and
--       batch_mul panics (assert_eq!) on length mismatch.
--       CORRECTED: no batch function is claimed as SIMD, and
--       the driver checks batch consistency with plain
--       elementwise fieldMul; a length mismatch is a value-
--       level failure, never a panic, wherever this module
--       reports one (fieldDiv/fieldInv return Maybe).
--   D3. pow takes u64 only; there is no negative-exponent
--       behaviour in Rust. CORRECTED (documented choice):
--       fieldPow with a negative exponent uses fieldInv
--       then pow; fieldPow 0 with a negative exponent is
--       fieldZero (the inverse does not exist; the fallback
--       is documented here, not hidden).
--   Governance evidence (SOVEREIGN-UTQC-governance-port
--   §2, 14 corrections C1..C14) was read first. None of C1..
--   C14 concerns field arithmetic directly (they concern
--   worm seals, votes, linear wires, BDD, covenant, depth,
--   decorative HMAC). Two are adjacent and are honoured:
--   C9 (never swallow a typed error into an unrelated one)
--   — fieldInv/fieldDiv return Maybe, never a wrong value;
--   C14 (never verify decoratively) — the driver verifies
--   seals by recomputation (OmegaSeal.verifySeal), never by
--   length or by assertion alone.
--
-- CANONICAL PAYLOAD ENCODING (field-element LIST):
--   "F:<n>:<e1>,<e2>,...,<en>"
--   where each ei is the decimal canonical representative in
--   [0,p) and n is the count. Decode validates: the count
--   must match the number of elements and every element must
--   be a decimal in [0,p); anything else is Nothing.
--
-- RAW INPUT FORMATS accepted by fieldStage (the Raw payload
-- is a String):
--   (a) "F:<n>:<e1>,...,<en>" — field elements; each ei is a
--       non-negative decimal, canonicalized mod p (so an
--       element >= p is reduced, not rejected).
--   (b) "D:<n>:<d1>,...,<dn>" — raw integers; each di is a
--       decimal optionally prefixed with '-', canonicalized
--       mod p (so negatives and values >= p are reduced).
--   The empty list is "F:0:" / "D:0:" (empty element part).
--   Any other format (wrong prefix, count mismatch, a
--   non-decimal element, a negative element under "F:", a
--   missing ':' separator) returns Left StageFailed — never
--   a mock success. The Field output payload is always the
--   field-list encoding "F:<n>:...".
--
-- RECURSION (this module only): one directly-recursive
-- top-level function, powGo (binary square-and-multiply).
-- Everything else is written with base library combinators
-- (map, foldl', words); those combinators are themselves
-- recursive inside base, so TRANSITIVE_RECURSION holds via
-- base (see the driver report). No other function in this
-- module recurses directly.
--
-- Base only. No new dependencies.
module OmegaField
  ( FieldElem (..)
  , fieldModulus
  , fieldElem
  , unFieldElem
  , fieldZero
  , fieldOne
  , fieldAdd
  , fieldSub
  , fieldMul
  , fieldNeg
  , fieldInv
  , fieldPow
  , fieldDiv
  , fieldToDecimal
  , fieldFromDecimal
  , fieldListEncode
  , fieldListDecode
  , fieldStage
  ) where

import Data.Char (isDigit)
import Data.List (foldl', intercalate)
import OmegaCompiler (Artifact, Phase (..), StageError (..), artifactPayload, unsafeTestArtifact)

-- ── The field ───────────────────────────────────────────────

-- | The Goldilocks prime p = 2^64 - 2^32 + 1.
fieldModulus :: Integer
fieldModulus = 18446744069414584321

-- | A Goldilocks field element: the canonical representative
-- in [0,p). The constructor is exported (the S2 worker needs
-- to pattern-match), but the invariant is maintained by
-- construction: every smart path goes through fieldElem.
-- Direct use of the constructor with a value outside [0,p)
-- would break the invariant; fieldListDecode and
-- fieldFromDecimal never do that (they validate first).
-- Liquid refinement (see below) states the invariant.
newtype FieldElem = FieldElem Integer
    deriving (Eq, Show)

-- | Canonicalize mod p. Handles negatives (Haskell `mod`
-- yields a non-negative result for a positive modulus) and
-- values >= p.
fieldElem :: Integer -> FieldElem
fieldElem n = FieldElem (n `mod` fieldModulus)

-- | The canonical representative in [0,p).
unFieldElem :: FieldElem -> Integer
unFieldElem (FieldElem n) = n

-- | Zero.
fieldZero :: FieldElem
fieldZero = FieldElem 0

-- | One.
fieldOne :: FieldElem
fieldOne = FieldElem 1

-- | Addition mod p.
fieldAdd :: FieldElem -> FieldElem -> FieldElem
fieldAdd (FieldElem a) (FieldElem b) =
    fieldElem (a + b)

-- | Subtraction mod p.
fieldSub :: FieldElem -> FieldElem -> FieldElem
fieldSub (FieldElem a) (FieldElem b) =
    fieldElem (a - b)

-- | Multiplication mod p.
fieldMul :: FieldElem -> FieldElem -> FieldElem
fieldMul (FieldElem a) (FieldElem b) =
    fieldElem (a * b)

-- | Negation mod p. neg 0 = 0; otherwise p - a.
fieldNeg :: FieldElem -> FieldElem
fieldNeg (FieldElem a)
    | a == 0 = FieldElem 0
    | otherwise = FieldElem (fieldModulus - a)

-- | Binary square-and-multiply. Directly recursive (the
-- module's single directly-recursive function). The exponent
-- must be non-negative; callers enforce that. The Liquid
-- metric / [e] states the exponent strictly decreases
-- (e `div` 2 < e for e > 0).
{-@ powGo :: FieldElem -> e:{v:Integer | v >= 0} -> FieldElem / [e] @-}
powGo :: FieldElem -> Integer -> FieldElem
powGo _ 0 = fieldOne
powGo base e
    | even e = powGo (fieldMul base base) (e `div` 2)
    | otherwise = fieldMul base (powGo (fieldMul base base) (e `div` 2))

-- | Fermat inverse core: a^(p-2) mod p for a /= 0, Nothing
-- for 0. Calls powGo directly (never fieldPow), so there is
-- no mutual recursion between fieldInv and fieldPow.
invCore :: FieldElem -> Maybe FieldElem
invCore a@(FieldElem n)
    | n == 0 = Nothing
    | otherwise = Just (powGo a (fieldModulus - 2))

-- | Power. Non-negative exponent: square-and-multiply
-- (Rust pow, same algorithm, u64 exponent there).
-- Negative exponent: use the inverse, then pow
-- (fieldPow a (-n) = (inv a)^n). fieldPow 0 with a
-- negative exponent is fieldZero: the inverse does not
-- exist, and the fallback is documented here (see D3).
-- fieldPow a 0 = 1, including fieldPow 0 0 = 1 (as in Rust,
-- where the loop never runs and the initial result 1 is
-- returned).
fieldPow :: FieldElem -> Integer -> FieldElem
fieldPow base e
    | e >= 0 = powGo base e
    | otherwise =
        case invCore base of
          Nothing -> fieldZero
          Just invBase -> powGo invBase (negate e)

-- | Multiplicative inverse by Fermat's little theorem,
-- a^(p-2) mod p. Nothing on 0, mirroring Rust's
-- Err DivisionByZero (both crates return that error on 0).
-- Total: it accepts every FieldElem (including 0); the
-- Nothing case IS the zero handling, not a precondition.
fieldInv :: FieldElem -> Maybe FieldElem
fieldInv = invCore

-- | Division via the inverse. Nothing when the divisor is 0
-- (Rust: div propagates inv's DivisionByZero error).
fieldDiv :: FieldElem -> FieldElem -> Maybe FieldElem
fieldDiv a b = fmap (fieldMul a) (fieldInv b)

-- ── Decimal conversion ──────────────────────────────────────

-- | Decimal rendering of the canonical representative.
fieldToDecimal :: FieldElem -> String
fieldToDecimal = show . unFieldElem

-- | Parse a decimal string. Nothing unless the string is a
-- non-empty run of decimal digits (leading zeroes allowed)
-- whose value lies in [0,p). In particular "p" itself,
-- negatives ("-1"), the empty string, and non-digits are
-- all Nothing.
fieldFromDecimal :: String -> Maybe FieldElem
fieldFromDecimal s
    | null s = Nothing
    | not (all isDigit s) = Nothing
    | otherwise =
        let v = foldl' step 0 s
            step acc c = acc * 10 + toInteger (fromEnum c - fromEnum '0')
         in if v < fieldModulus then Just (FieldElem v) else Nothing

-- ── Canonical list encoding ─────────────────────────────────

-- | Encode a field-element list as "F:<n>:<e1>,...,<en>".
fieldListEncode :: [FieldElem] -> String
fieldListEncode elems =
    "F:" ++ show (length elems) ++ ":"
        ++ intercalate "," (map fieldToDecimal elems)

-- | Split a string on a separator character (via words
-- after mapping the separator to a space; no recursion).
splitOn :: Char -> String -> [String]
splitOn sep = words . map toSpace
  where
    toSpace c
        | c == sep = ' '
        | otherwise = c

-- | Parse a non-negative decimal strictly (digits only).
-- Used for the "F:" branch of the stage (elements are
-- already field elements) and for counts.
readNonNegDecimal :: String -> Maybe Integer
readNonNegDecimal s
    | null s = Nothing
    | not (all isDigit s) = Nothing
    | otherwise =
        Just
            (foldl' step 0 s)
  where
    step acc c = acc * 10 + toInteger (fromEnum c - fromEnum '0')

-- | Parse a decimal with an optional leading '-' (raw
-- integers for the "D:" branch).
readSignedDecimal :: String -> Maybe Integer
readSignedDecimal ('-' : rest) = fmap negate (readNonNegDecimal rest)
readSignedDecimal s = readNonNegDecimal s

-- | Decode "F:<n>:<e1>,...,<en>". Validates: the prefix is
-- "F:", the count matches the number of elements, and every
-- element is a decimal in [0,p). Anything else is Nothing.
-- In particular an element >= p is REJECTED here (contrast
-- fieldStage's "F:" branch, which canonicalizes); decode is
-- the strict canonical check, the stage input is the
-- canonicalizing ingest.
fieldListDecode :: String -> Maybe [FieldElem]
fieldListDecode s =
    case s of
      'F' : ':' : rest ->
        case break (== ':') rest of
          (countStr, ':' : elemsStr) ->
            case readNonNegDecimal countStr of
              Nothing -> Nothing
              Just count ->
                let parts =
                        if null elemsStr
                          then []
                          else splitOn ',' elemsStr
                    parsed = map fieldFromDecimal parts
                 in if toInteger (length parts) /= count
                      then Nothing
                      else sequence parsed
          _ -> Nothing
      _ -> Nothing

-- ── Stage S1: Raw -> Field ──────────────────────────────────

-- | Parse one branch of the Raw input. The tag is "F" or
-- "D"; the reader is readNonNegDecimal ("F:") or
-- readSignedDecimal ("D:"). Returns the canonicalized
-- element list, or a failure message.
parseStageInput :: Char -> (String -> Maybe Integer) -> String -> Either String [FieldElem]
parseStageInput tag reader rest =
    case break (== ':') rest of
      (countStr, ':' : elemsStr) ->
        case readNonNegDecimal countStr of
          Nothing -> Left ("fieldStage: bad count '" ++ countStr ++ "'")
          Just count ->
            let parts =
                    if null elemsStr
                      then []
                      else splitOn ',' elemsStr
                parsed = map reader parts
             in if toInteger (length parts) /= count
                  then
                    Left
                        ("fieldStage: count mismatch: declared "
                            ++ show count
                            ++ " but found "
                            ++ show (length parts)
                            ++ " elements")
                  else case sequence parsed of
                         Nothing ->
                           Left
                               ("fieldStage: non-decimal element in input"
                                   ++ " (tag "
                                   ++ [tag]
                                   ++ ")")
                         Just vals -> Right (map fieldElem vals)
      _ -> Left "fieldStage: missing ':' separator after count"

-- | S1: Raw -> Field. Accepts the two Raw formats
-- documented in the module header:
--   (a) "F:<n>:..." — non-negative decimals, canonicalized
--       mod p;
--   (b) "D:<n>:..." — signed decimals, canonicalized mod p.
-- Any other format is Left (StageFailed ...). The Field
-- output payload is the field-list encoding.
--
-- NOTE on construction: Artifact constructors are private
-- to OmegaCompiler, so the Field artifact is built with
-- unsafeTestArtifact, the TEST-ONLY escape hatch. This
-- stage function therefore carries no pipeline evidence by
-- itself; the real integration must move this body into
-- OmegaCompiler.simdField (where MkArtifact is available)
-- or gain a smart constructor there. That limitation is
-- stated here, not hidden.
fieldStage :: Artifact 'Raw -> Either StageError (Artifact 'Field)
fieldStage art =
    case artifactPayload art of
      'F' : ':' : rest ->
        case parseStageInput 'F' readNonNegDecimal rest of
          Left err -> Left (StageFailed err)
          Right elems -> Right (unsafeTestArtifact (fieldListEncode elems))
      'D' : ':' : rest ->
        case parseStageInput 'D' readSignedDecimal rest of
          Left err -> Left (StageFailed err)
          Right elems -> Right (unsafeTestArtifact (fieldListEncode elems))
      _ ->
        Left
            (StageFailed
                "fieldStage: unrecognised Raw format (expected 'F:<n>:...' or 'D:<n>:...')")

-- ── Liquid refinements ──────────────────────────────────────
-- The key invariants: every FieldElem is canonical in
-- [0,p); fieldAdd/fieldMul/fieldNeg/fieldPow results are
-- canonical; fieldInv of a non-zero element is non-zero
-- (its product with the element is 1, hence it cannot be
-- 0). These are stated as Liquid annotations below. If
-- Liquid cannot verify a true invariant, it is recorded as
-- UNVERIFIED in the evidence, never weakened to get SAFE.

{-@ data FieldElem = FieldElem { unFieldElem :: {v:Integer | 0 <= v && v < 18446744069414584321} } @-}

{-@ fieldModulus :: {v:Integer | v = 18446744069414584321} @-}

{-@ fieldElem :: Integer -> FieldElem @-}

{-@ fieldAdd :: FieldElem -> FieldElem -> FieldElem @-}

{-@ fieldSub :: FieldElem -> FieldElem -> FieldElem @-}

{-@ fieldMul :: FieldElem -> FieldElem -> FieldElem @-}

{-@ fieldNeg :: FieldElem -> FieldElem @-}

{-@ fieldPow :: FieldElem -> Integer -> FieldElem @-}

-- | fieldInv is TOTAL (accepts 0, returning Nothing); the
-- earlier draft wrongly annotated it with a non-zero
-- precondition, which fieldDiv's legitimate call on an
-- arbitrary divisor correctly violated. The annotation
-- below states totality; the invariant that a non-zero
-- input yields a non-zero inverse is checked at runtime by
-- the driver (a * inv a = 1), not asserted here.
{-@ fieldInv :: FieldElem -> Maybe FieldElem @-}
