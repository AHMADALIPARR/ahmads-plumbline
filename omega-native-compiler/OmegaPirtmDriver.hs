{-# LANGUAGE DataKinds #-}
-- | S6 sovereign-pirtm driver: differential tests against the
-- Rust #[test] vectors (read from source, NOT executed -- no
-- cargo/rustc on the host), S6 stage tests on Boundary
-- payloads, the S6 -> S7 handoff (feed S6 output into
-- OmegaCompiler.bddEquivalence), gate-sequence round-trip,
-- determinism, seal verification, negative controls, and a
-- CPU-time benchmark. Prints explicit PASS/FAIL counts and
-- exits 0 only if every check passes.
--
-- Base only. No new dependencies.
module Main where

import Control.Exception (evaluate)
import OmegaCompiler
    ( Artifact
    , Phase (Boundary)
    , artifactPayload
    , bddEquivalence
    , unsafeTestArtifact
    )
import OmegaPirtm
    ( PirtnProgram (..)
    , PirtmError (..)
    , PirtmGate (..)
    , TensorOp (..)
    , decodeBoundary
    , encodeBoundary
    , gatesAreBoolean
    , lowerProgram
    , pirtmDecode
    , pirtmEncode
    , pirtmSeal
    , pirtmStage
    , progOpCount
    , progQubitCount
    )
import OmegaSeal (StageSeal (..), sealHash, verifySeal)
import System.CPUTime (getCPUTime)
import System.Exit (exitFailure, exitSuccess)

-- ── Check plumbing ────────────────────────────────────────────

type Check = (String, Bool)

runGroup :: String -> [Check] -> IO (Int, Int)
runGroup name checks = do
    putStrLn ("-- " ++ name ++ " --")
    mapM_
        (\(label, ok) ->
            putStrLn ((if ok then "PASS " else "FAIL ") ++ label))
        checks
    let passed = length (filter snd checks)
        total = length checks
    putStrLn (name ++ ": " ++ show passed ++ "/" ++ show total)
    putStrLn ""
    return (passed, total)

-- ── Helpers ───────────────────────────────────────────────────

-- | Build a Boundary artifact from a payload string.
boundaryArt :: String -> Artifact 'Boundary
boundaryArt = unsafeTestArtifact

-- | Run the S6 stage on a Boundary payload string; Right
-- carries the PIRTM payload string.
stagePayload :: String -> Either String String
stagePayload s =
    case pirtmStage (boundaryArt s) of
      Left err -> Left (show err)
      Right art -> Right (artifactPayload art)

-- | Run the S6 -> S7 handoff on a Boundary payload string:
-- Right carries the BDD payload when bddEquivalence
-- accepts the S6 output.
handoffPayload :: String -> Either String String
handoffPayload s =
    case pirtmStage (boundaryArt s) of
      Left err -> Left ("S6: " ++ show err)
      Right art ->
        case bddEquivalence art of
          Left err -> Left ("S7: " ++ show err)
          Right bdd -> Right (artifactPayload bdd)

-- | Corrupt the first hex character of a seal hash (so the
-- recomputed hash can no longer match).
corruptHash :: String -> String
corruptHash "" = "0"
corruptHash (c : rest)
  | c == 'f' = '0' : rest
  | otherwise = 'f' : rest

-- ── Rust #[test] programs (from sovereign-pirtm lib.rs) ───────

matmulProg :: PirtnProgram
matmulProg = PirtnProgram 4 [MatMul 0 1 2]

addProg :: PirtnProgram
addProg = PirtnProgram 3 [Add 0 1 2]

contractProg :: PirtnProgram
contractProg = PirtnProgram 3 [Contract 0 1 2 0]

permuteProg :: PirtnProgram
permuteProg = PirtnProgram 3 [Permute 0 1 [1, 0, 2]]

scalarMulProg :: PirtnProgram
scalarMulProg = PirtnProgram 2 [ScalarMul 0 1 2]

multiOpProg :: PirtnProgram
multiOpProg =
    PirtnProgram 4 [MatMul 0 1 2, Add 2 3 0]

