-- | Driver for the S5 sovereign-boundary-lattice port.
--
-- Runs, with explicit PASS/FAIL counts:
--   * differential tests replaying the Rust #[test] vectors
--     read from sovereign-boundary-lattice/src/lib.rs
--     (test_lattice_tiling, test_roundtrip) — the Rust tests
--     were NOT executed (no cargo/rustc on the host);
--   * orbit-partition and involution property checks;
--   * prime-mask decoding / exact-product checks;
--   * stage round-trip (encode . decode == id) checks;
--   * determinism (stage run twice, payload and seal equal);
--   * seal verification and tamper rejection;
--   * negative controls (each must be rejected by a real
--     failure path).
-- Exits 0 only if every check passes.
-- Base only. No new dependencies.
module Main (main) where

import OmegaBoundary
    ( BoundaryPayload (..)
    , LatticeCertificate (..)
    , LatticeElement (..)
    , anchors
    , boundaryPayloadFor
    , boundarySeal
    , boundarySealHash
    , boundaryStage
    , decodeBoundaryPayload
    , decodePrimeMaskPayload
    , encodeBoundaryPayload
    , latticeCertificate
    , latticeFromIndex
    , latticeIndex
    , latticeSize
    , mkLatticeElement
    , orbitDistinctSize
    , orbitOf
    , primeMaskPrimes
    , primeMaskProductExact
    , urefApply
    )
import OmegaCompiler (artifactPayload, unsafeTestArtifact)
import OmegaSeal (StageSeal (..), verifySeal)
import System.Exit (exitFailure, exitSuccess)
import System.IO (hPutStrLn, stderr)

-- | One named check.
data Check = Check String Bool

-- | Run a group of checks, print its tally, and return
-- (passed, failed).
runGroup :: String -> [Check] -> IO (Int, Int)
runGroup name checks = do
    let passed = length (filter (\(Check _ ok) -> ok) checks)
        failed = length checks - passed
    putStrLn
        (name
            ++ ": "
            ++ show passed
            ++ "/"
            ++ show (length checks)
            ++ " PASS"
            ++ (if failed > 0
                  then "  (" ++ show failed ++ " FAILED)"
                  else ""))
    mapM_
        (\(Check label ok) ->
            if not ok then putStrLn ("  FAIL: " ++ label) else return ())
        checks
    return (passed, failed)

-- | Count a Bool as 1 check.
one :: String -> Bool -> Check
one = Check

-- | Count how many of a list of Bools hold.
counting :: String -> [Bool] -> [Check]
counting name bs =
    [ Check (name ++ " (" ++ show good ++ "/" ++ show (length bs) ++ ")")
        (good == length bs)
    ]
  where
    good = length (filter id bs)

main :: IO ()
main = do
    putStrLn "S5 OmegaBoundary driver"
    putStrLn "Rust source: sovereign-boundary-lattice/src/lib.rs (pinned head 1071e10)"
    putStrLn "Rust fixtures NOT RUN (no cargo/rustc); vectors replayed from source."
    (p1, f1) <- runGroup "D1 tiling (Rust test_lattice_tiling)" tilingChecks
    (p2, f2) <-
        runGroup "D2 roundtrip 12288 (Rust test_roundtrip)" roundtripChecks
    (p3, f3) <- runGroup "D3 orbit partition (6x2048, disjoint)" partitionChecks
    (p4, f4) <-
        runGroup "D4 involution (apply twice == identity)" involutionChecks
    (p5, f5) <- runGroup "D5 prime-mask decode/product" primeMaskChecks
    (p6, f6) <- runGroup "D6 stage round-trip" stageChecks
    (p7, f7) <- runGroup "D7 determinism (run twice)" determinismChecks
    (p8, f8) <- runGroup "D8 seal verify + tamper" sealChecks
    (p9, f9) <- runGroup "D9 negative controls" negativeChecks
    let totalPass = p1 + p2 + p3 + p4 + p5 + p6 + p7 + p8 + p9
        totalFail = f1 + f2 + f3 + f4 + f5 + f6 + f7 + f8 + f9
    putStrLn
        ("TOTAL: "
            ++ show totalPass
            ++ " passed, "
            ++ show totalFail
            ++ " failed")
    case sampleSeal of
      Just h -> putStrLn ("sample seal (primemask:123456789): " ++ h)
      Nothing -> putStrLn "sample seal: UNAVAILABLE (stage failed)"
    if totalFail == 0
      then do
        putStrLn "S5 DRIVER: ALL PASS"
        exitSuccess
      else do
        hPutStrLn stderr "S5 DRIVER: FAILURES PRESENT"
        exitFailure

