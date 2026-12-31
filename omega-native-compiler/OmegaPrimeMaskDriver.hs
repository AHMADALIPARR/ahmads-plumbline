{-# LANGUAGE DataKinds #-}
-- | S4 sovereign-prime-mask driver: differential tests against
-- the Rust source's expected values (read from the source, NOT
-- executed -- no cargo/rustc on the host), round-trip and
-- determinism checks, seal verification, and negative controls.
-- Prints explicit PASS/FAIL counts and exits 0 only if every
-- check passes. Base only.
module Main (main) where

import Data.Ratio ((%))
import OmegaCompiler (Artifact, Phase (Resonance), artifactPayload, unsafeTestArtifact)
import OmegaPrimeMask
    ( MaskedResonance (..)
    , PrimeMask (..)
    , clearPrime
    , countOnes
    , decodeResonance
    , emptyMask
    , fullMask
    , isPrimeSet
    , maskAnd
    , maskBits
    , maskDecode
    , maskEncode
    , maskNot
    , maskOr
    , maskProduct
    , maskResonance
    , maskValue
    , maskWithPrime
    , p64
    , primeMaskSeal
    , primeMaskStage
    , primeValue
    , setPrime
    , stageMask
    , stagePrimeList
    , unmaskResonance
    , unmaskWithPrime
    )
import OmegaSeal (StageSeal (..), sealHash, verifySeal)
import System.Exit (exitFailure, exitSuccess)

-- | One check: a name and whether it passed.
type Check = (String, Bool)

-- | Run the checks, print them, exit 0 iff all pass.
main :: IO ()
main = do
    let checks = differential ++ roundTrip ++ stageChecks ++ determinism ++ sealChecks ++ negative
    mapM_ printCheck checks
    let passed = length (filter snd checks)
        failed = length checks - passed
    putStrLn ("TOTAL: " ++ show passed ++ " passed, " ++ show failed ++ " failed, out of " ++ show (length checks))
    putStrLn ("NEGATIVE_CONTROLS: " ++ show (length (filter snd negative)) ++ " rejected out of " ++ show (length negative))
    if failed == 0 then exitSuccess else exitFailure
  where
    printCheck (name, ok) =
        putStrLn ((if ok then "PASS " else "FAIL ") ++ name)

-- ── Differential tests: expected values read from the Rust ──
-- source (lib.rs). The Rust tests were NOT RUN (no cargo/rustc);
-- these are the same values the Rust code defines.

