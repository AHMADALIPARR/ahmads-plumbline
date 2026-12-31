-- | Omega acceptance driver: exhaustive acceptance test,
-- WORM seal chain and tamper tests, compileOmega
-- first-failure test, and wired-stage isolation tests.
--
-- Exit 0 only if every check passes. A check that is
-- expected to reject must actually reject; a rejection
-- that does not happen is a FAIL.
--
-- Base only. No new dependencies.
module Main where

import OmegaCompiler
    ( StageError (..)
    , agentGovernance
    , artifactPayload
    , bddEquivalence
    , compileOmega
    , linearCheck
    , mkRaw
    , unsafeTestArtifact
    , wormSeal
    )
import OmegaNonRecursive (omegaCore, omegaRelease)
import OmegaRank (edgeOK)
import OmegaSeal
    ( StageSeal (..)
    , genesisSeal
    , sealStage
    , verifyChain
    , verifySeal
    )
import System.Exit (exitFailure, exitSuccess)

-- ── Test harness ────────────────────────────────────────────

-- | Run one named check, printing PASS/FAIL. Returns True
-- when the check passed.
check :: String -> Bool -> IO Bool
check name ok = do
    putStrLn ("  " ++ (if ok then "PASS  " else "FAIL  ") ++ name)
    return ok

-- | Fail the whole run when any check failed.
finish :: [Bool] -> IO ()
finish results
    | and results = do
        putStrLn "OMEGA_DRIVER: ALL PASS"
        exitSuccess
    | otherwise = do
        putStrLn "OMEGA_DRIVER: FAILURES PRESENT"
        exitFailure

-- ── Exhaustive acceptance (4096 combinations) ───────────────

-- | Bit k of n (bit 0 is the least significant). Uses
-- integer division and remainder only; no recursion.
bit :: Int -> Int -> Bool
bit n k = (n `div` (2 ^ k)) `mod` 2 == 1

-- | The 12 stage verdicts for combination n, as a list:
-- bits 0..10 are the 11 omegaCore arguments
-- (simd, poly, resonance, prime, lattice, pirtm, bdd,
-- quantum, linear, worm, governance) and bit 11 is paper.
verdictList :: Int -> [Bool]
verdictList n = map (bit n) [0 .. 11]

-- | Whether combination n is accepted by omegaRelease.
-- Only the all-True combination is accepted.
accepts :: Int -> Bool
accepts n =
    case verdictList n of
      [s, p, r, pr, l, pir, b, q, li, w, g, pa] ->
        omegaRelease (omegaCore s p r pr l pir b q li w g) pa
      _ -> False

-- | (accepted, rejected) over all 4096 combinations.
exhaustiveCount :: (Int, Int)
exhaustiveCount =
    let accepted = length (filter accepts [0 .. 4095])
     in (accepted, 4096 - accepted)

-- ── Seal chain fixtures ─────────────────────────────────────

-- | The world image digest bound into the test seals: the
-- SHA-256 of the saved Poplog world image (recorded in
-- poplog/world/world.img.sha256).
testWorldDigest :: String
testWorldDigest =
    "c3e78ce0205adc2dbdcf715d16d8c0d60ace6232035403c14fea9636d5607834"

-- | A three-stage seal chain (stages 10, 11, 12), each
-- sealing the previous seal's hash. Built from real
-- SHA-256 seals (OmegaSeal, native SEDP-002 SHA-256).
testChain :: [StageSeal]
testChain =
    let s10 =
            sealStage
                10
                genesisSeal
                "quantum-payload"
                "linearCheck:PASS"
                1
                testWorldDigest
        s11 =
            sealStage
                11
                (sealHash s10)
                "sealed-payload"
                "wormSeal:PASS"
                1
                testWorldDigest
        s12 =
            sealStage
                12
                (sealHash s11)
                "governed-payload"
                "agentGovernance:PASS"
                1
                testWorldDigest
     in [s10, s11, s12]

-- ── Main ────────────────────────────────────────────────────