-- ── D1: Rust test_lattice_tiling ────────────────────────────
-- cert.total_elements == 12288, cert.is_free_action,
-- each orbit size == 2048.

tilingChecks :: [Check]
tilingChecks =
    case latticeCertificate of
      Left err -> [one ("certificate failed: " ++ err) False]
      Right cert ->
        [ one "total_elements == 12288" (certTotal cert == 12288)
        , one "is_free_action" (certIsFree cert)
        ]
            ++ [ one ("orbit size anchor " ++ show i ++ " == 2048")
                   (s == 2048)
               | (i, s) <- zip ([0 ..] :: [Int]) (certOrbitSizes cert)
               ]
            ++ [ one "exactly 6 orbit sizes"
                   (length (certOrbitSizes cert) == 6)
               ]

-- ── D2: Rust test_roundtrip ─────────────────────────────────
-- for i in 0..12288: from_index(i).to_index() == i.

roundtripChecks :: [Check]
roundtripChecks =
    counting
        "roundtrip from_index/to_index"
        [ case latticeFromIndex i of
            Left _ -> False
            Right e ->
                case latticeIndex e of
                  Left _ -> False
                  Right j -> j == i
        | i <- [0 .. latticeSize - 1]
        ]

-- ── D3: orbit partition ─────────────────────────────────────
-- Every lattice index lies in exactly one anchor orbit.

partitionChecks :: [Check]
partitionChecks =
    case traverse orbitOf anchors of
      Left err -> [one ("orbits failed: " ++ err) False]
      Right orbits ->
        counting
            "each index in exactly one orbit"
            [ length [ () | orbit <- orbits, e <- orbit, e == elemI ] == 1
            | i <- [0 .. latticeSize - 1]
            , let elemI = case latticeFromIndex i of
                            Right e -> e
                            Left _ -> LatticeElement (-1) (-1)
            ]

-- ── D4: involution ──────────────────────────────────────────
-- apply(apply(e, m), m) == e for mask 1365 (0b10101010101).

involutionChecks :: [Check]
involutionChecks =
    counting
        "apply twice with mask 1365 == identity"
        [ case urefApply e 1365 of
            Left _ -> False
            Right e1 ->
                case urefApply e1 1365 of
                  Left _ -> False
                  Right e2 -> e2 == e
        | i <- [0 .. latticeSize - 1]
        , let e = case latticeFromIndex i of
                    Right x -> x
                    Left _ -> LatticeElement (-1) (-1)
        ]

-- ── D5: prime-mask decode / exact product ───────────────────

