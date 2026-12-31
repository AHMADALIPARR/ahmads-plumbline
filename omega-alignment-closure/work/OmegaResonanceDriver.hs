{-# LANGUAGE DataKinds #-}
-- | Driver for S3 sovereign-resonance-word (OmegaResonance).
-- Runs the Rust #[test] equivalents (the Rust tests were
-- READ, not executed: no cargo/rustc on the host), the
-- Clojure TRS recomputation checks, the stage mapping
-- checks, determinism, seal verification and negative
-- controls. Prints explicit PASS/FAIL counts and exits 0
-- only if every check passes. Base only.
module Main where

import OmegaCompiler
    ( artifactPayload
    , unsafeTestArtifact
    )
import OmegaResonance
    ( QPair (..)
    , PhiVal (..)
    , R96 (..)
    , biases
    , fib
    , fromLattice
    , goldilocksPrime
    , maxPayload
    , neutralWord
    , packWord
    , mkQPair
    , phiApprox
    , phiMul
    , phiNorm
    , phiPower
    , qApprox
    , phiShadow
    , resDecode
    , resEncode
    , resonanceStage
    , symbolSumExact
    , trsExact
    , trsNormExact
    , unpackWord
    , wordClass
    , wordFromField
    , wordPayload
    , wordToField
    )
import OmegaSeal (StageSeal (..), genesisSeal, sealHash, sealStage, verifySeal)
import System.Exit (exitFailure, exitSuccess)

-- | The native world image digest bound into seals (the
-- same digest OmegaCompiler.omegaWorldDigest holds; it is
-- private there, so it is restated here with its source).
worldDigest :: String
worldDigest =
    "c3e78ce0205adc2dbdcf715d16d8c0d60ace6232035403c14fea9636d5607834"

-- | One named check.
type Check = (String, Bool)

isLeft :: Either a b -> Bool
isLeft (Left _) = True
isLeft _ = False

isRight :: Either a b -> Bool
isRight (Right _) = True
isRight _ = False

-- | Exact rational literal (reduced by mkQPair).
q :: Integer -> Integer -> QPair
q = mkQPair

-- ── Rust differential: roundtrip vectors ────────────────────

roundtripVectors :: [(Int, Integer)]
roundtripVectors =
  [ (0, 0)
  , (95, 144115188075855871)
  , (0, 144115188075855871)
  , (95, 0)
  , (42, 123456789)
  , (1, 1)
  , (0, 1)
  , (95, 1)
  , (7, 72057594037927935)
  , (3, 72057594037927936)
  , (50, 99999999999999)
  , (96 - 1, 144115188075855870)
  ]

roundtripCheck :: (Int, Integer) -> Bool
roundtripCheck (cls, payload) =
    case packWord cls (fromInteger payload) of
      Left _ -> False
      Right w -> unpackWord w == (cls, fromInteger payload)

-- ── Rust differential: R96 distribution ─────────────────────

-- | Exhaustive: p in 0..47, b in 0..255; each class must
-- have exactly 128 elements (Rust test_r96_distribution).
r96Distribution :: Bool
r96Distribution =
    all
        (\c -> countClass c == 128)
        [0 .. 95]
  where
    countClass c =
        length
            [ ()
            | p <- [0 .. 47 :: Int]
            , b <- [0 .. 255 :: Int]
            , p * 2 + b `mod` 2 == c
            ]

-- ── Clojure TRS: expected exact values ──────────────────────

-- | Expected φ^n = (F(n), F(n-1)) for n = 0..10,
-- hardcoded vectors (independent of fib).
phiPowerVectors :: [(Int, Integer, Integer)]
phiPowerVectors =
  [ (0, 0, 1)
  , (1, 1, 0)
  , (2, 1, 1)
  , (3, 2, 1)
  , (4, 3, 2)
  , (5, 5, 3)
  , (6, 8, 5)
  , (7, 13, 8)
  , (8, 21, 13)
  , (9, 34, 21)
  , (10, 55, 34)
  ]

phiPowerCheck :: (Int, Integer, Integer) -> Bool
phiPowerCheck (n, a, b) =
    phiPower n == PhiVal (q a 1) (q b 1)

