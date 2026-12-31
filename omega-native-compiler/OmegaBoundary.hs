{-# LANGUAGE DataKinds #-}
-- | S5 sovereign-boundary-lattice port (Omega-NONREC stage S5).
--
-- SOURCE (read only, plain text; pinned head
-- 1071e10357339c28f8443c98d6c456a7d1715812):
-- @sovereign-utqc/crates/sovereign-boundary-lattice/src/lib.rs@
-- (150 lines), plus the adjacent
-- @sovereign-prime-mask/src/lib.rs@ for the S4 input encoding.
-- Rust fixtures NOT RUN (no cargo/rustc on the host); the Rust
-- #[test] vectors were read from the source and replayed in
-- Haskell by the driver.
--
-- WHAT THE RUST CRATE ACTUALLY IMPLEMENTS (discrete only):
-- a finite lattice G = P x B with |G| = 12,288 = 48 * 256,
-- elements (p, b) with p in 0..47 and b in 0..255, flat index
-- p*256+b; a URef subgroup of 11 commuting involutions with
-- canonical generators 2^0..2^10 applied by XOR to the flat
-- index; 6 anchors (p in {0,8,16,24,32,40}, b = 0); and a
-- certificate computation that applies all 2048 masks to
-- each anchor and reports the total distinct elements, the
-- per-anchor orbit sizes, and whether the action is free.
-- All arithmetic is exact integer arithmetic; the crate uses
-- NO floating point, so this port has no floating-point
-- limitation to state.
--
-- OUTSTANDING — NOT implemented, NOT claimed:
-- the continuous geometry obligations (b(r), Phi(r), throat
-- conditions, embedding equations) are 0 verified and do not
-- appear in the Rust crate at all: the crate contains no
-- reference to b(r), Phi(r), a throat, or an embedding. This
-- module ports ONLY the discrete lattice / boundary
-- computation above. Nothing here establishes any geometric
-- claim.
--
-- RUST DEFECTS FOUND (read from source) AND CORRECTIONS:
--   D-BL-1  LatticeError::IndexOutOfBounds is defined but
--     never constructed. LatticeElement::new and
--     from_index perform NO validation: from_index(12288)
--     yields p = 48 (outside the documented 0..47) and
--     new(255, 255) is silently invalid. CORRECTED:
--     mkLatticeElement and latticeFromIndex return Either
--     and reject out-of-range inputs.
--   D-BL-2  URef::apply silently wraps with @index % SIZE@:
--     an out-of-range index is folded back instead of
--     rejected, masking invalid input. CORRECTED: urefApply
--     validates the element and the mask, checks the result
--     is in range, and returns Left on violation; no wrap.
--     (The wrap is also unnecessary: XOR with a mask < 2048
--     preserves bits >= 11, so a valid input stays in
--     range; the check is defensive and failures are
--     reported, not folded.)
--   D-BL-3  LatticeCertificate::verify reports orbit_sizes
--     as loop-iteration counts (always 2048 per anchor),
--     not distinct-element counts: if the action were not
--     free, orbit_sizes would still read 2048 while
--     total_elements < 12288. CORRECTED: orbit sizes here
--     are distinct-element counts per anchor (sort + group).
--   D-BL-4  (adjacent crate, sovereign-prime-mask)
--     PrimeMask::product uses wrapping_mul on u128: the
--     primorial of the first 64 primes far exceeds 2^128,
--     so the product silently reduces mod 2^128.
--     NOT PORTED as a wrapping product. The port provides
--     primeMaskPrimes (the attached primes) and
--     primeMaskProductExact (exact Integer product, no wrap).
--   D-BL-5  URef::apply takes a u16 mask but only the low
--     11 bits are used; bits 11..15 are silently ignored.
--     CORRECTED: urefApply rejects masks > 2047.
-- Governance-correction analogues (from the SOVEREIGN-UTQC
-- evidence §2): C1 — verification here recomputes and
-- compares exactly (OmegaSeal.verifySeal), never a
-- length-only check; C9 — errors are preserved as typed
-- Either StageError, never swallowed into a dummy code.
--
-- INPUT ENCODING (S4 PrimeMask -> S5):
-- No S4 brief file exists in the workspace (searched; the
-- only S4 authority is sovereign-prime-mask/src/lib.rs, and
-- OmegaCompiler.primeMask is Left StageUnimplemented, so no
-- S4-produced payload exists to conform to). The decoder
-- below is therefore the S5-side contract, defined from the
-- Rust PrimeMask(u64) type: the payload MUST be exactly
--   "primemask:<decimal>"
-- where <decimal> is the canonical unsigned 64-bit decimal
-- (0..18446744073709551615), no sign, no spaces, no leading
-- zeros (except "0" itself), nothing before or after. Any
-- deviation returns Left StageFailed. Bit k of the mask is
-- set iff the k-th prime of P_64 (first 64 primes, Rust
-- P_64 verbatim) is attached. The mask is reduced onto the
-- lattice by seedIndex = mask mod 12288; the seed element
-- is latticeFromIndex seedIndex. This reduction is the
-- stage's defined contract (documented here, not inherited
-- from S4, which is unimplemented).
--
-- OUTPUT ENCODING (S5 Boundary payload, canonical):
--   "boundary:v1|seed=<p>,<b>|anchor=<a>|orbit=<m>|total=<t>|orbits=[<s0>,<s1>,<s2>,<s3>,<s4>,<s5>]|free=true|false"
-- where <p>,<b> is the seed element, <a> the anchor index
-- (0..5) whose orbit contains the seed, <m> the unique mask
-- (0..2047) with apply(anchor, m) == seed, <t> the total
-- distinct elements (12288), <si> the distinct orbit size
-- of anchor i (2048 each), and free the freeness flag.
-- decodeBoundaryPayload is strict: it re-verifies by
-- recomputing the full lattice certificate and the
-- anchor/orbit relation, and rejects any mismatch.
-- Round-trip: decode . encode == id on valid payloads.
--
-- INVARIANTS (each operation preserves):
--   * latticeIndex is a bijection 0..12287 <-> valid
--     elements (round-trip, Rust test_roundtrip replayed).
--   * urefApply is an involution per mask (apply twice ==
--     identity) and preserves validity (in-range in,
--     in-range out, no wrap).
--   * the 6 anchor orbits partition the lattice: 6 * 2048
--     distinct elements, total 12288, action free.
--
-- SEAL: stage output is sealed with OmegaSeal.sealStage
-- (stage id 5, genesis previous seal, evidence
-- "boundaryLattice:certificate-verified", policy version 1,
-- world digest c3e78ce0...7834 — the same digest
-- OmegaCompiler binds, cited from OmegaCompiler.hs; it is
-- not exported there, so it is repeated here verbatim).
-- Verification is by recomputation (verifySeal).
--
-- RECURSION: this module defines NO directly-recursive
-- top-level function (DIRECT_RECURSION = 0). All iteration
-- is via library combinators (map, foldl', traverse, sort,
-- group). It transitively calls no recursive function
-- defined in this module.
--
-- Base only. No new dependencies.
module OmegaBoundary
  ( LatticeElement (..)
  , LatticeCertificate (..)
  , BoundaryPayload (..)
  , latticeSize
  , latticePrimeCount
  , latticeByteCount
  , urefGeneratorCount
  , orbitMaskCount
  , anchorCount
  , anchors
  , p64
  , mkLatticeElement
  , latticeIndex
  , latticeFromIndex
  , indexParts
  , isValidIndex
  , isValidP
  , isValidMask
  , generatorAt
  , urefApply
  , orbitOf
  , orbitDistinctSize
  , latticeCertificate
  , primeMaskPrimes
  , primeMaskProductExact
  , decodePrimeMaskPayload
  , encodeBoundaryPayload
  , decodeBoundaryPayload
  , boundaryPayloadFor
  , boundaryStage
  , boundarySeal
  , boundarySealHash
  , rejectIndex12288
  , rejectPrime48
  , rejectMask2048
  , omegaWorldDigest
  ) where

