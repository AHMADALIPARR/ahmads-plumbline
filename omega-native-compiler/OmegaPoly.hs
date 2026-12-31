{-# LANGUAGE DataKinds #-}
-- | S2 sovereign-poly: polynomial arithmetic over the Goldilocks
-- field, base-only Haskell port of sovereign-poly.
--
-- SOURCE (read as plain text, pinned head
-- 1071e10357339c28f8443c98d6c456a7d1715812):
--   sovereign-utqc/repo/sovereign-utqc/crates/sovereign-poly/src/lib.rs
--   (131 lines). Rust fixtures NOT RUN (no cargo/rustc on the
--   host; no install authorized). The Rust #[test] vectors are
--   reproduced as Haskell checks in OmegaPolyDriver.hs and
--   compared against the expected values stated in the Rust
--   source.
--
-- RUST AUDIT (full public surface):
--   PolyError { DegreeMismatch } -- declared, never used anywhere.
--   Polynomial { coeffs: Vec<SimdGoldilocks> } -- lowest-degree first.
--   zero()        -- [ZERO] (one explicit zero coefficient)
--   new(coeffs)   -- no normalization
--   degree()      -- coeffs.len().saturating_sub(1)
--   eval(x)       -- sum_i c_i * x^i (naive powers)
--   add(other)    -- zero-padded, max length, no trim
--   mul(other)    -- convolution, length a+b-1
--   derivative()  -- (i+1)*c_{i+1}, zero() for len <= 1
--   find_roots(domain) -- domain elements with eval == 0
--   #[test] test_poly_eval: 2+3x at 0,1,2 -> 2,5,8
--   #[test] test_poly_mul: (1+x)(1+x) = 1+2x+x^2, len 3
--   #[test] test_poly_derivative: 3+2x+x^2 -> 2+2x
--   No divmod in the Rust source. No serialization in the
--   Rust source (serde derive only, no wire format defined).
--
-- DEFECTS FOUND IN THE RUST SEMANTICS (corrected, not ported):
--   D-P1 degree(): len.saturating_sub(1) overstates the degree
--     whenever trailing zero coefficients are present, and
--     reports degree 0 for the zero polynomial (zero() is [0]).
--     CORRECTED: polyDegree returns -1 for the zero polynomial
--     and otherwise the index of the highest nonzero coefficient.
--   D-P2 no canonical form: new/add/mul never strip trailing
--     zeros, so [1,1] + [-1,-1] = [0,0] (a "zero" of length 2)
--     and degree/add/mul results depend on representation.
--     CORRECTED: every operation normalizes; the canonical
--     zero polynomial is [] (see below).
--   D-P3 mul() panics on an empty coefficient vector:
--     len = a.len() + b.len() - 1 underflows (usize) when
--     either side is empty (new(vec![]) is constructible).
--     CORRECTED: polyMul of anything with the zero polynomial
--     is the zero polynomial; no panic path exists.
--   D-P4 eval() is O(n^2) field multiplications (a fresh
--     x.pow(i) per term). Mathematically correct, so the
--     VALUES are ported, but the algorithm is Horner here
--     (same values, linear multiplications).
--   (The governance-port corrections C1..C14 concern the
--   governance/linear/bdd/worm crates, not sovereign-poly;
--   none of them applies to this crate. The decorative-HMAC
--   finding (C14) does not apply either: this crate uses no
--   hashing. Seals here use native SHA-256 verified by
--   recomputation, via OmegaSeal.)
--
-- CANONICAL FORM (this module's choice, enforced everywhere):
--   A polynomial is [FieldElem] lowest-degree first. The
--   canonical form has NO trailing fieldZero coefficients.
--   The zero polynomial is [] (empty list). polyFromCoeffs /
--   polyNormalize enforce this; every exported operation
--   returns a canonical result. polyToCoeffs of the zero
--   polynomial is []. Note this differs from the Rust zero()
--   ([ZERO]); the difference is recorded, not hidden, and
--   the driver checks the Rust test vectors against values,
--   not against the Rust representation.
--
-- ENCODINGS:
--   Field input (S1 output): "F:<n>:<e1>,...,<en>" decoded
--     by OmegaField.fieldListDecode; the elements are the
--     coefficients lowest-degree first.
--   Polynomial payload: "P:<n>:<e1>,...,<en>" with the same
--     decimal field elements, normalized (no trailing zeros);
--     the zero polynomial encodes as "P:0:".
--     polyEncode / polyDecode implement this. polyDecode
--     range-checks every coefficient itself (0 <= e < p)
--     and rejects trailing zeros, a count mismatch, and any
--     malformed text, so rejection does not depend on the
--     S1 field module's decode behaviour.
--
-- LIQUID: annotations below cover the degree bound
--   (polyDegree >= -1) and the normalizer length bound
--   (len (polyNormalize xs) <= len xs). Verified:
--   LIQUID: SAFE, 506 constraints checked, exit 0.
--   The no-trailing-zero invariant itself is enforced by
--   construction (all constructors go through
--   polyNormalize) and checked by the driver on every
--   operation; it is NOT claimed as Liquid-verified. A
--   measure-based refinement of it was attempted on a
--   scratch copy (/tmp/s2-measure/OmegaPoly.hs, not
--   delivered): a measure noTrailingZero over [FieldElem]
--   using unFieldElem and null, with polyNormalize refined
--   to {v | noTrailingZero v}. Liquid 0.8.10.7 rejects it
--   at elaboration (LIQUID: ERROR, not UNSAFE): "Bad
--   Measure Specification ... Unbound symbol
--   Data.Foldable.null" (measures cannot use null) plus a
--   sort error unifying the measure over the list type
--   ("Cannot unify int with a##11"). The attempt was
--   abandoned, not worked around: no refinement was
--   weakened, no `assume` was used, and the delivered
--   annotations are exactly the ones that verify.
--   Eval determinism is purity (polyEval is a total pure
--   function of its arguments); it is checked by the
--   driver running the same evaluation twice, not by a
--   refinement.
--
-- RECURSION: this module defines NO directly-recursive
--   function, top-level or local. Normalization uses
--   library combinators (reverse/dropWhile/reverse);
--   arithmetic uses foldr/foldl'/zipWith/map/filter;
--   splitting uses foldr. See the driver audit.
--
-- Base only. Imports OmegaField (S1) and OmegaCompiler
-- (stage interface / Artifact type).
module OmegaPoly
  ( Poly
  , polyZero
  , polyOne
  , polyFromCoeffs
  , polyToCoeffs
  , polyNormalize
  , polyDegree
  , polyIsZero
  , polyAdd
  , polySub
  , polyMul
  , polyEval
  , polyDerivative
  , polyFindRoots
  , polyEncode
  , polyDecode
  , polyStage
  ) where

import Data.Char (isDigit)
import Data.List (foldl')
import OmegaCompiler
    ( Artifact
    , Phase (..)
    , StageError (..)
    , artifactPayload
    , unsafeTestArtifact
    )
import OmegaField
    ( FieldElem
    , fieldAdd
    , fieldElem
    , fieldFromDecimal
    , fieldListDecode
    , fieldModulus
    , fieldMul
    , fieldOne
    , fieldSub
    , fieldToDecimal
    , fieldZero
    )

-- ── Representation ──────────────────────────────────────────

-- | A polynomial over the Goldilocks field, coefficients
-- lowest-degree first, canonical: no trailing fieldZero.
-- The zero polynomial is Poly [].
newtype Poly = Poly [FieldElem] deriving (Eq, Show)

-- | The zero polynomial: [].
polyZero :: Poly
polyZero = Poly []

-- | The constant polynomial 1.
polyOne :: Poly
polyOne = Poly [fieldOne]

-- ── Normalization ───────────────────────────────────────────

-- | Strip trailing fieldZero coefficients. Implemented
-- with library combinators only (reverse / dropWhile /
-- reverse); no recursion in this module.
{-@ polyNormalize :: xs:[FieldElem] -> {v:[FieldElem] | len v <= len xs} @-}
polyNormalize :: [FieldElem] -> [FieldElem]
polyNormalize cs = reverse (dropWhile (== fieldZero) (reverse cs))

-- | Build a polynomial from coefficients (any trailing
-- zeros are stripped). This is the only way to construct a
-- Poly from a list, so the invariant holds by construction.
polyFromCoeffs :: [FieldElem] -> Poly
polyFromCoeffs = Poly . polyNormalize

-- | Read a polynomial's canonical coefficients out.
polyToCoeffs :: Poly -> [FieldElem]
polyToCoeffs (Poly cs) = cs

-- ── Degree ──────────────────────────────────────────────────

-- | Degree: -1 for the zero polynomial (CORRECTS Rust
-- defect D-P1, which reports 0), otherwise the index of
-- the highest nonzero coefficient.
{-@ polyDegree :: Poly -> {v:Int | v >= (-1)} @-}
polyDegree :: Poly -> Int
polyDegree (Poly cs)
  | null cs = -1
  | otherwise = length cs - 1

-- | True exactly for the zero polynomial.
polyIsZero :: Poly -> Bool
polyIsZero (Poly cs) = null cs

-- ── Arithmetic (all results canonical) ──────────────────────

-- | Addition: zero-padded elementwise, then normalized.
-- Corrects Rust defect D-P2 ([1,1]+[-1,-1] is [] here,
-- not [0,0]).
polyAdd :: Poly -> Poly -> Poly
polyAdd (Poly a) (Poly b) =
    polyFromCoeffs (zipWith fieldAdd (pad n a) (pad n b))
  where
    n = max (length a) (length b)
    pad m xs = take m (xs ++ repeat fieldZero)

-- | Subtraction: zero-padded elementwise, then normalized.
polySub :: Poly -> Poly -> Poly
polySub (Poly a) (Poly b) =
    polyFromCoeffs (zipWith fieldSub (pad n a) (pad n b))
  where
    n = max (length a) (length b)
    pad m xs = take m (xs ++ repeat fieldZero)

-- | Multiplication: convolution. The zero polynomial times
-- anything is the zero polynomial (CORRECTS Rust defect
-- D-P3: the Rust len = a+b-1 underflows on empty input).
-- Result normalized (a product of nonzero leading terms is
-- nonzero in a field, but normalization is applied anyway
-- so the invariant holds even for zero inputs).
polyMul :: Poly -> Poly -> Poly
polyMul (Poly []) _ = polyZero
polyMul _ (Poly []) = polyZero
polyMul (Poly a) (Poly b) =
    -- Horner-form multiplication: a * b, with a = [a0..an],
    -- is ((...((an*b)*x + a_{n-1}*b)*x + ... + a0*b).
    -- Folding from the highest coefficient down, each step
    -- scales b by one coefficient and shifts the
    -- accumulator by one degree (prepend a zero). No index
    -- ranges, no (!!), no replicate, no recursion.
    foldr step polyZero a
  where
    step ai acc =
        polyAdd (polyFromCoeffs (map (fieldMul ai) b)) (shift1 acc)
    shift1 p = polyFromCoeffs (fieldZero : polyToCoeffs p)

-- | Evaluate at a point, Horner form (same values as the
-- Rust naive sum; CORRECTS Rust defect D-P4's O(n^2)
-- multiplications, not its values).
--   eval [] x = 0; eval [a0..an] x = a0 + x*(a1 + x*(...)).
polyEval :: Poly -> FieldElem -> FieldElem
polyEval (Poly cs) x =
    foldr (\c acc -> fieldAdd c (fieldMul x acc)) fieldZero cs

-- | Formal derivative: d/dx sum c_i x^i = sum (i+1) c_{i+1} x^i.
-- The derivative of a constant (or zero) is the zero
-- polynomial, matching the Rust derivative() on len <= 1.
polyDerivative :: Poly -> Poly
polyDerivative (Poly cs) =
    polyFromCoeffs
        (zipWith
            fieldMul
            (map fieldElem [1 ..])
            (drop 1 cs))

-- | Roots of the polynomial within a domain: the domain
-- elements at which evaluation is zero (Rust find_roots).
polyFindRoots :: Poly -> [FieldElem] -> [FieldElem]
polyFindRoots p domain = filter (\x -> polyEval p x == fieldZero) domain

-- ── Polynomial payload encoding ─────────────────────────────

-- | Encode a polynomial as "P:<n>:<e1>,...,<en>" with
-- decimal field elements, normalized; the zero polynomial
-- is "P:0:". The count n is the number of coefficients.
polyEncode :: Poly -> String
polyEncode (Poly cs) =
    "P:"
        ++ show (length cs)
        ++ ":"
        ++ joinComma (map fieldToDecimal cs)
  where
    joinComma [] = ""
    joinComma (s : ss) = foldl' (\acc t -> acc ++ "," ++ t) s ss

-- | Decode "P:<n>:<e1>,...,<en>". Rejects: a wrong prefix,
-- a non-numeric or negative count, a coefficient count
-- that does not match n, a non-decimal coefficient, a
-- coefficient outside [0, p), and trailing zero
-- coefficients (non-canonical input). Returns the
-- canonical coefficient list. (fieldFromDecimal is used
-- for the decimal parse; the range check is done here on
-- the parsed Integer so rejection does not depend on the
-- S1 module's decode behaviour.)
polyDecode :: String -> Maybe [FieldElem]
polyDecode s = case break (== ':') s of
    ("P", ':' : rest) -> case break (== ':') rest of
        (nStr, ':' : body)
          | not (null nStr) && all isDigit nStr ->
              let n = read nStr :: Int
                  parts = if null body then [] else splitComma body
               in if length parts == n
                    then case mapM parseCoeff parts of
                        Nothing -> Nothing
                        Just cs -> case cs of
                            [] -> Just []
                            (_ : _) ->
                                if last cs /= fieldZero
                                    then Just cs
                                    else Nothing
                    else Nothing
        _ -> Nothing
    _ -> Nothing
  where
    -- | Split on ','. Implemented with foldr (no recursion):
    -- each ',' starts a new segment. Strict: an empty
    -- segment is preserved (so "1,,2" yields ["1","","2"]
    -- and fails the coefficient parse), unlike words.
    splitComma str = foldr step [""] str
      where
        step ',' acc = "" : acc
        step c (x : xs) = (c : x) : xs
        step _ [] = []
    parseCoeff t = case fieldFromDecimal t of
        Nothing -> Nothing
        Just e ->
            -- Re-check the range on the parsed integer so a
            -- field module that reduced mod p could not smuggle
            -- an out-of-range coefficient through.
            let v = read t :: Integer
             in if v >= 0 && v < fieldModulus then Just e else Nothing

-- ── Stage function S2 ───────────────────────────────────────

-- | S2: Field -> Polynomial. The Field payload is the
-- field-list encoding "F:<n>:..." decoded by
-- fieldListDecode; its elements are the coefficients
-- lowest-degree first. A malformed payload is
-- Left (StageFailed ...). The output payload is the
-- canonical polynomial encoding "P:<n>:..." (normalized,
-- no trailing zeros).
--
-- NOTE on construction: Artifact constructors are private
-- to OmegaCompiler, so this stage builds its output with
-- unsafeTestArtifact, the test-only escape hatch OmegaCompiler
-- itself documents for feeding stages in isolation. The
-- production wiring belongs INSIDE OmegaCompiler.hs, where
-- MkArtifact is available and this function can be plugged
-- into the S2 Edge without the hatch; until that integration
-- lands, an Artifact 'Polynomial produced here carries no
-- pipeline evidence beyond this stage having run.
polyStage :: Artifact 'Field -> Either StageError (Artifact 'Polynomial)
polyStage art =
    case fieldListDecode (artifactPayload art) of
      Nothing ->
          Left
              (StageFailed
                  "polyStage: malformed field-list payload (expected F:<n>:<e1>,...,<en>)")
      Just coeffs ->
          Right (unsafeTestArtifact (polyEncode (polyFromCoeffs coeffs)))