-- | Expected per-symbol exact sums, from resonance.clj:
-- ME = 41φ+25, AN = 183/5 φ + 113/5,
-- KI = 202/5 φ + 49/2, DINGIR = 282/5 φ + 347/10.
symbolExpected :: [(String, PhiVal)]
symbolExpected =
  [ ("ME", PhiVal (q 41 1) (q 25 1))
  , ("AN", PhiVal (q 183 5) (q 113 5))
  , ("KI", PhiVal (q 202 5) (q 49 2))
  , ("DINGIR", PhiVal (q 282 5) (q 347 10))
  ]

-- ── Stage checks ────────────────────────────────────────────

stageInput :: String
stageInput = "P:3:1,2,3"

-- | "P:3:1,2,3": class = 1 mod 96 = 1; payload =
-- 2*96^0 + 3*96^1 = 290; P(φ) = 1 + 2φ + 3φ²
-- = 1 + 2φ + 3(φ+1) = 5φ + 4.
stageExpectedWord :: (Int, Integer)
stageExpectedWord = (1, 290)

stageExpectedValue :: PhiVal
stageExpectedValue = PhiVal (q 5 1) (q 4 1)

runStage :: String -> Either String String
runStage input =
    case resonanceStage (unsafeTestArtifact input) of
      Left err -> Left (show err)
      Right art -> Right (artifactPayload art)

-- ── Checks ──────────────────────────────────────────────────

checks :: [Check]
checks =
    -- Rust test_neutral
    [ ("rust: NEUTRAL unpacks to (0,0)"
      , unpackWord neutralWord == (0, 0))
    -- Rust proptest roundtrip (deterministic vectors;
    -- the proptest itself was NOT run: no Rust toolchain)
    , ("rust: roundtrip 12 vectors (incl. boundaries)"
      , all roundtripCheck roundtripVectors)
    , ("rust: pack rejects class 96"
      , isLeft (packWord 96 0))
    , ("rust: pack rejects class -1"
      , isLeft (packWord (-1) 0))
    , ("rust: pack rejects payload 2^57"
      , isLeft (packWord 0 maxPayload))
    -- Rust test_r96_distribution
    , ("rust: R96 distribution, every class has 128 (exhaustive 48x256)"
      , r96Distribution)
    , ("rust: R96 from_lattice (0,0)=0"
      , fromLattice 0 0 == Right (R96 0))
    ]
    ++ r96SpotChecks
    ++ fieldChecks
    ++ phiChecks
    ++ trsChecks
    ++ stageChecks
    ++ sealChecks
    ++ negativeChecks

-- | R96 spot vectors + defect controls (D1: p >= 48
-- rejected; the Rust from_lattice does not check p).
r96SpotChecks :: [Check]
r96SpotChecks =
    [ ("rust: R96 from_lattice (0,1)=1", fromLattice 0 1 == Right (R96 1))
    , ("rust: R96 from_lattice (47,255)=95", fromLattice 47 255 == Right (R96 95))
    , ("rust: R96 from_lattice (47,0)=94", fromLattice 47 0 == Right (R96 94))
    , ("rust: R96 from_lattice (1,3)=3", fromLattice 1 3 == Right (R96 3))
    , ("rust-defect-D1: from_lattice p=48 rejected", isLeft (fromLattice 48 0))
    , ("rust-defect-D1: from_lattice p=200 rejected", isLeft (fromLattice 200 0))
    , ("rust-defect-D1: from_lattice b=256 rejected", isLeft (fromLattice 0 256))
    ]

fieldChecks :: [Check]
fieldChecks =
    [ ("rust: wordToField NEUTRAL = 0"
      , wordToField neutralWord == Right 0)
    , ("rust-defect-D2: wordToField rejects max word (>= P)"
      , case packWord 95 (maxPayload - 1) of
          Left _ -> False
          Right w -> isLeft (wordToField w))
    , ("rust-defect-D2: wordFromField rejects value 96 (class bits 96)"
      , isLeft (wordFromField 96))
    , ("rust-defect-D2: wordFromField rejects P (not canonical)"
      , isLeft (wordFromField goldilocksPrime))
    , ("rust: wordFromField 0 = NEUTRAL"
      , wordFromField 0 == Right neutralWord)
    , ("rust: field roundtrip pack(5,1000)"
      , case packWord 5 1000 of
          Left _ -> False
          Right w ->
              case wordToField w of
                Left _ -> False
                Right f -> wordFromField f == Right w)
    ]

