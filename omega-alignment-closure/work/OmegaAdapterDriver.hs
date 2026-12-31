{-# LANGUAGE DataKinds #-}
-- | Driver for the Omega adapter (closure item 4): checks
-- that the frozen compileOmega still stops at S1, that
-- compileOmegaNative (runPipeline under the canonical
-- interface type) succeeds on the real DemonHole N=4 frame
-- and agrees with runPipeline, that the pipeline's
-- S7/S9/S10/S11 steps ARE the frozen stage functions
-- (frozenStagesAgree), and that the adapter's Exported
-- artifact is a genuine sealed paper (ACCEPTED, seal
-- verifies). Exits 0 only if every check passes. Base only.
module Main where

import Data.List (isInfixOf)
import NativeCompiler
    ( PipelineResult (..)
    , demonholeN4Raw
    , runPipeline
    )
import OmegaAdapter
    ( compileOmegaNative
    , frozenCompileOmegaStopsAtS1
    , frozenStagesAgree
    )
import OmegaCompiler
    ( artifactPayload
    , mkRaw
    )
import OmegaPaper
    ( PaperDocument (..)
    , PaperDraft (..)
    , paperDecode
    , releaseWord
    , verifyPaper
    )
import System.Exit (exitFailure, exitSuccess)

-- | Run one named check: print PASS/FAIL and return the
-- result. The driver exits 0 only if every check passes.
check :: String -> Bool -> IO Bool
check name ok = do
    putStrLn ("[" ++ (if ok then "PASS" else "FAIL") ++ "] " ++ name)
    return ok

main :: IO ()
main = do
    putStrLn "OMEGA ADAPTER DRIVER (closure item 4)"
    putStrLn "====================================="
    results <- sequence
        [ checkFrozenStops
        , checkAdapterSucceeds
        , checkFrozenAgree
        , checkAdapterRejectsGarbage
        , checkAdapterPaper
        ]
    let passed = length (filter id results)
        total = length results
    putStrLn ""
    putStrLn ("ADAPTER CHECKS: " ++ show passed ++ "/" ++ show total ++ " PASS")
    if passed == total then exitSuccess else exitFailure

-- | The frozen compileOmega still stops at S1 on the real
-- DemonHole N=4 input (the frozen state is preserved).
checkFrozenStops :: IO Bool
checkFrozenStops = case demonholeN4Raw of
    Left err -> check ("frozen-stop input: " ++ err) False
    Right raw -> check "frozen compileOmega still stops at S1 (StageUnimplemented, unchanged)" (frozenCompileOmegaStopsAtS1 (mkRaw raw))

-- | compileOmegaNative succeeds on the DemonHole input and
-- its Exported payload is identical to runPipeline's.
checkAdapterSucceeds :: IO Bool
checkAdapterSucceeds = case demonholeN4Raw of
    Left err -> check ("adapter input: " ++ err) False
    Right raw ->
        case (compileOmegaNative (mkRaw raw), runPipeline Nothing (mkRaw raw)) of
          (Right a, PipelineOk _ b) ->
              check "compileOmegaNative succeeds and agrees with runPipeline (identical Exported payload)" (artifactPayload a == artifactPayload b)
          (Left e, _) -> check ("compileOmegaNative failed: " ++ show e) False
          (_, PipelineFailed n e _) -> check ("runPipeline failed at stage " ++ show n ++ ": " ++ show e) False

-- | The pipeline's S7/S9/S10/S11 steps are the frozen
-- stage functions (re-run on the recorded payloads).
checkFrozenAgree :: IO Bool
checkFrozenAgree = case demonholeN4Raw of
    Left err -> check ("frozen-agree input: " ++ err) False
    Right raw -> case runPipeline Nothing (mkRaw raw) of
        PipelineFailed n e _ -> check ("frozen-agree pipeline failed at stage " ++ show n ++ ": " ++ show e) False
        res -> check "frozen stages agree: S7/S9/S10/S11 outputs identical to the frozen functions on the recorded payloads" (frozenStagesAgree res)

-- | compileOmegaNative rejects garbage (no mock success).
checkAdapterRejectsGarbage :: IO Bool
checkAdapterRejectsGarbage =
    case compileOmegaNative (mkRaw "GARBAGE-NOT-A-CIRCUIT") of
      Left _ -> check "compileOmegaNative rejects garbage Raw input (Left)" True
      Right _ -> check "compileOmegaNative accepted garbage Raw input" False

-- | The adapter's Exported artifact is a genuine sealed
-- paper: it decodes, its S12 seal verifies, and its
-- release word is ACCEPTED (chain-verified core).
checkAdapterPaper :: IO Bool
checkAdapterPaper = case demonholeN4Raw of
    Left err -> check ("adapter-paper input: " ++ err) False
    Right raw -> case compileOmegaNative (mkRaw raw) of
        Left e -> check ("adapter-paper compileOmegaNative failed: " ++ show e) False
        Right art -> case paperDecode (artifactPayload art) of
            Left err -> check ("adapter-paper decode: " ++ err) False
            Right doc -> do
                let rel = releaseWord (draftRelease (docDraft doc))
                okV <- check "adapter paper seal verifies (verifyPaper, stage 12, prev == S10 hash)" (verifyPaper doc)
                okR <- check "adapter paper release word is ACCEPTED" (rel == "ACCEPTED")
                okS <- check "adapter paper carries the chain-verified scope" ("seal chain" `isInfixOf` draftScope (docDraft doc))
                return (okV && okR && okS)