differential :: [Check]
differential =
    [ ("diff:p64-length-64", length p64 == 64)
    , ("diff:p64-first-2", head p64 == 2)
    , ("diff:p64-last-311", last p64 == 311)
    , ("diff:p64-index10-31", p64 !! 10 == 31)
    , ("diff:p64-index24-97", p64 !! 24 == 97)
    , ("diff:p64-index32-137", p64 !! 32 == 137)
    , ("diff:primeValue-0-is-2", primeValue 0 == Just 2)
    , ("diff:primeValue-63-is-311", primeValue 63 == Just 311)
    , ("diff:primeValue-64-is-Nothing-correction-C-PM2", primeValue 64 == Nothing)
    , ("diff:primeValue-neg-is-Nothing", primeValue (-1) == Nothing)
    , ("diff:empty-mask-bits-0", maskBits emptyMask == 0)
    , ("diff:full-mask-bits-2^64-1", maskBits fullMask == 18446744073709551615)
    , ("diff:countOnes-empty-0", countOnes emptyMask == 0)
    , ("diff:countOnes-full-64", countOnes fullMask == 64)
    , ("diff:countOnes-stageMask-25", countOnes stageMask == 25)
    , ("diff:stageMask-bits-2^25-1", maskBits stageMask == 33554431)
    , ("diff:stagePrimeList-25-primes-below-100", stagePrimeList == [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61, 67, 71, 73, 79, 83, 89, 97])
    , ("diff:product-empty-1", maskProduct emptyMask == 1)
    , ("diff:product-bit0-2", maskProduct (mustSet 0 emptyMask) == 2)
    , ("diff:product-bits01-6", maskProduct (mustSet 1 (mustSet 0 emptyMask)) == 6)
    , ("diff:product-bits012-30", maskProduct (mustSet 2 (mustSet 1 (mustSet 0 emptyMask))) == 30)
    , ("diff:product-exact-no-wrap", maskProduct fullMask > 2 ^ (128 :: Int))
    , ("diff:maskNot-empty-is-full", maskNot emptyMask == fullMask)
    , ("diff:maskNot-full-is-empty", maskNot fullMask == emptyMask)
    , ("diff:set-then-isPrimeSet", maybe False (flip isPrimeSet 5) (setPrime 5 emptyMask))
    , ("diff:clear-then-not-isPrimeSet", maybe False (not . flip isPrimeSet 5) (clearPrime 5 (mustSet 5 emptyMask)))
    , ("diff:set-64-is-Nothing-correction-C-PM1", setPrime 64 emptyMask == Nothing)
    , ("diff:clear-64-is-Nothing-correction-C-PM1", clearPrime 64 emptyMask == Nothing)
    , ("diff:isPrimeSet-64-is-False", not (isPrimeSet fullMask 64))
    , ("diff:proptest-and-or-xor-pair1", andOrXorProp 0 0)
    , ("diff:proptest-and-or-xor-pair2", andOrXorProp 18446744073709551615 12345)
    , ("diff:proptest-and-or-xor-pair3", andOrXorProp 12297829382473034410 6148914691236517205)
    , ("diff:proptest-and-or-xor-pair4", andOrXorProp 123456789 987654321)
    , ("diff:proptest-and-or-xor-pair5", andOrXorProp 9876543210987654321 1234567890123456789)
    ]
  where
    -- The Rust proptest: a & b | a & ~b == a.
    andOrXorProp :: Integer -> Integer -> Bool
    andOrXorProp a b =
        let ma = PrimeMask a
            mb = PrimeMask b
         in maskOr (maskAnd ma mb) (maskAnd ma (maskNot mb)) == ma

-- | Set a prime bit, crashing the driver with a clear message
-- if the (in-range, test-fixed) index is rejected. Only used
-- on fixed in-range indices in the differential tests.
mustSet :: Int -> PrimeMask -> PrimeMask
mustSet k mask =
    case setPrime k mask of
      Just m -> m
      Nothing -> error ("mustSet: in-range index rejected: " ++ show k)

-- ── Round-trip: mask then unmask returns the original ───────

roundTrip :: [Check]
roundTrip =
    [ ("rt:value-0-mask311", roundTripValue 311 0)
    , ("rt:value-1000-mask311", roundTripValue 311 1000)
    , ("rt:value-negative-mask311", roundTripValue 311 (-7))
    , ("rt:value-large-mask311", roundTripValue 311 123456789012345678901234567890)
    , ("rt:value-mask2", roundTripValue 2 42)
    , ("rt:value-mask97", roundTripValue 97 (-999999))
    , ("rt:mask-deterministic-fixed-prime", maskWithPrime 311 1000 == maskWithPrime 311 1000)
    , ("rt:different-primes-different-masks", maskWithPrime 311 1000 /= maskWithPrime 307 1000)
    , ("rt:wrong-prime-unmask-differs", wrongPrimeDiffers 311 307 1000)
    , ("rt:wrong-mask-unmask-differs", wrongMaskDiffers stageMask (mustSet 0 emptyMask) (872 % 5))
    , ("rt:resonance-round-trip", resonanceRoundTrip (872 % 5, 534 % 5))
    , ("rt:resonance-round-trip-negative", resonanceRoundTrip ((-7) % 3, 5 % 2))
    , ("rt:resonance-round-trip-zero", resonanceRoundTrip (0 % 1, 0 % 1))
    , ("rt:resonance-round-trip-large", resonanceRoundTrip (12345678901234567890 % 7, (-987654321) % 11))
    , ("rt:maskEncode-decode-round-trip", encodeDecodeRoundTrip (872 % 5, 534 % 5))
    ]
  where
    roundTripValue :: Integer -> Integer -> Bool
    roundTripValue prime x =
        case maskWithPrime prime x of
          Just masked -> unmaskWithPrime prime masked == Just x
          Nothing -> False
    wrongPrimeDiffers :: Integer -> Integer -> Integer -> Bool
    wrongPrimeDiffers pRight pWrong x =
        case (maskWithPrime pRight x, maskWithPrime pRight x) of
          (Just masked, _) -> unmaskWithPrime pWrong masked /= Just x
          _ -> False
    wrongMaskDiffers :: PrimeMask -> PrimeMask -> Rational -> Bool
    wrongMaskDiffers rightMask wrongMask r =
        let masked = maskResonance rightMask (r, r)
         in case unmaskResonance masked {mrMask = wrongMask} of
              Just (a, _) -> a /= r
              Nothing -> False
    resonanceRoundTrip :: (Rational, Rational) -> Bool
    resonanceRoundTrip pair =
        unmaskResonance (maskResonance stageMask pair) == Just pair
    encodeDecodeRoundTrip :: (Rational, Rational) -> Bool
    encodeDecodeRoundTrip pair =
        case maskDecode (maskEncode (maskResonance stageMask pair)) of
          Just mr -> unmaskResonance mr == Just pair
          Nothing -> False

