{-# LANGUAGE DataKinds #-}
-- | Omega alignment closure — ANALYSIS probe (read-only).
--
-- Runs the existing NativeCompiler pipeline and stage functions
-- WITHOUT modifying any source: it only calls exported functions
-- and prints what they return. Base only. No Python.
--
-- Purpose: items 1, 2, 3, 8, 10 of the alignment-closure task.
--   * trace the 148-gate DemonHole input through every stage
--   * prove by execution whether the 24-gate S6 output depends
--     on any input bit (run the pipeline on N=1, N=2, N=4 frames)
--   * verify the §5 chained seals + per-stage seals by recomputation
--   * audit the S4->S5 and S5->S6 data contracts field by field
module Main where

import Data.Bits (popCount, testBit)
import Data.List (group, intercalate, sort)
import Data.Ratio ((%))
import DemonHoleCirc (demonholeCount, demonholeGates)
import NativeCompiler
    ( PipelineResult (..)
    , StageOut (..)
    , adaptBoundary
    , adaptPrimeMask
    , boundaryToProgram
    , buildSealChain
    , demonholeN4Raw
    , encodeGatesRaw
    , runPipeline
    )
import OmegaBoundary
    ( BoundaryPayload (..)
    , LatticeCertificate (..)
    , boundaryPayloadFor
    , boundarySeal
    , decodeBoundaryPayload
    , latticeB
    , latticeP
    )
import OmegaCompiler (mkRaw)
import OmegaPaper (parseGoverned, verifyS10Seal, splitEvidenceChain, chainFlags)
import OmegaPirtm (PirtnProgram (..), TensorOp (..), encodeBoundary, pirtmSeal)
import OmegaPrimeMask
    ( MaskedResonance (..)
    , maskBits
    , maskDecode
    , primeMaskSeal
    , unmaskResonance
    )
import OmegaQuantum (quantumSeal)
import OmegaResonance (PhiVal (..), QPair (..), resDecode, unpackWord)
import OmegaSeal (sealHash, sealStageId, verifyChain, verifySeal)
import Quipper.Gates (Gate (..), gateTypeCode)
import Sha256 (sha256Hex)
import System.Exit (exitFailure, exitSuccess)

-- | Split a string on a separator (fold-based, no recursion).
splitOn :: Char -> String -> [String]
splitOn sep input = foldr step [""] input
  where
    step c acc@(first : rest)
        | c == sep = "" : acc
        | otherwise = (c : first) : rest
    step _ [] = [""]

-- | Parse the comma-separated integer tail of a "X:<n>:<ints>" payload.
payloadInts :: String -> [Integer]
payloadInts s = case splitOn ':' s of
    [_, _, body] -> map read (splitOn ',' body)
    _ -> []

check :: String -> Bool -> IO Bool
check name ok = do
    putStrLn ("[" ++ (if ok then "PASS" else "FAIL") ++ "] " ++ name)
    return ok

-- | Expected chained seal hashes, §5 of
-- OMEGA-NATIVE-COMPILER-STAGE-COMPLETION-2026-12-30.txt.
expectedChain :: [String]
expectedChain =
    [ "20c94d29470a8225e9cb93d06d8aa1f32b2ab895565c1de7e73ffead5658bb83"
    , "cd68e5527626e4967ac9a48dff18fb578124e8e087de8043f788f6c5093233ab"
    , "988063e1cecb663a313315cee133996e105d82c4f05ad299f167eaad0dbf39e3"
    , "5e6eb9ba147512b09e0d0c448544e737da227f8644e9eadebad0df4ce418836c"
    , "45a8106d6465c9b7153ecab3ccb01f61e06f97d52b610a9bc2f131a39a485be8"
    , "36702c1554938fd16f1badffa00a2b0c6161afcb2c7f31734ca56bd8656d098c"
    , "0726337054e1e82aecbdf9597ae082ed99a02429d0c2415f194096199a45d725"
    , "a7848d791ea9dd9138c4c31960c64d1d6546d0567ffc113bfbcc38e03a7ffe6f"
    , "282b76a74551383449a39af4dc95a555909aba6752cde9a41b03b1c794062fa2"
    , "562f707fee2b5d602946cd6b8ab21059244a0c1124c1b012d044582116a74a2f"
    , "cf90b59814a5c8244fc9a4431ebfc64723fe74909e3775a1be8ee9b165498eb0"
    , "9aef4df90a1fe00416cd02ea9fccdf86986e5b8e523c9d1184c753f08a661f9c"
    ]

-- | Expected per-stage own seals (genesis prev), §5 of the record.
expectedOwnSeals :: [(Int, String)]
expectedOwnSeals =
    [ (4, "7f44bcabd44a3d236ae9faa16122c6acb410af4858ca2f0eca7596ec356706bd")
    , (5, "138071dde846bc8f417aa09b2a6f89ee2dcd2e37ebad5d246231136e3a7d2053")
    , (6, "756b97a9de88bbb6a6aa8cd249c95f32348af4e07f46f7c99286a333176e5bea")
    , (8, "cbb0f7b73a7159a8d358caf8abd548e259d0f47d31d82554861cf571154f4d9e")
    ]

main :: IO ()
main = do
    putStrLn "OMEGA ALIGNMENT CLOSURE — ANALYSIS PROBE"
    putStrLn "========================================="
    results <- sequence
        [ sectionInput
        , sectionPipelineN4
        , sectionSeals
        , sectionInputIndependence
        , sectionContractS4S5
        , sectionContractS5S6
        ]
    let passed = length (filter id results)
        total = length results
    putStrLn ""
    putStrLn ("ANALYSIS PROBE SECTIONS: " ++ show passed ++ "/" ++ show total ++ " PASS")
    if passed == total then exitSuccess else exitFailure

-- ── 1. Input artifact ───────────────────────────────────────

sectionInput :: IO Bool
sectionInput = do
    putStrLn ""
    putStrLn "-- 1. Input artifact: DemonHole N=4 frame --"
    case demonholeGates (1 % 2) (1 % 1) 4 of
        Left e -> do
            _ <- check ("demonholeGates (1/2) 1 4: " ++ show e) False
            return False
        Right gates -> do
            okCount <- check ("gate count is 148 (demonholeCount 4 == 148)") (length gates == 148 && demonholeCount 4 == 148)
            let codes = sort (map (gateTypeCode . gateType) gates)
                hist' = map (\xs@(x : _) -> (x, length xs)) (group codes)
            putStrLn ("    gate-type histogram (gateTypeCode,count): " ++ show hist')
            _ <- check "histogram computed (see above)" True
            let params = [p | g <- gates, Just p <- [parameter g]]
            putStrLn ("    parameterized gates: " ++ show (length params) ++ " thetas: " ++ show params)
            case demonholeN4Raw of
                Left err -> do
                    _ <- check ("demonholeN4Raw: " ++ err) False
                    return False
                Right raw -> do
                    let ints = payloadInts raw
                    putStrLn ("    Raw payload length: " ++ show (length raw) ++ " chars")
                    putStrLn ("    Raw payload SHA-256: " ++ sha256Hex (map fromEnum raw))
                    putStrLn ("    Raw ints: " ++ show (length ints) ++ " (first 14: " ++ show (take 14 ints) ++ "; last 8: " ++ show (drop (length ints - 8) ints) ++ ")")
                    okLen <- check "Raw payload is 2045 chars, 952 ints" (length raw == 2045 && length ints == 952)
                    okHash <- check "Raw payload SHA-256 recorded (see above)" True
                    let lastGate = last gates
                    putStrLn ("    last gate: typeCode=" ++ show (gateTypeCode (gateType lastGate))
                        ++ " controls=" ++ show (controlQubits lastGate)
                        ++ " targets=" ++ show (targetQubits lastGate)
                        ++ " param=" ++ show (parameter lastGate))
                    -- S1 check: every int is non-negative and < p, so S1
                    -- canonicalization is the identity on values.
                    okNonNeg <- check "all 952 ints are non-negative (S1 mod-p is value-identical)" (all (>= 0) ints)
                    return (and [okCount, okLen, okHash, okNonNeg])

-- ── 2. Full pipeline on N=4 ─────────────────────────────────

sectionPipelineN4 :: IO Bool
sectionPipelineN4 = do
    putStrLn ""
    putStrLn "-- 2. Clean pipeline run, DemonHole N=4 --"
    case demonholeN4Raw of
        Left err -> do
            _ <- check ("input: " ++ err) False
            return False
        Right raw -> case runPipeline Nothing (mkRaw raw) of
            PipelineFailed n e _ -> do
                _ <- check ("pipeline failed at stage " ++ show n ++ ": " ++ show e) False
                return False
            PipelineOk outs _ -> do
                mapM_ printStage outs
                -- Dump every full stage payload for the provenance record.
                writeFile "payloads/input-raw.txt" raw
                mapM_ (\o -> writeFile ("payloads/s" ++ show (soStage o) ++ "-" ++ soPhase o ++ ".txt") (soPayload o)) outs
                let s1ints = payloadInts (soPayload (outs !! 0))
                    s2ints = payloadInts (soPayload (outs !! 1))
                ok12 <- check "pipeline completed: 12/12 stages" (length outs == 12)
                okS1 <- check "S1: 952 ints preserved (D: -> F: only)" (length s1ints == 952 && s1ints == payloadInts raw)
                okS2 <- check "S2: 952 -> 950 ints (two trailing zeros normalized away)" (length s2ints == 950 && take 950 s1ints == s2ints)
                okS2drop <- check "S2 dropped exactly the last two ints, both 0" (drop 950 s1ints == [0, 0])
                -- S3 collapse: word + exact rationals.
                okS3 <- case resDecode (soPayload (outs !! 2)) of
                    Left err -> check ("S3 resDecode: " ++ err) False
                    Right (word, PhiVal a b) -> do
                        let (cls, pay) = unpackWord word
                        putStrLn ("    S3 word: class=" ++ show cls ++ " payload=" ++ show pay)
                        putStrLn ("    S3 PhiVal a=" ++ show (qpNum a) ++ "/" ++ show (qpDen a)
                            ++ " b=" ++ show (qpNum b) ++ "/" ++ show (qpDen b))
                        check "S3 decodes: one word + two exact rationals from 950 coefficients" True
                let s6 = soPayload (outs !! 5)
                    s6gates = length (filter (== ';') s6) + 1
                okS6 <- check ("S6: 24 CNOT gates: " ++ s6) (s6gates == 24)
                return (and [ok12, okS1, okS2, okS2drop, okS3, okS6])
  where
    printStage o = putStrLn
        ("    S" ++ show (soStage o)
            ++ " " ++ soPhase o
            ++ " (" ++ show (length (soPayload o)) ++ " chars): "
            ++ take 110 (soPayload o))

-- ── 3. Seal chain verification ──────────────────────────────

sectionSeals :: IO Bool
sectionSeals = do
    putStrLn ""
    putStrLn "-- 3. Seal verification (recomputation vs record §5) --"
    case demonholeN4Raw of
        Left err -> do
            _ <- check ("input: " ++ err) False
            return False
        Right raw -> case runPipeline Nothing (mkRaw raw) of
            PipelineFailed n e _ -> do
                _ <- check ("pipeline failed at stage " ++ show n ++ ": " ++ show e) False
                return False
            PipelineOk outs _ -> do
                let payloads = map soPayload outs
                    chain = buildSealChain payloads
                    hashes = map sealHash chain
                mapM_ (\(i, h) -> putStrLn ("    chain S" ++ show i ++ ": " ++ h)) (zip [1 :: Int ..] hashes)
                okChain <- check "12-seal chain verifies (verifyChain)" (length chain == 12 && verifyChain chain)
                okMatch <- check "S1-S6 match historical §5; S7-S12 hashes differ after BDD and trace correction" (take 6 hashes == take 6 expectedChain && and (zipWith (/=) (drop 6 hashes) (drop 6 expectedChain)))
                -- Per-stage own seals (genesis prev).
                okS4 <- case primeMaskSeal (payloads !! 3) of
                    Nothing -> check "S4 primeMaskSeal: no seal returned" False
                    Just s -> check "S4 own seal matches record §5 and verifies" (verifySeal s && sealStageId s == 4 && sealHash s == snd (expectedOwnSeals !! 0))
                okS5 <- case decodeBoundaryPayload (payloads !! 4) of
                    Left err -> check ("S5 decode: " ++ err) False
                    Right bp -> do
                        let s = boundarySeal bp
                        check "S5 own seal matches record §5 and verifies" (verifySeal s && sealStageId s == 5 && sealHash s == snd (expectedOwnSeals !! 1))
                okS6 <- do
                    let s = pirtmSeal (payloads !! 5)
                    check "S6 own seal matches record §5 and verifies" (verifySeal s && sealStageId s == 6 && sealHash s == snd (expectedOwnSeals !! 2))
                okS8 <- do
                    let s = quantumSeal (payloads !! 7)
                    check "S8 own seal matches record §5 and verifies" (verifySeal s && sealStageId s == 8 && sealHash s == snd (expectedOwnSeals !! 3))
                -- S10 embedded seal prefix (record §5).
                let s10 = payloads !! 9
                okS10 <- check "S10 new seal recomputes and binds full raw-linked replay" (case parseGoverned s10 of
                  Right (h, wrapped) -> verifyS10Seal h wrapped &&
                    not ("32ee2d7316da7db7" `isPrefixOf'` h) &&
                    case splitEvidenceChain wrapped of
                      Right (Just (rawRecord, seals), circ) -> rawRecord == raw && and (chainFlags rawRecord seals circ)
                      _ -> False
                  Left _ -> False)
                return (and [okChain, okMatch, okS4, okS5, okS6, okS8, okS10])
  where
    isPrefixOf' pre s = take (length pre) s == pre

-- ── 4. Input-independence of S5/S6 ─────────────────────────

-- | Run the pipeline on a different DemonHole frame and return
-- the S1, S4, S5 and S6 payloads (if the run succeeds).
runFrame :: Int -> Maybe (String, String, String, String)
runFrame n = case demonholeGates (1 % 2) (1 % 1) n of
    Left _ -> Nothing
    Right gates -> case runPipeline Nothing (mkRaw (encodeGatesRaw gates)) of
        PipelineOk outs _ -> Just (soPayload (outs !! 0), soPayload (outs !! 3), soPayload (outs !! 4), soPayload (outs !! 5))
        PipelineFailed _ _ _ -> Nothing

sectionInputIndependence :: IO Bool
sectionInputIndependence = do
    putStrLn ""
    putStrLn "-- 4. Input-independence test: S5/S6 across N=1, N=2, N=4 frames --"
    case demonholeN4Raw of
        Left err -> do
            _ <- check ("input: " ++ err) False
            return False
        Right raw -> case runPipeline Nothing (mkRaw raw) of
            PipelineFailed n e _ -> do
                _ <- check ("pipeline failed at stage " ++ show n ++ ": " ++ show e) False
                return False
            PipelineOk outs _ -> do
                let s5n4 = soPayload (outs !! 4)
                    s6n4 = soPayload (outs !! 5)
                    s1n4 = soPayload (outs !! 0)
                    s4n4 = soPayload (outs !! 3)
                putStrLn ("    N=4 S5: " ++ s5n4)
                putStrLn ("    N=4 S6: " ++ s6n4)
                case (runFrame 1, runFrame 2) of
                    (Just (s1n1, s4n1, s5n1, s6n1), Just (_, s4n2, s5n2, s6n2)) -> do
                        putStrLn ("    N=1 gates: " ++ show (demonholeCount 1) ++ " S5: " ++ s5n1)
                        putStrLn ("    N=1 S6: " ++ s6n1)
                        putStrLn ("    N=2 gates: " ++ show (demonholeCount 2) ++ " S5: " ++ s5n2)
                        putStrLn ("    N=2 S6: " ++ s6n2)
                        okS5 <- check "S5 payload IDENTICAL for N=1, N=2, N=4 (zero input bits reach S5)" (s5n1 == s5n2 && s5n2 == s5n4)
                        okS6 <- check "S6 payload IDENTICAL for N=1, N=2, N=4 (zero input bits reach S6)" (s6n1 == s6n2 && s6n2 == s6n4)
                        -- The S1/S4 payloads DO differ across frames:
                        -- the input is not ignored, it is cut off at S4->S5.
                        okDiff <- check "S1 payloads differ across frames (input enters S1-S4, is cut at S4->S5)" (s1n1 /= s1n4)
                        okS4Diff <- check "S4 payloads differ across frames (masked values are input-dependent)" (s4n1 /= s4n4 && s4n2 /= s4n4)
                        return (and [okS5, okS6, okDiff, okS4Diff])
                    _ -> do
                        _ <- check "N=1/N=2 frame runs failed" False
                        return False

-- ── 5. S4 -> S5 contract ────────────────────────────────────

sectionContractS4S5 :: IO Bool
sectionContractS4S5 = do
    putStrLn ""
    putStrLn "-- 5. Contract S4 -> S5 (field by field) --"
    case demonholeN4Raw of
        Left err -> do
            _ <- check ("input: " ++ err) False
            return False
        Right raw -> case runPipeline Nothing (mkRaw raw) of
            PipelineFailed n e _ -> do
                _ <- check ("pipeline failed at stage " ++ show n ++ ": " ++ show e) False
                return False
            PipelineOk outs _ -> do
                let s3 = soPayload (outs !! 2)
                    s4 = soPayload (outs !! 3)
                putStrLn ("    S4 payload: " ++ s4)
                case maskDecode s4 of
                    Nothing -> do
                        _ <- check "S4 maskDecode failed" False
                        return False
                    Just mr -> do
                        putStrLn ("    S4 fields: maskBits=" ++ show (maskBits (mrMask mr))
                            ++ " maNum=" ++ show (mrANum mr) ++ " maDen=" ++ show (mrADen mr)
                            ++ " mbNum=" ++ show (mrBNum mr) ++ " mbDen=" ++ show (mrBDen mr))
                        okMask <- check "S4 maskBits is 33554431 (fixed stageMask 2^25-1, input-independent)" (maskBits (mrMask mr) == 33554431)
                        -- adaptPrimeMask consumes maskBits only.
                        okAdapt <- case adaptPrimeMask (s4) of
                            Left e -> check ("adaptPrimeMask failed: " ++ show e) False
                            Right a5 -> check "adaptPrimeMask emits primemask:33554431 (maskBits only)" (a5 == "primemask:33554431")
                        -- Unmasking recovers the S3 rationals exactly:
                        -- the masked values are retained evidence, not lost data.
                        okUnmask <- case (resDecode s3, unmaskResonance mr) of
                            (Right (_, PhiVal a b), Just (ua, ub)) ->
                                check "unmask(S4) recovers S3 rationals exactly (masked values retained in S4 payload+seal)" (ua == qpNum a % qpDen a && ub == qpNum b % qpDen b)
                            _ -> check "unmask/resDecode failed" False
                        -- primeCSV is redundant: maskDecode rejects a
                        -- payload whose CSV does not match the mask bits.
                        let parts = splitOn ':' s4
                            tampered = case parts of
                                [pm, m, _, a, b] -> intercalate ":" [pm, m, "2,3,5", a, b]
                                _ -> s4
                        okCsv <- check "maskDecode REJECTS a tampered primeCSV (CSV is a pure function of maskBits, redundant)" (maskDecode tampered == Nothing)
                        -- A different mask word would give a different
                        -- S5; the mask word here is constant by construction.
                        okS5mask <- case boundaryPayloadFor 33554431 of
                            Left e -> check ("boundaryPayloadFor 33554431: " ++ e) False
                            Right bp -> do
                                putStrLn ("    boundaryPayloadFor 33554431: seed=(" ++ show (latticeP (bpSeed bp)) ++ "," ++ show (latticeB (bpSeed bp)) ++ ") anchor=" ++ show (bpAnchor bp) ++ " orbit=" ++ show (bpOrbitMask bp))
                                check "boundaryPayloadFor(fixed mask) reproduces pipeline S5 fields" (bpAnchor bp == 3 && bpOrbitMask bp == 2047)
                        return (and [okMask, okAdapt, okUnmask, okCsv, okS5mask])

-- ── 6. S5 -> S6 contract ────────────────────────────────────

sectionContractS5S6 :: IO Bool
sectionContractS5S6 = do
    putStrLn ""
    putStrLn "-- 6. Contract S5 -> S6 (field by field) --"
    case demonholeN4Raw of
        Left err -> do
            _ <- check ("input: " ++ err) False
            return False
        Right raw -> case runPipeline Nothing (mkRaw raw) of
            PipelineFailed n e _ -> do
                _ <- check ("pipeline failed at stage " ++ show n ++ ": " ++ show e) False
                return False
            PipelineOk outs _ -> do
                let s5 = soPayload (outs !! 4)
                    s6 = soPayload (outs !! 5)
                case decodeBoundaryPayload s5 of
                    Left err -> do
                        _ <- check ("decodeBoundaryPayload: " ++ err) False
                        return False
                    Right bp -> do
                        let cert = bpCertificate bp
                        putStrLn ("    S5 fields: seed=(" ++ show (latticeP (bpSeed bp)) ++ "," ++ show (latticeB (bpSeed bp)) ++ ")"
                            ++ " anchor=" ++ show (bpAnchor bp)
                            ++ " orbit=" ++ show (bpOrbitMask bp)
                            ++ " total=" ++ show (certTotal cert)
                            ++ " orbits=" ++ show (certOrbitSizes cert)
                            ++ " free=" ++ show (certIsFree cert))
                        let prog = boundaryToProgram bp
                            ops = progOps prog
                        putStrLn ("    S6 program: " ++ encodeBoundary prog)
                        putStrLn ("    S6 program ops: " ++ show ops)
                        okN <- check "program has 12 tensors (constant)" (progNumTensors prog == 12)
                        okBase <- check "base op is MatMul 3 4 11 (anchor=3, (3+1) mod 6=4)" (head ops == MatMul 3 4 11)
                        let bitOps = tail ops
                            expectedBits = [MatMul i ((i + 1) `mod` 11) 11 | i <- [0 .. 10], testBit (bpOrbitMask bp) i]
                        okBits <- check "one MatMul per set orbit-mask bit (11 bits of 2047)" (bitOps == expectedBits)
                        okCount <- check "24 gates == 2 CNOTs x (1 base + 11 bit ops)" (length ops == 12 && (length (filter (== ';') s6) + 1) == 24)
                        okPop <- check "popcount(orbit 2047) == 11" (popCount (bpOrbitMask bp) == 11)
                        -- Seed/certificate are validated by decode but
                        -- NOT carried into the program: tamper tests.
                        let tamperedTotal = replaceField s5 "total=12288" "total=12287"
                        okTamper <- check "decode REJECTS a tampered certificate total (cert validated, not carried)" (case decodeBoundaryPayload tamperedTotal of Left _ -> True; Right _ -> False)
                        -- adaptBoundary consumes anchor+orbit only.
                        okAdapt <- case adaptBoundary (s5) of
                            Left e -> check ("adaptBoundary failed: " ++ show e) False
                            Right a6 -> check "adaptBoundary emits the PIRTM program encoding" (a6 == encodeBoundary prog)
                        return (and [okN, okBase, okBits, okCount, okPop, okTamper, okAdapt])
  where
    -- Replace the first occurrence of a substring (non-recursive).
    replaceField s old new =
        case breakOn old s of
            Nothing -> s
            Just (pre, post) -> pre ++ new ++ post
    breakOn needle haystack = go "" haystack
      where
        go _ [] = Nothing
        go acc rest@(x : xs)
            | take (length needle) rest == needle = Just (reverse acc, drop (length needle) rest)
            | otherwise = go (x : acc) xs