phiChecks :: [Check]
phiChecks =
    [ ("phi: phi^2 = phi + 1"
      , phiMul (phiPower 1) (phiPower 1) == PhiVal (q 1 1) (q 1 1))
    , ("phi: phi^n = F(n)phi + F(n-1) for n=0..10"
      , all phiPowerCheck phiPowerVectors)
    , ("phi: fib 0..10 = 0,1,1,2,3,5,8,13,21,34,55"
      , map fib [0 .. 10] == [0, 1, 1, 2, 3, 5, 8, 13, 21, 34, 55])
    , ("phi: sigma(phi) = 1 - phi, approx -1/phi"
      , abs (phiApprox (phiShadow (PhiVal (q 1 1) (q 0 1))) - (-1 / phiDouble)) < 1e-12)
    , ("phi: norm identity N(3phi+2) = -9+6+4 = 1"
      , phiNorm (PhiVal (q 3 1) (q 2 1)) == q 1 1)
    , ("phi: norm identity N(2phi+5) = -4+10+25 = 31"
      , phiNorm (PhiVal (q 2 1) (q 5 1)) == q 31 1)
    , ("phi: phi^(-1) = phi - 1"
      , phiPower (-1) == PhiVal (q 1 1) (q (-1) 1))
    , ("phi: phi^(-2) = 2 - phi"
      , phiPower (-2) == PhiVal (q (-1) 1) (q 2 1))
    ]
  where
    phiDouble = (1 + sqrt 5) / 2 :: Double

trsChecks :: [Check]
trsChecks =
    [ ("clojure: per-symbol exact sums match resonance.clj"
      , all
          (\(name, expected) ->
              case lookup name biases of
                Nothing -> False
                Just bias -> symbolSumExact bias == expected)
          symbolExpected)
    , ("clojure: TRS exact = 872/5 phi + 534/5 (174.4phi + 106.8)"
      , trsExact == PhiVal (q 872 5) (q 534 5))
    , ("clojure: |TRS approx - 388.985128| < 1e-6"
      , abs (phiApprox trsExact - 388.985128) < 1e-6)
    , ("clojure: norm N(TRS) exact = -1916/5 = -383.2"
      , trsNormExact == q (-1916) 5)
    , ("clojure: norm via shadow product agrees (double, < 1e-9)"
      , abs (phiApprox trsExact * phiApprox (phiShadow trsExact)
             - qApprox trsNormExact) < 1e-9)
    ]

stageChecks :: [Check]
stageChecks =
    [ ("stage: P:3:1,2,3 succeeds and decodes to class 1, payload 290, value 5phi+4"
      , case runStage stageInput of
          Left _ -> False
          Right payload ->
              case resDecode payload of
                Left _ -> False
                Right (w, v) ->
                    (wordClass w, fromIntegral (wordPayload w) :: Integer)
                        == stageExpectedWord
                        && v == stageExpectedValue)
    , ("stage: P:1:5 -> class 5, payload 0, value 5"
      , case runStage "P:1:5" of
          Left _ -> False
          Right payload ->
              case resDecode payload of
                Left _ -> False
                Right (w, v) ->
                    unpackWord w == (5, 0) && v == PhiVal (q 0 1) (q 5 1))
    , ("stage: resEncode/resDecode round-trip on P:4:2,-3,0,7"
      , case runStage "P:4:2,-3,0,7" of
          Left _ -> False
          Right payload ->
              case resDecode payload of
                Left _ -> False
                Right (w, v) -> resEncode w v == payload)
    , ("stage: determinism, two runs on P:3:1,2,3 identical"
      , runStage stageInput == runStage stageInput)
    ]

