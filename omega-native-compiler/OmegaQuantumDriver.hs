-- | Omega S8 driver: differential tests (Rust utqc-quantum /
-- utqc-bdd #[test] vectors — Rust NOT RUN, no cargo/rustc on
-- the host; the vectors are checked against the Haskell port
-- by exact expected values computed from the Rust source),
-- adapter tests on real BDDs, the S7 -> S8 and S8 -> S9
-- handoffs, determinism, seal verification, and negative
-- controls. Prints explicit PASS/FAIL counts and exits 0
-- only if every check passes.
--
-- Base only. No new dependencies.
module Main where

import Bdd
    ( BddNode (..)
    , BoolGate (..)
    , BddError (..)
    , evaluate
    , gateToBdd
    , structuralEquivalent
    )
import Data.List (isInfixOf)
import Data.Word (Word32)
import OmegaCompiler
    ( artifactPayload
    , bddEquivalence
    , linearCheck
    , unsafeTestArtifact
    )
import OmegaQuantum
    ( QuantumGate (..)
    , DoubleGate (..)
    , bddParse
    , buildCircuitFromQuantumGates
    , buildQuantumCircuit
    , circDecode
    , circEncode
    , compileToGoldilocks
    , groverGates
    , groverIterations
    , groverMeasurementCount
    , hasLowering
    , lowerGateCount
    , lowerNode
    , lowerNodeOk
    , qftGateCount
    , qftGates
    , qpeGates
    , quantumGateCount
    , quantumSeal
    , quantumStage
    , quantumWireDepth
    , shorGates
    )
import OmegaSeal (sealArtifact, sealHash, verifySeal)
import Quipper.Circuit (Circuit (..))
import Quipper.Gates (Gate (..), GateType (..))
import System.Exit (exitFailure, exitSuccess)

-- ── Harness ─────────────────────────────────────────────────

-- | Run one named check, print PASS/FAIL, return the outcome.
check :: String -> Bool -> IO Bool
check name ok = do
    putStrLn ((if ok then "PASS: " else "FAIL: ") ++ name)
    return ok

-- | Run one named check with a detail line printed first.
checkDetail :: String -> String -> Bool -> IO Bool
checkDetail name detail ok = do
    putStrLn ("  detail: " ++ detail)
    check name ok

-- ── Helpers ─────────────────────────────────────────────────

-- | The S7 BDD payload for a PIRTM gate string, via the real
-- OmegaCompiler.bddEquivalence (Nothing on failure).
s7Payload :: String -> Maybe String
s7Payload pirtm =
    case bddEquivalence (unsafeTestArtifact pirtm) of
      Right art -> Just (artifactPayload art)
      Left _ -> Nothing

-- | The native Circuit built from a BDD payload string.
circuitOfPayload :: String -> Either String Circuit
circuitOfPayload payload = bddParse payload >>= buildQuantumCircuit

-- | Round-trip: decode(encode(c)) == c, and the encoding is
-- stable under re-print (print . parse . print == print).
roundTrips :: Circuit -> Bool
roundTrips circ =
    case circDecode (circEncode circ) of
      Right circ' -> circ' == circ
      Left _ -> False

-- | Exhaustive Boolean check for the PauliX BDD node:
-- evaluates to NOT on var 0.
notNodeSemantics :: BddNode -> Bool
notNodeSemantics node =
    evaluate node [False] && not (evaluate node [True])

-- | The CORRECT CNOT BDD (XOR shape) evaluates to t XOR c
-- over all four (control, target) assignments.
xorNodeSemantics :: BddNode -> Bool
xorNodeSemantics node =
    evaluate node [False, False] == False
        && evaluate node [False, True] == True
        && evaluate node [True, False] == True
        && evaluate node [True, True] == False

-- | The LEGACY gateToBdd CNOT BDD evaluates to c AND t over
-- all four assignments (defect D-BDD-3, pinned, not hidden).
andNodeSemantics :: BddNode -> Bool
andNodeSemantics node =
    evaluate node [False, False] == False
        && evaluate node [False, True] == False
        && evaluate node [True, False] == False
        && evaluate node [True, True] == True

-- | Gate types / targets of a built circuit, in order.
gateSummary :: Circuit -> [(GateType, [Word32], [Word32])]
gateSummary circ =
    map (\g -> (gateType g, controlQubits g, targetQubits g)) (gates circ)

-- | Is the value a Left?
isLeftEither :: Either a b -> Bool
isLeftEither (Left _) = True
isLeftEither _ = False

-- | Is the value a Right?
isRightEither :: Either a b -> Bool
isRightEither (Right _) = True
isRightEither _ = False

-- ── Main ────────────────────────────────────────────────────