primeMaskChecks :: [Check]
primeMaskChecks =
    [ one "decode primemask:0 == 0"
        (decodePrimeMaskPayload "primemask:0" == Right 0)
    , one "decode primemask:1 == 1"
        (decodePrimeMaskPayload "primemask:1" == Right 1)
    , one "decode primemask:max-u64"
        (decodePrimeMaskPayload "primemask:18446744073709551615"
            == Right 18446744073709551615)
    , one "decode rejects non-numeric"
        (isLeft (decodePrimeMaskPayload "primemask:abc"))
    , one "decode rejects overflow 2^64"
        (isLeft
            (decodePrimeMaskPayload "primemask:18446744073709551616"))
    , one "decode rejects leading zero"
        (isLeft (decodePrimeMaskPayload "primemask:007"))
    , one "decode rejects missing prefix"
        (isLeft (decodePrimeMaskPayload "123"))
    , one "decode rejects empty value"
        (isLeft (decodePrimeMaskPayload "primemask:"))
    , one "attached primes of mask 0b111 == [2,3,5]"
        (primeMaskPrimes 7 == [2, 3, 5])
    , one "exact product of mask 0b111 == 30"
        (primeMaskProductExact 7 == 30)
    , one "exact product of empty mask == 1"
        (primeMaskProductExact 0 == 1)
    , one "exact product of mask bit 0 == 2"
        (primeMaskProductExact 1 == 2)
    , one "attached primes of mask 0 == []"
        (primeMaskPrimes 0 == [])
    ]

-- ── D6: stage round-trip ────────────────────────────────────

sampleMasks :: [Integer]
sampleMasks = [0, 1, 7, 12287, 12288, 123456789, 18446744073709551615]

stageChecks :: [Check]
stageChecks =
    concatMap stageCheck sampleMasks
  where
    stageCheck mask =
        case boundaryStage
            (unsafeTestArtifact ("primemask:" ++ show mask)) of
          Left err ->
            [one ("stage primemask:" ++ show mask ++ " failed: " ++ show err)
                False]
          Right art ->
            let payload = artifactPayload art
             in [ one ("stage primemask:" ++ show mask ++ " decodes")
                    (isRight (decodeBoundaryPayload payload))
                , one ("stage primemask:" ++ show mask ++ " round-trips")
                    (case decodeBoundaryPayload payload of
                       Left _ -> False
                       Right bp -> encodeBoundaryPayload bp == payload)
                , one ("stage primemask:" ++ show mask ++ " seed matches mask mod 12288")
                    (case decodeBoundaryPayload payload of
                       Left _ -> False
                       Right bp ->
                         case latticeIndex (bpSeed bp) of
                           Left _ -> False
                           Right idx ->
                             idx
                               == fromInteger
                                   (mask `mod` toInteger latticeSize))
                ]

-- ── D7: determinism ─────────────────────────────────────────
-- Run the stage twice on the same input; payload and seal
-- must be bit-for-bit identical.

determinismChecks :: [Check]
determinismChecks = concatMap detCheck ([0, 123456789] :: [Integer])
  where
    detCheck mask =
        let run =
                boundaryStage
                    (unsafeTestArtifact ("primemask:" ++ show mask))
         in case (run, run) of
              (Right a1, Right a2) ->
                [ one ("determinism payload mask " ++ show mask)
                    (artifactPayload a1 == artifactPayload a2)
                , one ("determinism seal mask " ++ show mask)
                    (sealOf a1 == sealOf a2)
                ]
              _ -> [one ("determinism mask " ++ show mask ++ " stage failed") False]
    sealOf art =
        case decodeBoundaryPayload (artifactPayload art) of
          Left _ -> "DECODE-FAILED"
          Right bp -> boundarySealHash bp

-- ── D8: seal verify + tamper ────────────────────────────────