import Data.Bits (testBit, xor, (.&.))
import Data.List (foldl', group, sort, stripPrefix)
import OmegaCompiler
    ( Artifact
    , Phase (..)
    , StageError (..)
    , artifactPayload
    , unsafeTestArtifact
    )
import OmegaSeal (StageSeal, genesisSeal, sealStage, sealHash)

-- ── Liquid refinements (discrete, checkable invariants only) ──
-- No refinement is written for the continuous geometry:
-- b(r), Phi(r), throat, embedding are outstanding.

-- | A valid prime index: 0..47.
{-@ type ValidP = {v:Int | 0 <= v && v < 48} @-}

-- | A valid byte index: 0..255.
{-@ type ValidB = {v:Int | 0 <= v && v < 256} @-}

-- | A valid flat lattice index: 0..12287.
{-@ type ValidIndex = {v:Int | 0 <= v && v < 12288} @-}

-- | A valid URef mask: 0..2047.
{-@ type ValidMask = {v:Int | 0 <= v && v < 2048} @-}

-- ── Constants ───────────────────────────────────────────────

-- | |G| = 48 * 256 = 12288.
{-@ latticeSize :: {v:Int | v == 12288} @-}
latticeSize :: Int
latticeSize = 12288

-- | Number of prime indices (p in 0..47).
{-@ latticePrimeCount :: {v:Int | v == 48} @-}
latticePrimeCount :: Int
latticePrimeCount = 48

-- | Number of byte values (b in 0..255).
{-@ latticeByteCount :: {v:Int | v == 256} @-}
latticeByteCount :: Int
latticeByteCount = 256

-- | Number of URef generators (11 commuting involutions).
{-@ urefGeneratorCount :: {v:Int | v == 11} @-}
urefGeneratorCount :: Int
urefGeneratorCount = 11

-- | Number of URef masks (2^11 = 2048).
{-@ orbitMaskCount :: {v:Int | v == 2048} @-}
orbitMaskCount :: Int
orbitMaskCount = 2048

-- | Number of anchors (6).
{-@ anchorCount :: {v:Int | v == 6} @-}
anchorCount :: Int
anchorCount = 6

-- | The native world image digest bound into seals (the
-- SHA-256 of the saved Poplog world image, as recorded in
-- OmegaCompiler.hs; repeated here verbatim because
-- OmegaCompiler does not export it).
omegaWorldDigest :: String
omegaWorldDigest =
    "c3e78ce0205adc2dbdcf715d16d8c0d60ace6232035403c14fea9636d5607834"

-- | The first 64 primes (Rust P_64, verbatim).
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

-- ── Lattice elements ────────────────────────────────────────

-- | An element of the boundary lattice G = P x B.
-- Valid elements satisfy 0 <= p < 48 and 0 <= b < 256.
-- The constructor is exported (unlike Artifact) because
-- validity is enforced by the smart constructors below
-- and re-checked on every boundary; direct construction
-- with out-of-range fields is rejected by latticeIndex /
-- urefApply validation where it matters, and
-- mkLatticeElement / latticeFromIndex are the sanctioned
-- constructors. Invariant: latticeIndex e in 0..12287
-- for every element produced by those constructors.
data LatticeElement = LatticeElement
    { latticeP :: Int
    , latticeB :: Int
    } deriving (Show, Eq, Ord)

-- | The anchor at an index. Total: out-of-range indices
-- return anchor 0 (callers range-check first and reject;
-- this default is unreachable for validated input and
-- exists only so the lookup needs no partial operation).
anchorAt :: Int -> LatticeElement
anchorAt i =
    case i of
      0 -> LatticeElement 0 0
      1 -> LatticeElement 8 0
      2 -> LatticeElement 16 0
      3 -> LatticeElement 24 0
      4 -> LatticeElement 32 0
      5 -> LatticeElement 40 0
      _ -> LatticeElement 0 0

-- | The 6 anchors: p in {0,8,16,24,32,40}, b = 0.
anchors :: [LatticeElement]
anchors = map anchorAt [0 .. anchorCount - 1]

-- | Smart constructor. Rejects p outside 0..47 or b
-- outside 0..255 (correction D-BL-1: Rust new() never
-- rejects).
mkLatticeElement :: Int -> Int -> Either String LatticeElement
mkLatticeElement p b
    | p < 0 || p >= latticePrimeCount =
        Left ("mkLatticeElement: prime index out of range: " ++ show p)
    | b < 0 || b >= latticeByteCount =
        Left ("mkLatticeElement: byte index out of range: " ++ show b)
    | otherwise = Right (LatticeElement p b)

-- | Flat index p*256+b. The arithmetic bound is Liquid-
-- checked on indexParts (below); latticeIndex delegates
-- to it after validating the element, so an invalid
-- directly-constructed element is rejected, not wrapped.
latticeIndex :: LatticeElement -> Either String Int
latticeIndex e
    | latticeP e < 0 || latticeP e >= latticePrimeCount =
        Left
            ("latticeIndex: prime index out of range: "
                ++ show (latticeP e))
    | latticeB e < 0 || latticeB e >= latticeByteCount =
        Left
            ("latticeIndex: byte index out of range: "
                ++ show (latticeB e))
    | otherwise = Right (latticeP e * 256 + latticeB e)

-- | p*256+b. Liquid proves the result is a ValidIndex
-- when the inputs are ValidP / ValidB.
{-@ indexParts :: ValidP -> ValidB -> ValidIndex @-}
indexParts :: Int -> Int -> Int
indexParts p b = p * 256 + b

-- | Element from a flat index. Rejects indices outside
-- 0..12287 (correction D-BL-1: Rust from_index never
-- rejects and yields p = 48 for index 12288).
latticeFromIndex :: Int -> Either String LatticeElement
latticeFromIndex i
    | i < 0 || i >= latticeSize =
        Left ("latticeFromIndex: index out of bounds: " ++ show i)
    | otherwise =
        Right (LatticeElement (i `div` 256) (i `mod` 256))

-- | Total (non-failing) index split, for internal use on
-- already-validated indices only.
splitIndex :: Int -> LatticeElement
splitIndex i = LatticeElement (i `div` 256) (i `mod` 256)

-- ── Validity predicates (Liquid-checked) ────────────────────

-- | True iff the index is in 0..12287.
{-@ isValidIndex :: i:Int -> {v:Bool | v <=> (0 <= i && i < 12288)} @-}
isValidIndex :: Int -> Bool
isValidIndex i = i >= 0 && i < latticeSize

-- | True iff the prime index is in 0..47.
{-@ isValidP :: p:Int -> {v:Bool | v <=> (0 <= p && p < 48)} @-}
isValidP :: Int -> Bool
isValidP p = p >= 0 && p < latticePrimeCount

-- | True iff the mask is in 0..2047.
{-@ isValidMask :: m:Int -> {v:Bool | v <=> (0 <= m && m < 2048)} @-}
isValidMask :: Int -> Bool
isValidMask m = m >= 0 && m < orbitMaskCount

-- | Liquid negative controls (mirroring OmegaRank): the
-- out-of-range values are confirmed rejected.
{-@ rejectIndex12288 :: {v:Bool | not v} @-}
rejectIndex12288 :: Bool
rejectIndex12288 = isValidIndex 12288

{-@ rejectPrime48 :: {v:Bool | not v} @-}
rejectPrime48 :: Bool
rejectPrime48 = isValidP 48

{-@ rejectMask2048 :: {v:Bool | not v} @-}
rejectMask2048 :: Bool
rejectMask2048 = isValidMask 2048

-- ── URef action ─────────────────────────────────────────────

-- | The i-th canonical generator, 2^i for i in 0..10.
-- Liquid proves the result is in 1..2047. Out-of-range
-- indices return 0 (identity); callers validate first,
-- so this branch is unreachable for valid masks.
{-@ generatorAt :: {v:Int | 0 <= v && v < 11} -> {v:Int | 1 <= v && v < 2048} @-}
generatorAt :: Int -> Int
generatorAt i =
    case i of
      0 -> 1
      1 -> 2
      2 -> 4
      3 -> 8
      4 -> 16
      5 -> 32
      6 -> 64
      7 -> 128
      8 -> 256
      9 -> 512
      10 -> 1024
      _ -> 0

-- | The 11 (mask-bit, generator) pairs: bit 2^i with
-- generator 2^i for i in 0..10. The fold in urefApply
-- runs over this literal list, so no index arithmetic
-- (and no Liquid index precondition) is involved.
urefGeneratorPairs :: [(Int, Int)]
urefGeneratorPairs =
    [ (1, 1)
    , (2, 2)
    , (4, 4)
    , (8, 8)
    , (16, 16)
    , (32, 32)
    , (64, 64)
    , (128, 128)
    , (256, 256)
    , (512, 512)
    , (1024, 1024)
    ]

-- | Apply the involution mask to an element: XOR the flat
-- index with generator 2^i for each set bit i of the mask.
-- Validates the element and the mask (corrections D-BL-2
-- and D-BL-5: no silent % wrap, no silently ignored high
-- mask bits). Preserves validity: a valid element maps to
-- a valid element (XOR with a mask < 2048 preserves bits
-- >= 11, so the result stays below 12288; the result is
-- still range-checked and a violation returns Left).
urefApply :: LatticeElement -> Int -> Either String LatticeElement
urefApply e mask
    | latticeP e < 0 || latticeP e >= latticePrimeCount =
        Left
            ("urefApply: prime index out of range: "
                ++ show (latticeP e))
    | latticeB e < 0 || latticeB e >= latticeByteCount =
        Left
            ("urefApply: byte index out of range: "
                ++ show (latticeB e))
    | mask < 0 || mask >= orbitMaskCount =
        Left ("urefApply: mask out of range: " ++ show mask)
    | otherwise =
        let start = latticeP e * 256 + latticeB e
            step acc (bit, gen) =
                if mask .&. bit /= 0
                  then acc `xor` gen
                  else acc
            result = foldl' step start urefGeneratorPairs
         in if result < 0 || result >= latticeSize
              then
                Left
                    ("urefApply: result out of range (no wrap): "
                        ++ show result)
              else Right (splitIndex result)

-- | The orbit of an anchor: the 2048 images under all
-- masks, in mask order. Fails only if an application
-- fails (unreachable for a valid anchor).
orbitOf :: LatticeElement -> Either String [LatticeElement]
orbitOf anchor = traverse (urefApply anchor) [0 .. orbitMaskCount - 1]

-- | Number of distinct elements in an anchor's orbit
-- (correction D-BL-3: a distinct count, not a loop count).
orbitDistinctSize :: LatticeElement -> Either String Int
orbitDistinctSize anchor =
    fmap (length . group . sort) (orbitOf anchor)

-- ── Lattice certificate ─────────────────────────────────────

-- | The lattice certificate (Rust LatticeCertificate,
-- with orbit sizes corrected to distinct counts, D-BL-3).
data LatticeCertificate = LatticeCertificate
    { certTotal :: Int
    , certOrbitSizes :: [Int]
    , certIsFree :: Bool
    } deriving (Show, Eq)

-- | Count distinct elements in a sorted-able list.
distinctCount :: Ord a => [a] -> Int
distinctCount xs = length (group (sort xs))

-- | Verify the lattice structure (Rust
-- LatticeCertificate::verify, corrected): apply all 2048
-- masks to each of the 6 anchors; total distinct elements
-- must be 12288, each orbit must have 2048 distinct
-- elements, and the action is free iff no element occurs
-- twice across all 12288 applications.
latticeCertificate :: Either String LatticeCertificate
latticeCertificate =
    case traverse orbitOf anchors of
      Left err -> Left err
      Right orbits ->
        let allElems = concat orbits
            groups = group (sort allElems)
            total = length groups
            isFree = all (\g -> length g == 1) groups
            sizes = map distinctCount orbits
         in Right
                (LatticeCertificate
                    { certTotal = total
                    , certOrbitSizes = sizes
                    , certIsFree = isFree
                    })

-- ── Prime mask (S4 input) ───────────────────────────────────

-- | The primes attached by a mask: the k-th prime of P_64
-- for each set bit k (0..63).
primeMaskPrimes :: Integer -> [Integer]
primeMaskPrimes mask =
    [ p | (k, p) <- zip [0 .. 63] p64, testBit mask k ]

-- | Exact product of the attached primes (correction
-- D-BL-4: exact Integer arithmetic, no wrapping_mul mod
-- 2^128 as in the Rust product()).
primeMaskProductExact :: Integer -> Integer
primeMaskProductExact mask = foldl' (*) 1 (primeMaskPrimes mask)

-- | Strict decimal parse of a canonical unsigned 64-bit
-- value: non-empty, all digits, no leading zero unless
-- the value is exactly "0", and <= 2^64 - 1.
parseWord64Decimal :: String -> Either String Integer
parseWord64Decimal s
    | null s = Left "parseWord64Decimal: empty value"
    | not (all isDigitChar s) =
        Left ("parseWord64Decimal: non-digit in value: " ++ s)
    | length s > 1 && head s == '0' =
        Left ("parseWord64Decimal: leading zero in value: " ++ s)
    | otherwise =
        let value = foldl' (\acc c -> acc * 10 + toInteger (digitVal c)) 0 s
         in if value > 18446744073709551615
              then
                Left
                    ("parseWord64Decimal: value exceeds 2^64-1: " ++ s)
              else Right value
  where
    isDigitChar c = c >= '0' && c <= '9'
    digitVal c = fromEnum c - fromEnum '0'

-- | Strictly decode a PrimeMask payload. The payload must
-- be exactly "primemask:<decimal>" (see module header).
-- Any deviation is Left.
decodePrimeMaskPayload :: String -> Either String Integer
decodePrimeMaskPayload payload =
    case stripPrefix "primemask:" payload of
      Nothing ->
        Left
            ("decodePrimeMaskPayload: payload must start with \
             \primemask:: "
                ++ payload)
      Just rest -> parseWord64Decimal rest

-- ── Boundary payload ────────────────────────────────────────

-- | A verified boundary payload: the seed element derived
-- from the prime mask, the anchor whose orbit contains it,
-- the unique mask taking that anchor to the seed, and the
-- full lattice certificate.
data BoundaryPayload = BoundaryPayload
    { bpSeed :: LatticeElement
    , bpAnchor :: Int
    , bpOrbitMask :: Int
    , bpCertificate :: LatticeCertificate
    } deriving (Show, Eq)

-- | Take one field up to a separator (non-recursive: a
-- single break). Returns the field and the remainder after
-- the separator ("" if this was the last field).
takeField :: Char -> String -> Either String (String, String)
takeField sep s =
    case break (== sep) s of
      (field, _ : rest) -> Right (field, rest)
      (field, "") -> Right (field, "")

-- | Strictly parse a small non-negative decimal integer
-- field (all digits, no sign, no leading zero unless "0").
parseFieldInt :: String -> Either String Int
parseFieldInt s =
    case parseWord64Decimal s of
      Left err -> Left err
      Right v ->
        if v > 2147483647
          then Left ("parseFieldInt: value too large: " ++ s)
          else Right (fromInteger v)

-- | Parse a canonical Haskell-syntax list of strict
-- decimal ints, e.g. "[2048,2048,2048,2048,2048,2048]".
-- The input must re-encode canonically (show xs == s),
-- so non-canonical spacing is rejected. Non-recursive:
-- the parse is done by the base library reads.
parseIntList :: String -> Either String [Int]
parseIntList s =
    case reads s of
      [(xs, "")] ->
        if show (xs :: [Int]) /= s
          then Left ("parseIntList: non-canonical list: " ++ s)
          else if all (\v -> v >= 0 && v <= latticeSize) xs
                 then Right xs
                 else Left ("parseIntList: value out of range: " ++ s)
      _ -> Left ("parseIntList: bad integer list: " ++ s)

-- | Canonical encoding of a boundary payload (see header).
-- The orbit sizes are encoded with show (Haskell list
-- syntax), e.g. "[2048,2048,2048,2048,2048,2048]".
encodeBoundaryPayload :: BoundaryPayload -> String
encodeBoundaryPayload bp =
    let cert = bpCertificate bp
        freeField = if certIsFree cert then "true" else "false"
     in "boundary:v1|seed="
            ++ show (latticeP (bpSeed bp))
            ++ ","
            ++ show (latticeB (bpSeed bp))
            ++ "|anchor="
            ++ show (bpAnchor bp)
            ++ "|orbit="
            ++ show (bpOrbitMask bp)
            ++ "|total="
            ++ show (certTotal cert)
            ++ "|orbits="
            ++ show (certOrbitSizes cert)
            ++ "|free="
            ++ freeField

-- | Strictly decode a boundary payload, re-verifying it:
-- the seed must be valid, the anchor index in 0..5, the
-- orbit mask in 0..2047, apply(anchor, orbit) must equal
-- the seed, and the certificate must equal the freshly
-- recomputed lattice certificate. Any mismatch is Left.
decodeBoundaryPayload :: String -> Either String BoundaryPayload
decodeBoundaryPayload s = do
    (v1Field, r1) <- takeField '|' s
    (seedField, r2) <- takeField '|' r1
    (anchorField, r3) <- takeField '|' r2
    (orbitField, r4) <- takeField '|' r3
    (totalField, r5) <- takeField '|' r4
    (orbitsField, r6) <- takeField '|' r5
    (freeField, rest) <- takeField '|' r6
    if not (null rest)
      then Left "decodeBoundaryPayload: trailing data after free field"
      else Right ()
    if v1Field /= "boundary:v1"
      then
        Left
            ("decodeBoundaryPayload: bad version field: " ++ v1Field)
      else Right ()
    seed <- parseSeedField seedField
    anchor <- parsePrefixedInt "anchor=" anchorField
    orbit <- parsePrefixedInt "orbit=" orbitField
    total <- parsePrefixedInt "total=" totalField
    sizes <- parsePrefixedList "orbits=" orbitsField
    free <- parseFreeField freeField
    if anchor < 0 || anchor >= anchorCount
      then
        Left
            ("decodeBoundaryPayload: anchor index out of range: "
                ++ show anchor)
      else Right ()
    if orbit < 0 || orbit >= orbitMaskCount
      then
        Left
            ("decodeBoundaryPayload: orbit mask out of range: "
                ++ show orbit)
      else Right ()
    let anchorElem = anchorAt anchor
    applied <-
        case urefApply anchorElem orbit of
          Left err -> Left ("decodeBoundaryPayload: " ++ err)
          Right e -> Right e
    if applied /= seed
      then
        Left
            "decodeBoundaryPayload: orbit mask does not map anchor to seed"
      else Right ()
    cert <-
        case latticeCertificate of
          Left err -> Left ("decodeBoundaryPayload: " ++ err)
          Right c -> Right c
    if certTotal cert /= total
      then
        Left "decodeBoundaryPayload: total does not match recomputed certificate"
      else Right ()
    if certOrbitSizes cert /= sizes
      then
        Left
            "decodeBoundaryPayload: orbit sizes do not match recomputed certificate"
      else Right ()
    if certIsFree cert /= free
      then
        Left
            "decodeBoundaryPayload: free flag does not match recomputed certificate"
      else Right ()
    Right
        (BoundaryPayload
            { bpSeed = seed
            , bpAnchor = anchor
            , bpOrbitMask = orbit
            , bpCertificate = cert
            })

-- | Parse "seed=<p>,<b>" (two sequential takeField calls;
-- the second remainder must be empty, so no extra comma
-- is accepted).
parseSeedField :: String -> Either String LatticeElement
parseSeedField field =
    case stripPrefix "seed=" field of
      Nothing ->
        Left ("parseSeedField: bad seed field: " ++ field)
      Just rest ->
        case takeField ',' rest of
          Left err -> Left err
          Right (pStr, bRest) ->
            case takeField ',' bRest of
              Left err -> Left err
              Right (bStr, "") -> do
                p <- parseFieldInt pStr
                b <- parseFieldInt bStr
                case mkLatticeElement p b of
                  Left err -> Left ("parseSeedField: " ++ err)
                  Right e -> Right e
              Right (_, _) ->
                Left "parseSeedField: extra data in seed field"

-- | Parse "<prefix><int>".
parsePrefixedInt :: String -> String -> Either String Int
parsePrefixedInt prefix field =
    case stripPrefix prefix field of
      Nothing ->
        Left
            ("parsePrefixedInt: bad field (expected prefix "
                ++ prefix
                ++ "): "
                ++ field)
      Just rest -> parseFieldInt rest

-- | Parse "<prefix><int>,<int>,...".
parsePrefixedList :: String -> String -> Either String [Int]
parsePrefixedList prefix field =
    case stripPrefix prefix field of
      Nothing ->
        Left
            ("parsePrefixedList: bad field (expected prefix "
                ++ prefix
                ++ "): "
                ++ field)
      Just rest -> parseIntList rest

-- | Parse "free=true" / "free=false".
parseFreeField :: String -> Either String Bool
parseFreeField "free=true" = Right True
parseFreeField "free=false" = Right False
parseFreeField field =
    Left ("parseFreeField: bad free field: " ++ field)

-- | Compute the boundary payload for a prime-mask value:
-- seed index = mask mod 12288, seed element from that
-- index, the anchor whose orbit contains the seed, the
-- unique mask taking that anchor to the seed, and the full
-- lattice certificate.
boundaryPayloadFor :: Integer -> Either String BoundaryPayload
boundaryPayloadFor mask = do
    let seedIndex = fromInteger (mask `mod` toInteger latticeSize)
    seed <-
        case latticeFromIndex seedIndex of
          Left err -> Left ("boundaryPayloadFor: " ++ err)
          Right e -> Right e
    cert <-
        case latticeCertificate of
          Left err -> Left ("boundaryPayloadFor: " ++ err)
          Right c -> Right c
    orbits <-
        case traverse orbitOf anchors of
          Left err -> Left ("boundaryPayloadFor: " ++ err)
          Right os -> Right os
    let indexed = zip [0 ..] (zip anchors orbits)
        hits =
            [ (ai, m)
            | (ai, (_, orbit)) <- indexed
            , (m, e) <- zip [0 ..] orbit
            , e == seed
            ]
    case hits of
      [(ai, m)] ->
        Right
            (BoundaryPayload
                { bpSeed = seed
                , bpAnchor = ai
                , bpOrbitMask = m
                , bpCertificate = cert
                })
      [] ->
        Left "boundaryPayloadFor: seed is in no anchor orbit (partition broken)"
      _ ->
        Left
            "boundaryPayloadFor: seed is in more than one anchor orbit (partition broken)"

-- ── S5 stage function ───────────────────────────────────────

-- | S5: PrimeMask -> Boundary, the Artifact stage function
-- for the S5 Edge. Decodes the PrimeMask payload strictly;
-- a malformed payload returns Left StageFailed (never a
-- mock success). The Boundary artifact is built with
-- OmegaCompiler.unsafeTestArtifact because MkArtifact is
-- private to OmegaCompiler: this is the sanctioned
-- test-only escape hatch for isolated stage verification
-- (see OmegaCompiler.hs). The integration that rewires
-- OmegaCompiler.boundaryLattice will construct the
-- artifact via MkArtifact directly; the payload encoding
-- and validation here are unchanged by that rewiring.
boundaryStage :: Artifact 'PrimeMask -> Either StageError (Artifact 'Boundary)
boundaryStage art =
    case decodePrimeMaskPayload (artifactPayload art) of
      Left err -> Left (StageFailed ("boundaryStage: " ++ err))
      Right mask ->
        case boundaryPayloadFor mask of
          Left err -> Left (StageFailed ("boundaryStage: " ++ err))
          Right payload ->
            Right
                (unsafeTestArtifact (encodeBoundaryPayload payload))

-- ── Seal ────────────────────────────────────────────────────

-- | Seal a boundary payload with OmegaSeal (stage id 5,
-- genesis previous seal, evidence
-- "boundaryLattice:certificate-verified", policy version 1,
-- the world digest above). Verification is by
-- recomputation (OmegaSeal.verifySeal).
boundarySeal :: BoundaryPayload -> StageSeal
boundarySeal payload =
    sealStage
        5
        genesisSeal
        (encodeBoundaryPayload payload)
        "boundaryLattice:certificate-verified"
        1
        omegaWorldDigest

-- | The seal hash of a sealed boundary payload (for
-- reporting; the full seal is in boundarySeal).
boundarySealHash :: BoundaryPayload -> String
boundarySealHash payload = sealHash (boundarySeal payload)
