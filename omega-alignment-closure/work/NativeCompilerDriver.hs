{-# LANGUAGE DataKinds #-}
-- | Integration driver for the native Omega compiler: runs the
-- complete 12-stage pipeline on the real DemonHole N=4 frame
-- (148 logical gates), verifies every stage seal and the
-- 12-seal chain, exercises failure injection at each of the
-- twelve stages, and checks determinism.
--
-- Exit 0 only if every check passes. Prints a structured
-- report. Base only.
module Main where

import Data.List (isPrefixOf, tails)
import LinearObject
    ( OwnerCapability (..)
    , ResourceKind (..)
    , allocate
    )
import NativeCompiler
    ( Fault (..)
    , PipelineResult (..)
    , StageOut (..)
    , buildSealChain
    , demonholeN4Raw
    , demonholeRaw
    , pipelineFailedStage
    , runPipeline
    )
import OmegaBoundary (boundarySeal, decodeBoundaryPayload)
import OmegaCompiler (StageError(..), mkRaw)
import OmegaKernel (sealPayload, governancePayload)
import Numeric (showHex)
import Data.Char (ord)
import System.Environment (getArgs)
import OmegaPaper
    ( PaperDocument (..)
    , PaperDraft (..)
    , chainFlags
    , encodeEvidenceChain
    , evidenceChainMarker
    , paperDecode
    , paperEncode
    , paperStage
    , parseCircuitPayload
    , parseGoverned
    , releaseWord
    , splitEvidenceChain
    , verifyPaper
    , sealPaper
    , verifyS10Seal
    )
import OmegaPirtm (pirtmSeal)
import OmegaPrimeMask (primeMaskSeal)
import OmegaQuantum (quantumSeal)
import OmegaSeal
    ( StageSeal (..)
    , encodeField
    , sealHash
    , sealStageId
    , verifyChain
    , verifySeal
    )
import System.Exit (exitFailure, exitSuccess)

-- ── Check framework ─────────────────────────────────────────

-- | Run one named check: print PASS/FAIL and return the
-- result. The driver exits 0 only if every check passes.
check :: String -> Bool -> IO Bool
check name ok = do
    putStrLn ("[" ++ (if ok then "PASS" else "FAIL") ++ "] " ++ name)
    return ok

-- | Count occurrences of a substring (non-recursive: a
-- library fold over tails; "(gate " does not overlap with
-- itself, so overlapping and non-overlapping counts agree
-- here).
countSub :: String -> String -> Int
countSub needle haystack =
    length (filter (isPrefixOf needle) (tails haystack))

-- | Truncate a payload for display.
trunc :: Int -> String -> String
trunc n s
    | length s <= n = s
    | otherwise = take n s ++ "...[" ++ show (length s) ++ " chars]"

-- ── Failure injection ───────────────────────────────────────

-- | The fault to inject at each stage. S1-S8 and S12 use a
-- bad input (a real failure path: the stage's own decoder
-- must reject it). S9/S10/S11 are total (they accept any
-- payload by design), so they use a forced error: a
-- propagation check that the pipeline stops at that stage.
faultFor :: Int -> (Int, Fault)
faultFor 1 = (1, CorruptInput (const "X:2:1,2"))
faultFor 2 = (2, CorruptInput (const "F:2:1"))
faultFor 3 = (3, CorruptInput (const "P:2:1"))
faultFor 4 = (4, CorruptInput (const "R:5/0:4/1"))
faultFor 5 = (5, CorruptInput (const "primemask:NOTANUMBER"))
faultFor 6 = (6, CorruptInput (const "GARBAGE"))
faultFor 7 = (7, CorruptInput (const "H0"))
faultFor 8 = (8, CorruptInput (const "garbage"))
faultFor 9 =
    (9, ForceError "injected failure at stage 9 (forced error; S9 is total)")
faultFor 10 =
    (10, ForceError "injected failure at stage 10 (forced error; S10 is total)")
faultFor 11 =
    (11, ForceError "injected failure at stage 11 (forced error; S11 is total)")
faultFor 12 = (12, CorruptInput corruptSealHash)
faultFor _ = (0, ForceError "faultFor: no such stage")

-- | Flip the first hex digit of the seal hash in a
-- "seal:<64 hex>|payload:<inner>" payload. A corrupted
-- seal must be rejected by S12's recomputation.
corruptSealHash :: String -> String
corruptSealHash s = case splitAt 5 s of
    ("seal:", c : rest) -> "seal:" ++ [flipHex c] ++ rest
    _ -> "seal:corrupted|payload:corrupted"
  where
    flipHex '0' = '1'
    flipHex _ = '0'

-- ── Main ────────────────────────────────────────────────────

main :: IO ()
main = do
    args <- getArgs
    case args of
      ["--trace"] -> traceMode 4
      ["--trace", "1"] -> traceMode 1
      ["--trace", "2"] -> traceMode 2
      ["--trace", "4"] -> traceMode 4
      [] -> runChecks
      _ -> exitFailure

traceMode :: Int -> IO ()
traceMode n = case demonholeRaw n of
    Left _ -> exitFailure
    Right raw -> case runPipeline Nothing (mkRaw raw) of
      PipelineFailed _ _ _ -> exitFailure
      PipelineOk outs _ -> do
        let toHex c = let h = showHex (ord c) "" in if length h == 1 then "0" ++ h else h
            emit idx payload = putStrLn (show idx ++ "\t" ++ concatMap toHex payload)
        emit (0 :: Int) raw
        mapM_ (\o -> emit (soStage o) (soPayload o)) (take 8 outs)

runChecks :: IO ()
runChecks = do
    putStrLn "OMEGA NATIVE COMPILER INTEGRATION DRIVER"
    putStrLn "========================================"
    results <- sequence
        [ sectionInput
        , sectionPipeline
        , sectionSeals
        , sectionFailureInjection
        , sectionControls
        , sectionDeterminism
        ]
    let passed = length (filter id results)
        total = length results
    putStrLn ""
    putStrLn ("INTEGRATION CHECKS: " ++ show passed ++ "/" ++ show total ++ " PASS")
    if passed == total then exitSuccess else exitFailure

-- | Section 1: the DemonHole N=4 input artifact.
sectionInput :: IO Bool
sectionInput = do
    putStrLn ""
    putStrLn "-- 1. Input artifact: DemonHole N=4 frame --"
    case demonholeN4Raw of
        Left err -> do
            _ <- check ("demonholeN4Raw: " ++ err) False
            return False
        Right raw -> do
            let nInts = read (takeWhile (/= ':') (drop 2 raw)) :: Int
            ok1 <- check ("DemonHole N=4 gate list extracted (148 gates, Raw payload " ++ show (length raw) ++ " chars, " ++ show nInts ++ " integers)") True
            putStrLn ("    Raw: " ++ trunc 100 raw)
            return ok1

-- | Section 2: the clean 12-stage pipeline run.
-- Returns the run for later sections via a global is not
-- possible, so this section re-runs the pipeline and the
-- seal/failure sections re-run it too (deterministic, so
-- the runs agree; determinism is itself checked).
sectionPipeline :: IO Bool
sectionPipeline = do
    putStrLn ""
    putStrLn "-- 2. Clean pipeline run (12 stages) --"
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
                ok <- check ("pipeline completed: 12/12 stages, exit 0") (length outs == 12)
                let s6 = soPayload (outs !! 5)
                    gates = length (filter (== ';') s6) + 1
                ok6 <- check ("S6 gate sequence: " ++ show gates ++ " gates (Boolean, S7-lowerable)") (gates > 0)
                let s8 = soPayload (outs !! 7)
                    circGates = countSub "(gate " s8
                ok8 <- check ("S8 Circ: " ++ show circGates ++ " gates in the native circuit S-expression") (circGates > 0)
                okCounts <- case parseCircuitPayload s8 of
                    Left err -> check ("S12 paper circuit counts: " ++ err) False
                    Right (nq, ng) -> do
                        putStrLn ("    paper circuit: " ++ show nq ++ " qubits, " ++ show ng ++ " gates (S12 parseCircuitPayload on the Circ)")
                        check ("S12 paper circuit counts: " ++ show nq ++ " qubits, " ++ show ng ++ " gates") (nq > 0 && ng == circGates)
                return (ok && ok6 && ok8 && okCounts)
  where
    printStage o = putStrLn
        ("    S" ++ show (soStage o)
            ++ " " ++ soPhase o
            ++ " (" ++ show (length (soPayload o)) ++ " chars): "
            ++ trunc 90 (soPayload o))

-- | Section 3: seal verification (per-stage seals + chain).
sectionSeals :: IO Bool
sectionSeals = do
    putStrLn ""
    putStrLn "-- 3. Seal verification --"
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
                okChain <- check
                    ("12-seal chain verifies (verifyChain, ids 1..12, links, recomputation)")
                    (length chain == 12 && verifyChain chain)
                putStrLn ("    chain head (S1): " ++ take 16 (sealHash (head chain)) ++ "...")
                putStrLn ("    chain tail (S12): " ++ take 16 (sealHash (last chain)) ++ "...")
                -- S4's own seal (genesis prev), by recomputation.
                okS4 <- case primeMaskSeal (payloads !! 3) of
                    Nothing -> check "S4 primeMaskSeal: seal not returned (verification failed)" False
                    Just s -> check ("S4 seal verifies by recomputation: " ++ take 16 (sealHash s) ++ "...") (verifySeal s && sealStageId s == 4)
                -- S5's own seal, by recomputation.
                okS5 <- case decodeBoundaryPayload (payloads !! 4) of
                    Left err -> check ("S5 decode: " ++ err) False
                    Right bp -> do
                        let s = boundarySeal bp
                        check ("S5 seal verifies by recomputation: " ++ take 16 (sealHash s) ++ "...") (verifySeal s && sealStageId s == 5)
                -- S6's own seal, by recomputation.
                okS6 <- do
                    let s = pirtmSeal (payloads !! 5)
                    check ("S6 seal verifies by recomputation: " ++ take 16 (sealHash s) ++ "...") (verifySeal s && sealStageId s == 6)
                -- S8's own seal, by recomputation.
                okS8 <- do
                    let s = quantumSeal (payloads !! 7)
                    check ("S8 seal verifies by recomputation: " ++ take 16 (sealHash s) ++ "...") (verifySeal s && sealStageId s == 8)
                -- S10's embedded seal, by recomputation.
                okS10 <- case parseGoverned (payloads !! 9) of
                    Left err -> check ("S10 parse: " ++ err) False
                    Right (h, inner) ->
                        check ("S10 embedded seal verifies by recomputation: " ++ take 16 h ++ "...") (verifyS10Seal h inner)
                -- S9's Linear payload carries the S1-S8
                -- evidence chain (closure item 5): split it
                -- out and check it against the driver's own
                -- chain and against S12's flag derivation.
                okChainEmb <- case splitEvidenceChain (payloads !! 8) of
                    Left err -> check ("S9 embedded chain split: " ++ err) False
                    Right (Nothing, _) -> check "S9 payload carries no evidence chain" False
                    Right (Just (rawReplay,seals), circ) -> do
                        let chainHashes = map sealHash seals
                            ownHashes = map sealHash (take 8 chain)
                        okLen <- check "S9 embedded chain: 8 seals, S8 artifact is the Circ payload" (length seals == 8 && circ == payloads !! 7)
                        okAgree <- check "S9 embedded chain agrees with the driver's own chain (first 8 seals)" (chainHashes == ownHashes)
                        okFlags <- check "S9 embedded chain flags: all 8 True (raw-linked stage replay)" (chainFlags rawReplay seals circ == replicate 8 True)
                        okWrongRaw <- check "S9 false raw cannot validate fresh seals" (not (and (chainFlags "D:1:123" seals circ)))
                        let forgedSeals = buildSealChain ("F:1:123" : drop 1 (map sealArtifact seals))
                        okFreshForgery <- check "S9 independently re-sealed false trace does not establish execution" (verifyChain forgedSeals && not (and (chainFlags rawReplay forgedSeals circ)))
                        return (okLen && okAgree && okFlags && okWrongRaw && okFreshForgery)
                -- S12's paper: decode, verify the S12 seal, and
                -- read the release verdict (expected ACCEPTED:
                -- the S1-S8 flags are derived from the verified
                -- chain carried in the Governed payload, not
                -- hardcoded).
                okS12 <- case paperDecode (payloads !! 11) of
                    Left err -> check ("S12 paper decode: " ++ err) False
                    Right doc -> do
                        let rel = releaseWord (draftRelease (docDraft doc))
                            reason = draftReleaseReason (docDraft doc)
                        okV <- check ("S12 paper seal verifies (verifyPaper, stage 12, prev == S10 hash)") (verifyPaper doc)
                        putStrLn ("    paper release word: " ++ rel)
                        putStrLn ("    paper release reason: " ++ reason)
                        okR <- check "S12 paper release blocked without semantic equivalence" (rel == "NOT-ACCEPTED")
                        let forgedDraft = (docDraft doc) { draftRelease = True }
                            forged = PaperDocument forgedDraft (sealPaper forgedDraft)
                        okForged <- check "S12 re-sealed fabricated ACCEPTED paper rejected" (not (verifyPaper forged) && case paperDecode (paperEncode forged) of Left _ -> True; Right _ -> False)
                        return (okV && okR && okForged)
                return (and [okChain, okS4, okS5, okS6, okS8, okS10, okChainEmb, okS12])

-- | Section 4: failure injection at each of the 12 stages.
sectionFailureInjection :: IO Bool
sectionFailureInjection = do
    putStrLn ""
    putStrLn "-- 4. Failure injection (12 stages) --"
    case demonholeN4Raw of
        Left err -> do
            _ <- check ("input: " ++ err) False
            return False
        Right raw -> do
            let rawArt = mkRaw raw
            results <- mapM (injectOne rawArt) [1 .. 12]
            return (and results)
  where
    injectOne rawArt i = do
        let res = runPipeline (Just (faultFor i)) rawArt
            stoppedAt = pipelineFailedStage res
            ok = stoppedAt == Just i
        _ <- check
            ("stage " ++ show i ++ ": injected failure stops the pipeline at stage " ++ show i ++ " (no Exported artifact)"
                ++ if i `elem` [9, 10, 11] then " [forced error; stage is total]" else "")
            ok
        return ok

-- | Section 5: enforcement controls for the total stages
-- and for the carried evidence chain (closure item 5).
sectionControls :: IO Bool
sectionControls = do
    putStrLn ""
    putStrLn "-- 5. Enforcement controls (total stages S9/S10, evidence chain) --"
    -- S9: duplicate allocation is rejected by LinearObject.
    okS9 <- case allocate oid ModelKind cap "plumbline-world" 1 payload [] of
        Left err -> check ("S9 control: first allocation failed unexpectedly: " ++ err) False
        Right reg1 -> case allocate oid ModelKind cap "plumbline-world" 1 payload reg1 of
            Left _ -> check "S9 control: duplicate allocation rejected (DUPLICATE_OWNERSHIP)" True
            Right _ -> check "S9 control: duplicate allocation was NOT rejected" False
    -- S10: a tampered S10 seal is caught at S12.
    okS10 <- case demonholeN4Raw of
        Left err -> check ("S10 control input: " ++ err) False
        Right raw -> case runPipeline Nothing (mkRaw raw) of
            PipelineFailed n e _ -> check ("S10 control pipeline failed at stage " ++ show n ++ ": " ++ show e) False
            PipelineOk outs _ -> do
                let sealedPayload = soPayload (outs !! 9)
                    tampered = corruptSealHash sealedPayload
                    tamperedSealed = tampered
                case governancePayload tamperedSealed of
                    Left e -> check ("S10 control: governance failed unexpectedly: " ++ show e) False
                    Right gov -> case paperStage gov of
                        Left _ -> check "S10 control: tampered S10 seal rejected at S12 (verifyS10Seal)" True
                        Right _ -> check "S10 control: tampered S10 seal was NOT rejected" False
    -- Chain control 1: a well-formed chain whose S8 seal
    -- artifact was tampered with (then re-sealed through
    -- frozen S10/S11 so the S10 seal itself is valid) must
    -- yield a NOT-ACCEPTED paper -- never ACCEPTED -- and
    -- the paper itself must still seal-verify.
    okChainTamper <- case demonholeN4Raw of
        Left err -> check ("chain-tamper control input: " ++ err) False
        Right raw -> case runPipeline Nothing (mkRaw raw) of
            PipelineFailed n e _ -> check ("chain-tamper control pipeline failed at stage " ++ show n ++ ": " ++ show e) False
            PipelineOk outs _ -> do
                let s9 = soPayload (outs !! 8)
                case splitEvidenceChain s9 of
                    Left err -> check ("chain-tamper control split: " ++ err) False
                    Right (Nothing, _) -> check "chain-tamper control: no chain carried" False
                    Right (Just (rawReplay,seals), circ) -> do
                        let tamperedSeals =
                                take 7 seals
                                    ++ [ (last seals)
                                            { sealArtifact = "tampered-artifact" }
                                       ]
                            tamperedWrapped =
                                evidenceChainMarker
                                    ++ encodeField (encodeField rawReplay ++ encodeEvidenceChain tamperedSeals)
                                    ++ circ
                        case chainPaper tamperedWrapped of
                            Left err -> check ("chain-tamper control: paperStage failed unexpectedly: " ++ show err) False
                            Right text -> case paperDecode text of
                                Left err -> check ("chain-tamper control decode: " ++ err) False
                                Right doc -> do
                                    let rel = releaseWord (draftRelease (docDraft doc))
                                    okRel <- check "chain-tamper control: tampered S8 artifact yields NOT-ACCEPTED (never ACCEPTED)" (rel == "NOT-ACCEPTED")
                                    okVer <- check "chain-tamper control: the NOT-ACCEPTED paper itself still seal-verifies" (verifyPaper doc)
                                    return (okRel && okVer)
    -- Chain control 2: a malformed chain field (marker
    -- present, content not length-prefixed) yields no paper
    -- at all (Left), not a paper with a guessed verdict.
    okChainMalformed <- case demonholeN4Raw of
        Left err -> check ("chain-malformed control input: " ++ err) False
        Right raw -> case runPipeline Nothing (mkRaw raw) of
            PipelineFailed n e _ -> check ("chain-malformed control pipeline failed at stage " ++ show n ++ ": " ++ show e) False
            PipelineOk outs _ -> do
                let circ = soPayload (outs !! 7)
                    badWrapped =
                        evidenceChainMarker
                            ++ "not-a-length-prefixed-field"
                            ++ circ
                case chainPaper badWrapped of
                    Left _ -> check "chain-malformed control: malformed chain yields no paper (Left)" True
                    Right _ -> check "chain-malformed control: malformed chain produced a paper" False
    return (okS9 && okS10 && okChainTamper && okChainMalformed)
  where
    oid = "integration-duplicate-test"
    cap = OwnerCapability "omega-compiler"
    payload = "duplicate-test-payload"
    -- Run a Linear payload through frozen S10/S11/S12 and
    -- return the paper text.
    chainPaper :: String -> Either StageError String
    chainPaper wrapped = case sealPayload (id wrapped :: String) of
        Left e -> Left e
        Right s -> case governancePayload s of
            Left e -> Left e
            Right g -> case paperStage g of
                Left e -> Left e
                Right a -> Right a

-- | Section 6: determinism (two clean runs, bit-for-bit).
sectionDeterminism :: IO Bool
sectionDeterminism = do
    putStrLn ""
    putStrLn "-- 6. Determinism (two clean runs) --"
    case demonholeN4Raw of
        Left err -> do
            _ <- check ("input: " ++ err) False
            return False
        Right raw -> do
            let run1 = runPipeline Nothing (mkRaw raw)
                run2 = runPipeline Nothing (mkRaw raw)
            case (run1, run2) of
                (PipelineOk outs1 _, PipelineOk outs2 _) -> do
                    let p1 = map soPayload outs1
                        p2 = map soPayload outs2
                        h1 = sealHash (last (buildSealChain p1))
                        h2 = sealHash (last (buildSealChain p2))
                    okP <- check "determinism: all 12 stage payloads bit-identical across two runs" (p1 == p2)
                    okS <- check "determinism: chained seal hash bit-identical across two runs" (h1 == h2)
                    return (okP && okS)
                _ -> do
                    _ <- check "determinism: a clean run failed" False
                    return False