sealChecks :: [Check]
sealChecks =
    case boundaryPayloadFor 123456789 of
      Left err -> [one ("payload failed: " ++ err) False]
      Right bp ->
        let seal = boundarySeal bp
            tamperedArtifact = seal { sealArtifact = sealArtifact seal ++ "X" }
            tamperedHash = seal { sealHash = replicate 64 '0' }
         in [ one "seal verifies by recomputation" (verifySeal seal)
            , one "seal hash is 64 hex chars"
                (length (sealHash seal) == 64
                    && all isHex (sealHash seal))
            , one "tampered artifact rejected"
                (not (verifySeal tamperedArtifact))
            , one "corrupted seal hash rejected"
                (not (verifySeal tamperedHash))
            , one "seal stage id is 5" (sealStageId seal == 5)
            ]
  where
    isHex c =
        (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')

-- ── D9: negative controls ───────────────────────────────────
-- Each must be rejected by a real failure path.

negativeChecks :: [Check]
negativeChecks =
    [ one "N1 malformed prime-mask payload rejected"
        (isLeft
            (boundaryStage (unsafeTestArtifact "primemask:abc")))
    , one "N2 overflowing prime-mask payload rejected"
        (isLeft
            (boundaryStage
                (unsafeTestArtifact "primemask:18446744073709551616")))
    , one "N3 empty payload rejected"
        (isLeft (boundaryStage (unsafeTestArtifact "")))
    , one "N4 latticeFromIndex 12288 rejected"
        (isLeft (latticeFromIndex 12288))
    , one "N5 mkLatticeElement p=48 rejected"
        (isLeft (mkLatticeElement 48 0))
    , one "N6 mkLatticeElement b=256 rejected"
        (isLeft (mkLatticeElement 0 256))
    , one "N7 urefApply mask 2048 rejected"
        (isLeft (urefApply (LatticeElement 0 0) 2048))
    , one "N8 urefApply invalid element rejected"
        (isLeft (urefApply (LatticeElement 48 0) 0))
    , one "N9 tampered boundary payload (orbit) rejected"
        (case boundaryPayloadFor 123456789 of
           Left _ -> False
           Right bp ->
             let tampered =
                     encodeBoundaryPayload bp
                         `replaceOrbit` 0
              in isLeft (decodeBoundaryPayload tampered))
    , one "N10 tampered boundary payload (total) rejected"
        (case boundaryPayloadFor 123456789 of
           Left _ -> False
           Right bp ->
             let payload = encodeBoundaryPayload bp
                 tampered = replaceTotal payload
              in isLeft (decodeBoundaryPayload tampered))
    , one "N11 decode rejects bad version"
        (isLeft
            (decodeBoundaryPayload
                "boundary:v2|seed=0,0|anchor=0|orbit=0|total=12288|orbits=[2048,2048,2048,2048,2048,2048]|free=true"))
    , one "N12 orbitDistinctSize anchor 0 == 2048"
        (orbitDistinctSize (head anchors) == Right 2048)
    ]
  where
    -- Replace the orbit field value with 0 (or with a
    -- different value than the true one) in an encoded
    -- payload. The true orbit for mask 123456789 is
    -- non-zero for its seed, so forcing orbit=0 breaks
    -- the anchor/orbit relation and decode must reject.
    replaceOrbit :: String -> Int -> String
    replaceOrbit payload newOrbit =
        let (before, rest) = breakOn "|orbit=" payload
            (_, after) = breakOn "|" (drop (length "|orbit=") rest)
         in before ++ "|orbit=" ++ show newOrbit ++ after
    -- Replace the total field value with 12287.
    replaceTotal payload =
        let (before, rest) = breakOn "|total=" payload
            (_, after) = breakOn "|" (drop (length "|total=") rest)
         in before ++ "|total=12287" ++ after
    -- Split at the first occurrence of a needle.
    breakOn :: String -> String -> (String, String)
    breakOn needle s = go "" s
      where
        go acc [] = (reverse acc, [])
        go acc rest@(c : cs)
            | take (length needle) rest == needle = (reverse acc, rest)
            | otherwise = go (c : acc) cs

-- ── Helpers ─────────────────────────────────────────────────

isLeft :: Either a b -> Bool
isLeft (Left _) = True
isLeft _ = False

isRight :: Either a b -> Bool
isRight (Right _) = True
isRight _ = False

-- | The seal hash for the sample mask, for the report.
sampleSeal :: Maybe String
sampleSeal =
    case boundaryPayloadFor 123456789 of
      Left _ -> Nothing
      Right bp -> Just (boundarySealHash bp)