main :: IO ()
main = do
    putStrLn "OMEGA-ACCEPTANCE DRIVER"
    putStrLn ""
    putStrLn "== 1. exhaustive acceptance (4096 combinations) =="
    let (accepted, rejected) = exhaustiveCount
    putStrLn ("  accepted: " ++ show accepted ++ " (expected 1)")
    putStrLn ("  rejected: " ++ show rejected ++ " (expected 4095)")
    r1 <- check "exhaustive: exactly 1 accepted" (accepted == 1)
    r2 <- check "exhaustive: exactly 4095 rejected" (rejected == 4095)
    r3 <-
        check
            "exhaustive: all-True accepted"
            (accepts 4095)
    r4 <-
        check
            "exhaustive: all-False rejected"
            (not (accepts 0))
    r5 <-
        check
            "exhaustive: only governance missing rejected"
            (not (accepts (4095 - 1024)))
    putStrLn ""
    putStrLn "== 2. rank / acyclicity (executed) =="
    r6 <-
        check
            "edgeOK: all 12 pipeline edges advance in rank"
            (and [edgeOK (i - 1) i | i <- [1 .. 12]])
    r7 <- check "edgeOK: self-edge 5->5 rejected" (not (edgeOK 5 5))
    r8 <-
        check
            "edgeOK: backward edge 8->3 rejected"
            (not (edgeOK 8 3))
    putStrLn ""
    putStrLn "== 3. WORM seal chain (real SHA-256) =="
    r9 <- check "seal chain verifies" (verifyChain testChain)
    r10 <-
        check
            "seal chain: first seal verifies"
            (case testChain of
               (first : _) -> verifySeal first
               [] -> False)
    -- Tamper 1: modified artifact.
    let tamperedArtifact =
            case testChain of
              (s10 : rest) -> s10 { sealArtifact = "TAMPERED" } : rest
              [] -> []
    r11 <-
        check
            "tamper: modified artifact rejected"
            (not (verifyChain tamperedArtifact))
    -- Tamper 2: corrupted seal hash.
    let corruptedSeal =
            case testChain of
              (s10 : rest) ->
                s10 { sealHash = "00" ++ drop 2 (sealHash s10) } : rest
              [] -> []
    r12 <-
        check
            "tamper: corrupted seal hash rejected"
            (not (verifyChain corruptedSeal))
    -- Tamper 3: broken chain link (stage 11 points at the
    -- wrong previous seal).
    let brokenLink =
            case testChain of
              (s10 : s11 : s12 : _) ->
                [ s10
                , s11 { sealPrev = sealHash s12 }
                , s12
                ]
              _ -> testChain
    r13 <-
        check
            "tamper: broken chain link rejected"
            (not (verifyChain brokenLink))
    -- Tamper 4: wrong stage id (stage 11 relabelled 10).
    let wrongStageId =
            case testChain of
              (s10 : s11 : s12 : _) ->
                [s10, s11 { sealStageId = 10 }, s12]
              _ -> testChain
    r14 <-
        check
            "tamper: wrong stage id rejected"
            (not (verifyChain wrongStageId))
    putStrLn ""
    putStrLn "== 4. compileOmega first-failure termination =="
    let pipelineResult = compileOmega (mkRaw "raw-input-bytes")
    r15 <-
        check
            "compileOmega stops at S1 (simdField unimplemented)"
            (case pipelineResult of
               Left (StageUnimplemented msg) ->
                 "simdField" `isPrefixOf` msg
               _ -> False)
    putStrLn ""
    putStrLn "== 5. wired stages, in isolation =="
    -- S7: valid Boolean gates lower to a BDD.
    let s7good = bddEquivalence (unsafeTestArtifact "X0;C0,1;X1")
    r16 <-
        check
            "S7 bddEquivalence: Boolean gates lower to BDD"
            (case s7good of
               Right art -> not (null (artifactPayload art))
               Left _ -> False)
    -- S7 negative: a non-Boolean gate (Hadamard) is rejected.
    let s7bad = bddEquivalence (unsafeTestArtifact "X0;H1")
    r17 <-
        check
            "S7 bddEquivalence: non-Boolean gate rejected"
            (case s7bad of
               Left (StageFailed _) -> True
               _ -> False)
    -- S7 negative: an empty gate sequence is rejected.
    let s7empty = bddEquivalence (unsafeTestArtifact "")
    r18 <-
        check
            "S7 bddEquivalence: empty gate sequence rejected"
            (case s7empty of
               Left (StageFailed _) -> True
               _ -> False)
    -- S9 -> S10 -> S11, chained for real (consecutive and wired).
    let s9 = linearCheck (unsafeTestArtifact "quantum-circuit-payload")
    r19 <-
        check
            "S9 linearCheck: ownership check passes"
            (case s9 of
               Right _ -> True
               Left _ -> False)
    let s10 = case s9 of
            Right art -> wormSeal art
            Left err -> Left err
    r20 <-
        check
            "S10 wormSeal: seal produced and verified"
            (case s10 of
               Right art -> "seal:" `isPrefixOf` artifactPayload art
               Left _ -> False)
    let s11 = case s10 of
            Right art -> agentGovernance art
            Left err -> Left err
    r21 <-
        check
            "S11 agentGovernance: governor vote accepted"
            (case s11 of
               Right _ -> True
               Left _ -> False)
    putStrLn ""
    finish
        [ r1, r2, r3, r4, r5, r6, r7, r8, r9, r10
        , r11, r12, r13, r14, r15, r16, r17, r18, r19, r20
        , r21
        ]

-- | Whether a string starts with a prefix. Implemented
-- with take/length/(==) (library functions); this module
-- defines no recursive function.
isPrefixOf :: String -> String -> Bool
isPrefixOf prefix str = take (length prefix) str == prefix