main :: IO ()
main = do
    putStrLn "OMEGA S8 (utqc-quantum: BDD -> Circ adapter) DRIVER"
    putStrLn "Rust fixtures: NOT RUN (no cargo/rustc on the host)."
    putStrLn "Rust #[test] vectors are checked by exact expected"
    putStrLn "values computed from the Rust source."
    putStrLn ""

    -- ── 1. Differential: Rust utqc-quantum #[test] vectors ──
    putStrLn "-- differential: Rust utqc-quantum tests --"
    d1 <- check "QFT(3,0): gate count == 10 (Rust: depth>0, validate ok)"
        (quantumGateCount (qftGates 3 0) == 10)
    d2 <- check "QFT(3,0): builds + validates through native Circ"
        (isRightEither (buildCircuitFromQuantumGates (qftGates 3 0)))
    d3 <- check "QFT(2,0): goldilocks == [3,100,1570,3,102]"
        (compileToGoldilocks (qftGates 2 0) == [3, 100, 1570, 3, 102])
    d4 <- check "QFT(2,0): gate count == 5 (goldilocks non-empty)"
        (quantumGateCount (qftGates 2 0) == 5
            && length (compileToGoldilocks (qftGates 2 0)) == 5)
    d5 <- check "QFT closed-form count matches construction (n=2,3)"
        (qftGateCount 2 == quantumGateCount (qftGates 2 0)
            && qftGateCount 3 == quantumGateCount (qftGates 3 0))
    d6 <- check "Grover(3,1): optimal_iterations == 2"
        (groverIterations 3 1 == 2)
    d7 <- check "Grover(3,1): gate count == 31 (Rust: depth>0)"
        (quantumGateCount (groverGates 3 1) == 31)
    d8 <- check "Grover(3,1): builds + validates through native Circ"
        (isRightEither (buildCircuitFromQuantumGates (groverGates 3 1)))
    d9 <- check "Grover(3,1): measurements == 3 (one per qubit)"
        (groverMeasurementCount 3 == 3)
    d10 <- check "QPE(2,2): gate count == 7 (Rust: depth>0)"
        (quantumGateCount (qpeGates 2 2) == 7)
    d11 <- check "QPE(2,2): builds + validates through native Circ"
        (isRightEither (buildCircuitFromQuantumGates (qpeGates 2 2)))
    d12 <- check "Shor(4): gate count == 7 (QPE on half the qubits)"
        (quantumGateCount (shorGates 4) == 7)
    d13 <- check "QFT(3,0): goldilocks == [3,100,1570,100,785,3,100,1570,3,102]"
        (compileToGoldilocks (qftGates 3 0)
            == [3, 100, 1570, 100, 785, 3, 100, 1570, 3, 102])
    d14 <- check "QFT(3,0): real wire depth (native circuitDepth) == 6"
        (case buildCircuitFromQuantumGates (qftGates 3 0) of
            Right circ -> quantumWireDepth circ == 6
            Left _ -> False)
    putStrLn ""

    -- ── 2. Differential: Rust utqc-bdd #[test] vectors ──────
    putStrLn "-- differential: Rust utqc-bdd tests --"
    d15 <- check "BDD: structuralEquivalent [CNOT 0 1] [CNOT 0 1] == Right ()"
        (structuralEquivalent [CnotGate 0 1] [CnotGate 0 1] == Right ())
    d16 <- check "BDD: structuralEquivalent CNOT vs SWAP == Left NotEquivalent"
        (structuralEquivalent [CnotGate 0 1] [NonBooleanGate "SWAP"]
            == Left NotEquivalent)
    d17 <- check "BDD: evaluate identity node (test_bdd_evaluate)"
        (evaluate (Variable 0 (Terminal False) (Terminal True)) [False] == False
            && evaluate (Variable 0 (Terminal False) (Terminal True)) [True] == True)
    d18 <- check "BDD: gateToBdd PauliX shape"
        (gateToBdd (PauliXGate 0)
            == Just (Variable 0 (Terminal True) (Terminal False)))
    d19 <- check "BDD: gateToBdd rejects non-Boolean gate (C11)"
        (gateToBdd (NonBooleanGate "Hadamard") == Nothing)
    putStrLn ""

    -- ── 3. Adapter: real BDDs via S7 ────────────────────────
    putStrLn "-- adapter: S7 BDD -> S8 Circ --"
    let pX0 = s7Payload "X0"
    putStrLn ("  S7 payload for X0: " ++ show pX0)
    a1 <- check "adapter X0: S7 produces a payload"
        (case pX0 of Just _ -> True; Nothing -> False)
    let cX0 = case pX0 of
            Just p -> circuitOfPayload p
            Nothing -> Left "no S7 payload"
    a2 <- check "adapter X0: builds a native Circuit"
        (isRightEither cX0)
    a3 <- checkDetail "adapter X0: gate is PauliX on wire 1"
        ("gates: " ++ show (either (const []) gateSummary cX0))
        (either (const False) (\c -> gateSummary c == [(PauliX, [], [1])]) cX0)
    a4 <- check "adapter X0: Circ encoding round-trips"
        (either (const False) roundTrips cX0)
    a5 <- check "adapter X0: BDD node is semantics-preserving NOT"
        (case pX0 of
            Just p -> case bddParse p of
                Right [node] -> notNodeSemantics node
                _ -> False
            Nothing -> False)
    let pC = s7Payload "C0,1"
    putStrLn ("  S7 payload for C0,1: " ++ show pC)
    let cC = case pC of
            Just p -> circuitOfPayload p
            Nothing -> Left "no S7 payload"
    a6 <- check "adapter C0,1: builds a native Circuit"
        (isRightEither cC)
    a7 <- checkDetail "adapter C0,1: gate is CNOT control 1 target 2"
        ("gates: " ++ show (either (const []) gateSummary cC))
        (either (const False) (\c -> gateSummary c == [(CNOT, [1], [2])]) cC)
    a8 <- check "adapter C0,1: Circ encoding round-trips"
        (either (const False) roundTrips cC)
    a9 <- check "adapter C0,1: legacy BDD evaluates to AND (D-BDD-3 pinned)"
        (case pC of
            Just p -> case bddParse p of
                Right [node] -> andNodeSemantics node && not (xorNodeSemantics node)
                _ -> False
            Nothing -> False)
    let pMulti = s7Payload "X0;C0,1;X2"
    let cMulti = case pMulti of
            Just p -> circuitOfPayload p
            Nothing -> Left "no S7 payload"
    a10 <- checkDetail "adapter X0;C0,1;X2: 3 gates in order (X, CNOT, X)"
        ("gates: " ++ show (either (const []) gateSummary cMulti))
        (either (const False)
            (\c -> gateSummary c
                == [(PauliX, [], [1]), (CNOT, [1], [2]), (PauliX, [], [3])])
            cMulti)
    a11 <- check "adapter X0;C0,1;X2: Circ encoding round-trips"
        (either (const False) roundTrips cMulti)
    let pDemon = s7Payload "C0,1;C1,2;C2,3"
    let cDemon = case pDemon of
            Just p -> circuitOfPayload p
            Nothing -> Left "no S7 payload"
    a12 <- checkDetail "adapter DemonHole-pattern C0,1;C1,2;C2,3: 3 CNOTs"
        ("gates: " ++ show (either (const []) gateSummary cDemon))
        (either (const False)
            (\c -> gateSummary c
                == [(CNOT, [1], [2]), (CNOT, [2], [3]), (CNOT, [3], [4])])
            cDemon)
    a13 <- check "adapter DemonHole-pattern: Circ encoding round-trips"
        (either (const False) roundTrips cDemon)
    a14 <- check "adapter: correct XOR-shaped CNOT BDD lowers, semantics-preserving"
        (case lowerNode (Variable 0
                (Variable 1 (Terminal False) (Terminal True))
                (Variable 1 (Terminal True) (Terminal False))) of
            Right [QDouble DGCNOT 0 1] ->
                xorNodeSemantics (Variable 0
                    (Variable 1 (Terminal False) (Terminal True))
                    (Variable 1 (Terminal True) (Terminal False)))
            _ -> False)
    a15 <- check "adapter: every S7 node lowers to exactly 1 gate (no silent drop)"
        (case pMulti of
            Just p -> case bddParse p of
                Right nodes ->
                    all (\n -> lowerGateCount n == 1) nodes
                        && all hasLowering nodes
                        && all lowerNodeOk nodes
                        && length nodes == 3
                _ -> False
            Nothing -> False)
    putStrLn ""

    -- ── 4. Handoffs: S7 -> S8 -> S9 ─────────────────────────
    putStrLn "-- handoffs: S7 -> S8 -> S9 --"
    let handoffS7 = bddEquivalence (unsafeTestArtifact "X0;C0,1")
    h1 <- check "S7->S8: bddEquivalence succeeds on X0;C0,1"
        (isRightEither handoffS7)
    let handoffS8 = case handoffS7 of
            Right bddArt -> quantumStage bddArt
            Left e -> Left e
    h2 <- check "S7->S8: quantumStage succeeds on the real S7 output"
        (isRightEither handoffS8)
    let qPayload = case handoffS8 of
            Right q -> artifactPayload q
            Left _ -> ""
    putStrLn ("  S8 Quantum payload: " ++ qPayload)
    h3 <- check "S7->S8: Quantum payload parses back to the same Circuit"
        (case handoffS8 of
            Right q ->
                case (circuitOfPayload (maybe "" artifactPayload (either (const Nothing) Just handoffS7)), circDecode (artifactPayload q)) of
                    (Right c1, Right c2) -> c1 == c2
                    _ -> False
            Left _ -> False)
    let handoffS9 = case handoffS8 of
            Right q -> linearCheck q
            Left e -> Left e
    h4 <- check "S8->S9: linearCheck allocates the Quantum payload"
        (isRightEither handoffS9)
    h5 <- check "S8->S9: Linear payload is the Quantum payload unchanged"
        (case (handoffS8, handoffS9) of
            (Right q, Right lin) -> artifactPayload lin == artifactPayload q
            _ -> False)
    h6 <- check "S7 negative: bddEquivalence rejects non-Boolean H0"
        (isLeftEither (bddEquivalence (unsafeTestArtifact "H0")))
    putStrLn ""

    -- ── 5. Determinism + seal ───────────────────────────────
    putStrLn "-- determinism + seal --"
    let run1 = case handoffS7 of
            Right bddArt -> quantumStage bddArt
            Left e -> Left e
        run2 = case handoffS7 of
            Right bddArt -> quantumStage bddArt
            Left e -> Left e
    s1 <- check "determinism: quantumStage twice gives identical payloads"
        (case (run1, run2) of
            (Right q1, Right q2) -> artifactPayload q1 == artifactPayload q2
            _ -> False)
    let seal1 = quantumSeal qPayload
        seal2 = quantumSeal qPayload
    putStrLn ("  seal: " ++ sealHash seal1)
    s2 <- check "determinism: seal twice gives identical seal hash"
        (sealHash seal1 == sealHash seal2)
    s3 <- check "seal: verifySeal recomputation passes"
        (verifySeal seal1)
    s4 <- check "seal: hash is 64 hex characters"
        (length (sealHash seal1) == 64
            && all (\c -> (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')) (sealHash seal1))
    putStrLn ""

    -- ── 6. Negative controls ────────────────────────────────
    putStrLn "-- negative controls --"
    n1 <- check "neg: unparseable payload (truncated) rejected"
        (isLeftEither (quantumStage (unsafeTestArtifact "Variable 0 (Terminal True"))
            && isLeftEither (bddParse "Variable 0 (Terminal True"))
    n2 <- check "neg: garbage payload rejected"
        (isLeftEither (quantumStage (unsafeTestArtifact "garbage")))
    n3 <- check "neg: Terminal node has no lowering (rejected, named)"
        (case quantumStage (unsafeTestArtifact "[Terminal True]") of
            Left _ -> True
            Right _ -> False)
    n4 <- check "neg: identity BDD node has no lowering (rejected)"
        (isLeftEither (quantumStage
            (unsafeTestArtifact "[Variable 0 (Terminal False) (Terminal True)]")))
    n5 <- check "neg: Hadamard constant-True node rejected (C11 enforced)"
        (isLeftEither (quantumStage
            (unsafeTestArtifact "[Variable 0 (Terminal True) (Terminal True)]")))
    n6 <- check "neg: degenerate CNOT (control == target) rejected"
        (isLeftEither (quantumStage
            (unsafeTestArtifact "[Variable 0 (Terminal False) (Variable 0 (Terminal False) (Terminal True))]")))
    n7 <- check "neg: empty BDD list rejected"
        (isLeftEither (quantumStage (unsafeTestArtifact "[]")))
    n8 <- check "neg: corrupted seal rejected by recomputation"
        (not (verifySeal (seal1 { sealHash = "00" ++ drop 2 (sealHash seal1) })))
    n9 <- check "neg: seal with tampered artifact field rejected by recomputation"
        (not (verifySeal (seal1 { sealArtifact = qPayload ++ " " })))
    n10 <- check "neg: buildCircuitFromQuantumGates rejects empty gate list"
        (isLeftEither (buildCircuitFromQuantumGates []))
    n11 <- check "neg: lowerNode error names the unlowerable node"
        (case lowerNode (Terminal True) of
            Left msg -> "Terminal True" `isInfixOf` msg
            Right _ -> False)
    putStrLn ""

    -- ── Totals ──────────────────────────────────────────────
    let results =
            [d1, d2, d3, d4, d5, d6, d7, d8, d9, d10, d11, d12, d13, d14
            , d15, d16, d17, d18, d19
            , a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15
            , h1, h2, h3, h4, h5, h6
            , s1, s2, s3, s4
            , n1, n2, n3, n4, n5, n6, n7, n8, n9, n10, n11]
        passed = length (filter id results)
        total = length results
    putStrLn ("TOTAL: " ++ show passed ++ "/" ++ show total ++ " PASS")
    putStrLn "Differential Rust vectors: 14 quantum + 5 bdd (Rust NOT RUN)."
    putStrLn "Adapter: 15. Handoffs: 6. Determinism/seal: 4."
    putStrLn "Negative controls: 11 (all rejected by a real failure path)."
    if passed == total then exitSuccess else exitFailure