-- ── Stage function checks ───────────────────────────────────

stageChecks :: [Check]
stageChecks =
    [ ("stage:valid-resonance-succeeds", isRight stageOut)
    , ("stage:payload-prefix-PM", take 3 payload == "PM:")
    , ("stage:payload-mask-bits-33554431", payloadMaskBits == Just 33554431)
    , ("stage:payload-decodes-and-unmasks-to-input", stageRoundTrip)
    , ("stage:negative-numerator-input", stageNegativeNumerator)
    , ("stage:decodeResonance-normalizes-2/4-to-1/2", decodeResonance "R:2/4:6/8" == Just (1 % 2, 3 % 4))
    , ("stage:decodeResonance-rejects-empty", decodeResonance "" == Nothing)
    , ("stage:decodeResonance-rejects-bad-prefix", decodeResonance "X:1/2:3/4" == Nothing)
    , ("stage:decodeResonance-rejects-zero-denominator", decodeResonance "R:1/0:3/4" == Nothing)
    , ("stage:decodeResonance-rejects-negative-denominator", decodeResonance "R:1/-2:3/4" == Nothing)
    , ("stage:decodeResonance-rejects-non-numeric", decodeResonance "R:a/b:3/4" == Nothing)
    , ("stage:decodeResonance-rejects-missing-field", decodeResonance "R:1/2" == Nothing)
    ]
  where
    inputArtifact :: Artifact 'Resonance
    inputArtifact = unsafeTestArtifact "R:1744/10:1068/10"
    stageOut = primeMaskStage inputArtifact
    isRight :: Either e a -> Bool
    isRight (Right _) = True
    isRight _ = False
    payload :: String
    payload =
        case stageOut of
          Right art -> artifactPayload art
          Left _ -> ""
    payloadMaskBits :: Maybe Integer
    payloadMaskBits =
        case maskDecode payload of
          Just mr -> Just (maskBits (mrMask mr))
          Nothing -> Nothing
    stageRoundTrip :: Bool
    stageRoundTrip =
        case maskDecode payload of
          Just mr -> unmaskResonance mr == Just (872 % 5, 534 % 5)
          Nothing -> False
    stageNegativeNumerator :: Bool
    stageNegativeNumerator =
        case primeMaskStage (unsafeTestArtifact "R:-7/3:5/2") of
          Right art ->
            case maskDecode (artifactPayload art) of
              Just mr -> unmaskResonance mr == Just ((-7) % 3, 5 % 2)
              Nothing -> False
          Left _ -> False

-- ── Determinism: same input twice, bit-for-bit ──────────────

determinism :: [Check]
determinism =
    [ ("det:stage-twice-identical-payload", payload1 == payload2)
    , ("det:seal-twice-identical-hash", sealHash1 == sealHash2)
    , ("det:maskValue-twice-identical", maskValue stageMask 872 == maskValue stageMask 872)
    ]
  where
    inputArtifact :: Artifact 'Resonance
    inputArtifact = unsafeTestArtifact "R:1744/10:1068/10"
    runStage :: String
    runStage =
        case primeMaskStage inputArtifact of
          Right art -> artifactPayload art
          Left _ -> ""
    payload1 = runStage
    payload2 = runStage
    sealHash1 = maybe "" sealHash (primeMaskSeal payload1)
    sealHash2 = maybe "" sealHash (primeMaskSeal payload2)