sealChecks :: [Check]
sealChecks =
    [ ("seal: sealStage 3 verifies by recomputation"
      , case runStage stageInput of
          Left _ -> False
          Right payload ->
              verifySeal
                  (sealStage 3 genesisSeal payload "resonanceStage:PASS" 1 worldDigest))
    , ("seal: seal hash is 64 lowercase hex"
      , case runStage stageInput of
          Left _ -> False
          Right payload ->
              let h = sealHash (sealStage 3 genesisSeal payload "resonanceStage:PASS" 1 worldDigest)
               in length h == 64 && all (\c -> (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')) h)
    , ("seal: determinism, two seals identical"
      , case (runStage stageInput, runStage stageInput) of
          (Right p1, Right p2) ->
              sealHash (sealStage 3 genesisSeal p1 "resonanceStage:PASS" 1 worldDigest)
                  == sealHash (sealStage 3 genesisSeal p2 "resonanceStage:PASS" 1 worldDigest)
          _ -> False)
    , ("seal: corrupted seal rejected"
      , case runStage stageInput of
          Left _ -> False
          Right payload ->
              let seal = sealStage 3 genesisSeal payload "resonanceStage:PASS" 1 worldDigest
                  bad = seal { sealHash = corrupt (sealHash seal) }
               in not (verifySeal bad))
    , ("seal: tampered artifact rejected"
      , case runStage stageInput of
          Left _ -> False
          Right payload ->
              let seal = sealStage 3 genesisSeal payload "resonanceStage:PASS" 1 worldDigest
                  bad = seal { sealArtifact = payload ++ "X" }
               in not (verifySeal bad))
    ]
  where
    corrupt [] = []
    corrupt (c : rest) = (if c == 'a' then 'b' else 'a') : rest

negativeChecks :: [Check]
negativeChecks =
    [ ("neg: P:3:1,2 rejected (count mismatch)"
      , isLeft (runStage "P:3:1,2"))
    , ("neg: P:x:1 rejected (bad n)"
      , isLeft (runStage "P:x:1"))
    , ("neg: P:0: rejected (empty polynomial)"
      , isLeft (runStage "P:0:"))
    , ("neg: X:1:5 rejected (bad tag)"
      , isLeft (runStage "X:1:5"))
    , ("neg: P:2:1,abc rejected (bad coefficient)"
      , isLeft (runStage "P:2:1,abc"))
    , ("neg: non-canonical res encoding 4/2 rejected"
      , isLeft (resDecode "R:0:4/2:0/1:approx=2.0"))
    , ("neg: res encoding with wrong approx rejected"
      , isLeft (resDecode "R:0:0/1:5/1:approx=999.0"))
    , ("neg: res encoding with leading-zero word rejected"
      , isLeft (resDecode "R:007:0/1:5/1:approx=5.0"))
    , ("neg: res encoding with zero denominator rejected"
      , isLeft (resDecode "R:0:1/0:5/1:approx=5.0"))
    ]

-- ── Main ────────────────────────────────────────────────────

main :: IO ()
main = do
    putStrLn "S3 sovereign-resonance-word — OmegaResonance driver"
    putStrLn "Rust #[test] cases READ, not executed (no cargo/rustc on host)."
    putStrLn ("  TRS exact  = " ++ show trsExact)
    putStrLn ("  TRS approx = " ++ show (phiApprox trsExact) ++ " (canon 388.985128)")
    putStrLn ("  Norm exact = " ++ show trsNormExact ++ " = " ++ show (qApprox trsNormExact))
    case runStage stageInput of
      Left err -> putStrLn ("  stage P:3:1,2,3 FAILED: " ++ err)
      Right payload -> do
        putStrLn ("  stage P:3:1,2,3 -> " ++ payload)
        let seal = sealStage 3 genesisSeal payload "resonanceStage:PASS" 1 worldDigest
        putStrLn ("  seal (stage 3) = " ++ sealHash seal)
    let results = checks
        passed = length (filter snd results)
        total = length results
    mapM_
        (\(name, ok) -> putStrLn ((if ok then "  PASS " else "  FAIL ") ++ name))
        results
    putStrLn ("== " ++ show passed ++ "/" ++ show total ++ " checks passed ==")
    if passed == total then exitSuccess else exitFailure