emptyProg :: PirtnProgram
emptyProg = PirtnProgram 2 []

oobProg :: PirtnProgram
oobProg = PirtnProgram 2 [MatMul 0 1 5]

-- ── Main ──────────────────────────────────────────────────────

main :: IO ()
main = do
    putStrLn "S6 sovereign-pirtm driver"
    putStrLn
        "Rust #[test] vectors: read from source, NOT executed (no cargo/rustc)."
    putStrLn ""

    -- 1. Differential tests against the Rust #[test] vectors.
    -- The Rust tests assert circuit.validate().is_ok() (gates
    -- non-empty only) plus op/qubit counts; the gate sequences
    -- asserted here are the sequences the Rust source
    -- constructs in lower_to_circuit.
    (d1, t1) <-
        runGroup
            "Differential (Rust #[test] vectors, source-read)"
            [ ( "test_pirtm_lower_matmul: gates [C0,2, C1,2]"
              , lowerProgram matmulProg
                    == Right [GateCnot 0 2, GateCnot 1 2])
            , ( "test_pirtm_lower_matmul: op_count 1, qubit_count 4"
              , progOpCount matmulProg == 1
                    && progQubitCount matmulProg == 4)
            , ( "test_pirtm_lower_add: gates [C0,2, C1,2]"
              , lowerProgram addProg
                    == Right [GateCnot 0 2, GateCnot 1 2])
            , ( "test_pirtm_lower_contract: gates [H0, C0,2, C1,2]"
              , lowerProgram contractProg
                    == Right
                        [ GateHadamard 0
                        , GateCnot 0 2
                        , GateCnot 1 2
                        ])
            , ( "test_pirtm_lower_permute: CORRECTED gates [S0,1] (Rust emits S0,1 twice, net identity -- defect D1)"
              , lowerProgram permuteProg == Right [GateSwap 0 1])
            , ( "test_pirtm_lower_scalar_mul: scalar 2 -> gates [C0,1]"
              , lowerProgram scalarMulProg == Right [GateCnot 0 1])
            , ( "test_pirtm_lower_multi_op: gates [C0,2, C1,2, C2,0, C3,0]"
              , lowerProgram multiOpProg
                    == Right
                        [ GateCnot 0 2
                        , GateCnot 1 2
                        , GateCnot 2 0
                        , GateCnot 3 0
                        ])
            , ( "test_pirtm_lower_multi_op: op_count 2"
              , progOpCount multiOpProg == 2)
            , ( "test_pirtm_empty_program: Left EmptyProgram"
              , lowerProgram emptyProg == Left EmptyProgram)
            , ( "test_pirtm_out_of_bounds: Left (QubitOutOfBounds 5) -- index named (D6)"
              , lowerProgram oobProg == Left (QubitOutOfBounds 5))
            , ( "matmul/add/contract/scalar/multi lowered gates are non-empty (Rust validate().is_ok())"
              , all
                    (\p ->
                        case lowerProgram p of
                          Right gs -> not (null gs)
                          Left _ -> False)
                    [ matmulProg
                    , addProg
                    , contractProg
                    , scalarMulProg
                    , multiOpProg
                    ])
            , ( "matmul/add/scalar/multi gates are all Boolean"
              , all
                    (\p ->
                        case lowerProgram p of
                          Right gs -> gatesAreBoolean gs
                          Left _ -> False)
                    [ matmulProg
                    , addProg
                    , scalarMulProg
                    , multiOpProg
                    ])
            ]

    -- 2. S6 stage on Boundary payloads.
    (d2, t2) <-
        runGroup
            "S6 stage (Boundary payload -> PIRTM payload)"
            [ ( "matmul boundary -> \"C0,2;C1,2\""
              , stagePayload "PIRTMv1|n=4|MUL 0 1 2"
                    == Right "C0,2;C1,2")
            , ( "multi-op boundary -> \"C0,2;C1,2;C2,0;C3,0\""
              , stagePayload "PIRTMv1|n=4|MUL 0 1 2;ADD 2 3 0"
                    == Right "C0,2;C1,2;C2,0;C3,0")
            , ( "contract boundary -> \"H0;C0,2;C1,2\" (H kept, not dropped)"
              , stagePayload "PIRTMv1|n=3|CON 0 1 2 0"
                    == Right "H0;C0,2;C1,2")
            , ( "permute boundary -> \"S0,1\" (corrected, one SWAP)"
              , stagePayload "PIRTMv1|n=3|PERM 0 1 1 0 2"
                    == Right "S0,1")
            , ( "scalar-mul boundary -> \"C0,1\""
              , stagePayload "PIRTMv1|n=2|SMUL 0 1 2"
                    == Right "C0,1")
            , ( "encodeBoundary/decodeBoundary round-trip (multi-op)"
              , decodeBoundary (encodeBoundary multiOpProg)
                    == Right multiOpProg)
            , ( "encodeBoundary/decodeBoundary round-trip (permute)"
              , decodeBoundary (encodeBoundary permuteProg)
                    == Right permuteProg)
            ]

    -- 3. S6 -> S7 handoff: feed S6 output into bddEquivalence.
    (d3, t3) <-
        runGroup
            "S6 -> S7 handoff (bddEquivalence on S6 output)"
            [ ( "matmul S6 output lowers via bddEquivalence"
              , case handoffPayload "PIRTMv1|n=4|MUL 0 1 2" of
                  Right bdd -> not (null bdd)
                  Left _ -> False)
            , ( "add S6 output lowers via bddEquivalence"
              , case handoffPayload "PIRTMv1|n=3|ADD 0 1 2" of
                  Right bdd -> not (null bdd)
                  Left _ -> False)
            , ( "scalar-mul S6 output lowers via bddEquivalence"
              , case handoffPayload "PIRTMv1|n=2|SMUL 0 1 2" of
                  Right bdd -> not (null bdd)
                  Left _ -> False)
            , ( "multi-op S6 output lowers via bddEquivalence"
              , case handoffPayload "PIRTMv1|n=4|MUL 0 1 2;ADD 2 3 0" of
                  Right bdd -> not (null bdd)
                  Left _ -> False)
            ]

    -- 4. Gate-sequence round-trip.
    (d4, t4) <-
        runGroup
            "Gate-sequence round-trip (pirtmEncode/pirtmDecode)"
            [ ( "decode(encode [C0,2, C1,2]) == Just [C0,2, C1,2]"
              , pirtmDecode (pirtmEncode [GateCnot 0 2, GateCnot 1 2])
                    == Just [GateCnot 0 2, GateCnot 1 2])
            , ( "decode(encode [H0, S0,1, X3]) == Just same (non-Boolean kept)"
              , pirtmDecode
                    (pirtmEncode
                        [GateHadamard 0, GateSwap 0 1, GateX 3])
                    == Just [GateHadamard 0, GateSwap 0 1, GateX 3])
            , ( "decode \"\" == Just []"
              , pirtmDecode "" == Just [])
            , ( "decode \"C0,2;Z9\" == Nothing (unknown token)"
              , pirtmDecode "C0,2;Z9" == Nothing)
            , ( "decode \"X\" == Nothing (bare X, no index)"
              , pirtmDecode "X" == Nothing)
            , ( "decode \"C0\" == Nothing (CNOT missing target)"
              , pirtmDecode "C0" == Nothing)
            , ( "decode \"C0,2;\" == Nothing (trailing separator)"
              , pirtmDecode "C0,2;" == Nothing)
            ]

    -- 5. Determinism: stage twice, seals twice.
    let multiPayload = "PIRTMv1|n=4|MUL 0 1 2;ADD 2 3 0"
        run1 = stagePayload multiPayload
        run2 = stagePayload multiPayload
        seal1 = pirtmSeal "C0,2;C1,2;C2,0;C3,0"
        seal2 = pirtmSeal "C0,2;C1,2;C2,0;C3,0"
    (d5, t5) <-
        runGroup
            "Determinism"
            [ ( "stage run 1 == stage run 2 (payload bit-for-bit)"
              , run1 == run2 && run1 == Right "C0,2;C1,2;C2,0;C3,0")
            , ( "seal run 1 == seal run 2 (sealHash bit-for-bit)"
              , sealHash seal1 == sealHash seal2)
            ]
    putStrLn ("S6 seal (SHA-256, OmegaSeal canonical framing): " ++ sealHash seal1)
    putStrLn ""

    -- 6. Seal verification.
    let corrupted = seal1 { sealHash = corruptHash (sealHash seal1) }
    (d6, t6) <-
        runGroup
            "Seal verification"
            [ ( "genuine S6 seal verifies by recomputation"
              , verifySeal seal1)
            , ( "corrupted seal hash is rejected"
              , not (verifySeal corrupted))
            ]

    -- 7. Negative controls: each must be rejected by a real
    -- failure path.
    (d7, t7) <-
        runGroup
            "Negative controls"
            [ ( "N1 malformed boundary payload rejected"
              , case stagePayload "garbage" of
                  Left _ -> True
                  Right _ -> False)
            , ( "N2 empty program rejected (EmptyProgram)"
              , case stagePayload "PIRTMv1|n=2|" of
                  Left _ -> True
                  Right _ -> False)
            , ( "N3 out-of-bounds index rejected"
              , case stagePayload "PIRTMv1|n=2|MUL 0 1 5" of
                  Left _ -> True
                  Right _ -> False)
            , ( "N4 Reshape-only program rejected (empty gate sequence, D9)"
              , case stagePayload "PIRTMv1|n=2|RESHAPE 0 2,2" of
                  Left _ -> True
                  Right _ -> False)
            , ( "N5 ScalarMul-0-only program rejected (empty gate sequence, D3)"
              , case stagePayload "PIRTMv1|n=2|SMUL 0 1 0" of
                  Left _ -> True
                  Right _ -> False)
            , ( "N6 contract S6 output rejected by bddEquivalence (non-Boolean H, L1)"
              , case handoffPayload "PIRTMv1|n=3|CON 0 1 2 0" of
                  Left _ -> True
                  Right _ -> False)
            , ( "N7 permute S6 output rejected by bddEquivalence (non-Boolean SWAP, L2)"
              , case handoffPayload "PIRTMv1|n=3|PERM 0 1 1 0 2" of
                  Left _ -> True
                  Right _ -> False)
            , ( "N8 unknown opcode rejected"
              , case stagePayload "PIRTMv1|n=2|FOO 0 1" of
                  Left _ -> True
                  Right _ -> False)
            , ( "N9 wrong header version rejected"
              , case stagePayload "PIRTMv2|n=2|MUL 0 1 2" of
                  Left _ -> True
                  Right _ -> False)
            ]

    -- 8. Benchmark: CPU time to lower 10000 MatMul ops
    -- (20000 gates). Informational; does not gate the exit.
    let benchProg = PirtnProgram 4 (replicate 10000 (MatMul 0 1 2))
    benchT0 <- getCPUTime
    benchN <-
        evaluate
            (case lowerProgram benchProg of
               Right gs -> length gs
               Left _ -> -1)
    benchT1 <- getCPUTime
    let benchPs = benchT1 - benchT0
    putStrLn "-- Benchmark (informational) --"
    putStrLn
        ("lower 10000 MatMul ops -> "
            ++ show benchN
            ++ " gates in "
            ++ show benchPs
            ++ " CPU picoseconds")
    putStrLn ""

    let passed = d1 + d2 + d3 + d4 + d5 + d6 + d7
        total = t1 + t2 + t3 + t4 + t5 + t6 + t7
    putStrLn
        ("TOTAL: "
            ++ show passed
            ++ "/"
            ++ show total
            ++ " checks passed")
    if passed == total
      then do
        putStrLn "S6 sovereign-pirtm: ALL PASS"
        exitSuccess
      else do
        putStrLn "S6 sovereign-pirtm: FAILURES PRESENT"
        exitFailure