-- ── Seal checks ─────────────────────────────────────────────

sealChecks :: [Check]
sealChecks =
    [ ("seal:primeMaskSeal-returns-seal", sealMaybe /= Nothing)
    , ("seal:seal-verifies-by-recomputation", maybe False verifySeal sealMaybe)
    , ("seal:seal-hash-is-64-hex", maybe False (\s -> length (sealHash s) == 64 && all isHex (sealHash s)) sealMaybe)
    , ("seal:seal-stage-id-is-4", maybe False (\s -> sealStageId s == 4) sealMaybe)
    ]
  where
    payload :: String
    payload =
        case primeMaskStage (unsafeTestArtifact "R:1744/10:1068/10") of
          Right art -> artifactPayload art
          Left _ -> ""
    sealMaybe = primeMaskSeal payload
    isHex :: Char -> Bool
    isHex c = (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')

-- ── Negative controls: each must be rejected by a real ──────
-- failure path (Nothing / Left / False on verification).

negative :: [Check]
negative =
    [ ("neg:malformed-resonance-payload-rejected", isLeft (primeMaskStage (unsafeTestArtifact "not-a-resonance")))
    , ("neg:zero-denominator-resonance-rejected", isLeft (primeMaskStage (unsafeTestArtifact "R:1/0:3/4")))
    , ("neg:unmask-wrong-prime-differs", wrongPrimeDiffers)
    , ("neg:unmask-wrong-mask-differs", wrongMaskDiffers)
    , ("neg:corrupted-seal-artifact-rejected", tamperedArtifactRejected)
    , ("neg:corrupted-seal-hash-rejected", tamperedHashRejected)
    , ("neg:primeCSV-mismatch-rejected", primeCSVMismatchRejected)
    , ("neg:out-of-range-prime-index-rejected", primeValue 64 == Nothing && setPrime 64 emptyMask == Nothing)
    , ("neg:non-prime-key-rejected", maskWithPrime 4 1000 == Nothing)
    , ("neg:mask-out-of-range-rejected", maskDecode "PM:18446744073709551616:2:1/1:1/1" == Nothing)
    ]
  where
    isLeft :: Either e a -> Bool
    isLeft (Left _) = True
    isLeft _ = False
    wrongPrimeDiffers :: Bool
    wrongPrimeDiffers =
        case maskWithPrime 311 1000 of
          Just masked -> unmaskWithPrime 307 masked /= Just 1000
          Nothing -> False
    wrongMaskDiffers :: Bool
    wrongMaskDiffers =
        let masked = maskResonance stageMask (872 % 5, 534 % 5)
         in case unmaskResonance masked {mrMask = mustSet 0 emptyMask} of
              Just (a, _) -> a /= 872 % 5
              Nothing -> False
    tamperedArtifactRejected :: Bool
    tamperedArtifactRejected =
        case primeMaskSeal stagePayload of
          Just sealed -> not (verifySeal sealed {sealArtifact = stagePayload ++ "!"})
          Nothing -> False
    tamperedHashRejected :: Bool
    tamperedHashRejected =
        case primeMaskSeal stagePayload of
          Just sealed ->
            let h = sealHash sealed
                badHash = (if head h == '0' then '1' else '0') : tail h
             in not (verifySeal sealed {sealHash = badHash})
          Nothing -> False
    primeCSVMismatchRejected :: Bool
    primeCSVMismatchRejected =
        case maskDecode (maskEncode (maskResonance stageMask (872 % 5, 534 % 5))) of
          Just mr ->
            let encoded = maskEncode mr
                -- Replace the prime list with a wrong one (drop the
                -- last prime) and require rejection.
                wrong = replacePrimeList encoded
             in maskDecode wrong == Nothing
          Nothing -> False
    replacePrimeList :: String -> String
    replacePrimeList encoded =
        case break (== ':') (drop 3 encoded) of
          (maskS, ':' : rest) ->
            case break (== ':') rest of
              (_, ':' : tailParts) -> "PM:" ++ maskS ++ ":2,3:" ++ tailParts
              _ -> encoded
          _ -> encoded
    stagePayload :: String
    stagePayload =
        case primeMaskStage (unsafeTestArtifact "R:1744/10:1068/10") of
          Right art -> artifactPayload art
          Left _ -> ""
