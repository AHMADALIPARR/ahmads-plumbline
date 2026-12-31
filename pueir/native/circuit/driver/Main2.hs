-- PUEIR-002 driver: native circuit algebra closure.
-- GHC 8.10.7, base only. Modes:
--   circ            native Circ algebra checks
--   inverse         reverse_geometry semantics (inverse) checks
--   semantics       state-vector reference checks (tolerance 1e-9)
--   demonhole-circ  Circ-based DemonHole fixtures + recurrence
--   validators      canonical validation corpus (writes ../go/corpus.sexp)
--   crosscheck-v2 <path>  compare a Go v2 decoded file against the
--                         Circ-built N=2 DemonHole circuit
--   all             circ + inverse + semantics + demonhole-circ +
--                   validators (crosscheck-v2 runs after the Go step)
module Main where

import Data.Complex (Complex (..))
import Data.Ratio ((%))
import Data.Word (Word16, Word32)
import System.Environment (getArgs)
import System.Exit (exitFailure, exitSuccess)
import System.IO (BufferMode (LineBuffering), hSetBuffering, stdout)

import SExpr (SExpr (..), parseSExpr, printSExpr)
import CircuitSExpr (atomText, decodeCircuit, decodeGate, decodeManifest,
                     decodeTrace, decodeWire, demonholeSExpr, encodeCircuit,
                     encodeGate, encodeManifest, encodeTrace, encodeWire,
                     listToMaybe, lookupField, mkGate, mkWire, readWord16,
                     readWord32)
import Circ (Circ, CircError (..), CircState (..), cnotGate,
             controlledPhase, emitComment, emitGate, emptyCircState,
             execCirc, freshWire, gateH, gateRZ, gateT, gateX, gateY,
             gateZ, runCirc, swapGate, validateRegisters)
import DemonHoleCirc (demonholeCirc, demonholeCount, demonholeGates)
import Inverse (composeCircuits, inverseCircuit, invertGate)
import Semantics (applyCircuit, applyGate, basisState, normSq, stateApproxEq)
import Quipper.Circuit (Circuit (..), CircuitError (..),
                        circuitDepth, qubitCount, validateCircuit, validateWire)
import Quipper.Gates (Gate (..), GateError (..), GateType (..), WireType (..),
                       validateGate)
import Quipper.Turing (Manifest (..), Trace (..), TuringError (..),
                       errorCode, fromCircuitError, validateManifest,
                       validateTrace)

-- ----------------------------------------------------------------------
-- Harness

data Counts = Counts { passed :: Int, failed :: Int } deriving (Eq, Show)

start :: Counts
start = Counts 0 0

check :: Counts -> String -> Bool -> IO Counts
check cs name True = do
  putStrLn ("PASS " ++ name)
  return cs { passed = passed cs + 1 }
check cs name False = do
  putStrLn ("FAIL " ++ name)
  return cs { failed = failed cs + 1 }

checkEq :: (Eq a, Show a) => Counts -> String -> a -> a -> IO Counts
checkEq cs name expected got =
  check cs (name ++ " (expected " ++ show expected ++ ", got " ++ show got ++ ")") (expected == got)

finish :: Counts -> IO ()
finish cs = do
  putStrLn ("checks passed: " ++ show (passed cs) ++ ", failed: " ++ show (failed cs))
  if failed cs == 0 then exitSuccess else exitFailure

isUnsupported :: Either CircError a -> Bool
isUnsupported (Left (CircUnsupported _)) = True
isUnsupported _ = False

-- ----------------------------------------------------------------------
-- Mode: circ (native Circ algebra)

circChecks :: IO Counts
circChecks = do
  let cs0 = start
  cs1 <- checkEq cs0 "circ: pure value"
    (Right (42, emptyCircState)) (runCirc (return 42 :: Circ Int) emptyCircState)
  cs2 <- checkEq cs1 "circ: fmap"
    (Right (42, emptyCircState)) (runCirc (fmap (+ 1) (return 41 :: Circ Int)) emptyCircState)
  let comp = do
        gateH 0
        cnotGate 0 1
        gateRZ 0.5 1
  cs3 <- case execCirc 1 comp of
    Left e -> check cs2 ("circ: sequential composition (error: " ++ show e ++ ")") False
    Right (_, circ, notes) -> do
      a <- checkEq cs2 "circ: gate order and ids"
        [ mkGate 1 Hadamard [] [0] Nothing
        , mkGate 2 CNOT [0] [1] Nothing
        , mkGate 3 Rz [] [1] (Just 0.5)
        ] (gates circ)
      b <- checkEq a "circ: no comments" [] notes
      return b
  let alloc = do
        w1 <- freshWire Qubit 1
        w2 <- freshWire Qubit 1
        w3 <- freshWire Classical 2
        return (w1, w2, w3)
  cs4 <- case runCirc alloc emptyCircState of
    Left e -> check cs3 ("circ: fresh wire allocation (error: " ++ show e ++ ")") False
    Right (ids, st) -> do
      a <- checkEq cs3 "circ: fresh wire ids 1,2,3" (1, 2, 3) ids
      b <- checkEq a "circ: wires recorded"
        [ mkWire 1 Qubit 1 False False
        , mkWire 2 Qubit 1 False False
        , mkWire 3 Classical 2 False False
        ] (csWires st)
      return b
  let bad = do
        gateH 0
        emitGate CNOT [] [1] Nothing
        gateH 1
  cs5 <- checkEq cs4 "circ: invalid gate fails typed"
    (Left (CircGate (InvalidControlCount 1)) :: Either CircError ((), Circuit, [(Word32, String)]))
    (execCirc 1 bad)
  let withNotes = do
        emitComment "before"
        gateH 0
        gateH 1
        emitComment "after"
      withoutNotes = do
        gateH 0
        gateH 1
  cs6 <- case (execCirc 1 withNotes, execCirc 1 withoutNotes) of
    (Right (_, c1, n1), Right (_, c2, _)) -> do
      a <- checkEq cs5 "circ: comments do not change gates" (gates c2) (gates c1)
      b <- checkEq a "circ: comments do not change depth" (circuitDepth c2) (circuitDepth c1)
      c <- checkEq b "circ: comment positions and text"
        [(0, "before"), (2, "after")] n1
      return c
    _ -> check cs5 "circ: comment metadata" False
  cs7 <- checkEq cs6 "circ: equal registers validate"
    (Right ((), emptyCircState)) (runCirc (validateRegisters [1, 2] [3, 4]) emptyCircState)
  cs8 <- checkEq cs7 "circ: unequal registers fail typed"
    (Left (CircRegisterMismatch 2 1) :: Either CircError ((), CircState))
    (runCirc (validateRegisters [1, 2] [3]) emptyCircState)
  cs9 <- checkEq cs8 "circ: deterministic construction order"
    (execCirc 1 comp) (execCirc 1 comp)
  cs10 <- checkEq cs9 "circ: empty circuit rejected at finalization"
    (Left (CircCircuit EmptyCircuit) :: Either CircError ((), Circuit, [(Word32, String)]))
    (execCirc 1 (return ()))
  let allGates = do
        gateH 0
        gateX 0
        gateY 0
        gateZ 0
        gateT 0
        gateRZ 0.5 0
        controlledPhase 0.25 0 1
        cnotGate 0 1
        swapGate 0 1
  cs11 <- case execCirc 1 allGates of
    Left e -> check cs10 ("circ: consumed gate applications (error: " ++ show e ++ ")") False
    Right (_, circ, _) -> checkEq cs10 "circ: consumed gate applications"
      -- PUEIR-005: the consumed controlledPhase now emits the native
      -- ControlledPhase gate (recovered convention), not ControlledRz.
      [Hadamard, PauliX, PauliY, PauliZ, T, Rz, ControlledPhase, CNOT, SWAP]
      (map gateType (gates circ))
  return cs11

-- ----------------------------------------------------------------------
-- Mode: inverse (reverse_geometry semantics)

inverseChecks :: IO Counts
inverseChecks = do
  let cs0 = start
      g1 = mkGate 1 Hadamard [] [0] Nothing
      gX = mkGate 2 PauliX [] [0] Nothing
      gY = mkGate 3 PauliY [] [0] Nothing
      gZ = mkGate 4 PauliZ [] [0] Nothing
      gRx = mkGate 5 Rx [] [0] (Just 0.5)
      gRz = mkGate 6 Rz [] [0] (Just 0.25)
      gCRz = mkGate 7 ControlledRz [0] [1] (Just 1.0)
      gCnot = mkGate 8 CNOT [0] [1] Nothing
      gSwap = mkGate 9 SWAP [] [0, 1] Nothing
      gQft = mkGate 10 QFT [] [0] Nothing
      gQfti = mkGate 11 QFTInverse [] [0] Nothing
  cs1 <- checkEq cs0 "inverse: Hadamard self-inverse" (Right g1) (invertGate g1)
  cs2 <- checkEq cs1 "inverse: PauliX self-inverse" (Right gX) (invertGate gX)
  cs3 <- checkEq cs2 "inverse: PauliY self-inverse" (Right gY) (invertGate gY)
  cs4 <- checkEq cs3 "inverse: PauliZ self-inverse" (Right gZ) (invertGate gZ)
  cs5 <- checkEq cs4 "inverse: CNOT self-inverse" (Right gCnot) (invertGate gCnot)
  cs6 <- checkEq cs5 "inverse: SWAP self-inverse" (Right gSwap) (invertGate gSwap)
  cs7 <- checkEq cs6 "inverse: Rx negates parameter"
    (Right (mkGate 5 Rx [] [0] (Just (-0.5)))) (invertGate gRx)
  cs8 <- checkEq cs7 "inverse: Rz negates parameter"
    (Right (mkGate 6 Rz [] [0] (Just (-0.25)))) (invertGate gRz)
  cs9 <- checkEq cs8 "inverse: ControlledRz negates parameter"
    (Right (mkGate 7 ControlledRz [0] [1] (Just (-1.0)))) (invertGate gCRz)
  cs10 <- checkEq cs9 "inverse: QFT -> QFTInverse"
    (Right (gQft { gateType = QFTInverse })) (invertGate gQft)
  cs11 <- checkEq cs10 "inverse: QFTInverse -> QFT"
    (Right (gQfti { gateType = QFT })) (invertGate gQfti)
  cs12 <- check cs11 "inverse: S rejected"
    (isUnsupported (invertGate (mkGate 20 S [] [0] Nothing)))
  -- PUEIR-005: T is now invertible (T -> TDagger); S/SGate/TGate
  -- remain unrepresentable (no S-dagger GateType).
  cs13 <- checkEq cs12 "inverse: T -> TDagger"
    (Right (mkGate 20 TDagger [] [0] Nothing)) (invertGate (mkGate 20 T [] [0] Nothing))
  cs13a <- checkEq cs13 "inverse: TDagger -> T"
    (Right (mkGate 20 T [] [0] Nothing)) (invertGate (mkGate 20 TDagger [] [0] Nothing))
  cs13b <- checkEq cs13a "inverse: ControlledPhase negates parameter"
    (Right (mkGate 20 ControlledPhase [0] [1] (Just (-0.75)))) (invertGate (mkGate 20 ControlledPhase [0] [1] (Just 0.75)))
  cs14 <- check cs13b "inverse: SGate rejected"
    (isUnsupported (invertGate (mkGate 20 SGate [] [0] Nothing)))
  cs15 <- check cs14 "inverse: TGate rejected"
    (isUnsupported (invertGate (mkGate 20 TGate [] [0] Nothing)))
  cs16 <- check cs15 "inverse: Measure rejected"
    (isUnsupported (invertGate (mkGate 20 Measure [] [0] Nothing)))
  cs17 <- check cs16 "inverse: ControlledU rejected"
    (isUnsupported (invertGate (mkGate 20 ControlledU [0] [1] Nothing)))
  cs18 <- checkEq cs17 "inverse: parameterless Rx rejected"
    (Left (CircGate (MissingParameter Rx)) :: Either CircError Gate)
    (invertGate (mkGate 20 Rx [] [0] Nothing))
  let u = Circuit 1
        [ mkGate 1 Hadamard [] [0] Nothing
        , mkGate 2 CNOT [0] [1] Nothing
        , mkGate 3 Rz [] [1] (Just 0.5)
        ]
        [ mkWire 1 Qubit 1 False False, mkWire 2 Qubit 1 False False ]
      v = Circuit 1
        [ mkGate 1 Hadamard [] [1] Nothing
        , mkGate 2 CNOT [1] [0] Nothing
        ]
        [ mkWire 1 Qubit 1 False False, mkWire 2 Qubit 1 False False ]
  cs19 <- checkEq cs18 "inverse: inverse(identity) = identity"
    (Right (Circuit 1 [] [] :: Circuit)) (inverseCircuit (Circuit 1 [] []))
  cs20 <- checkEq cs19 "inverse: inverse(inverse(U)) = U"
    (Right u) (inverseCircuit u >>= inverseCircuit)
  let uv = composeCircuits u v
  cs21 <- case (inverseCircuit uv, inverseCircuit v, inverseCircuit u) of
    (Right invUV, Right invV, Right invU) ->
      checkEq cs20 "inverse: inverse(U compose V) = inverse(V) compose inverse(U)"
        invUV (composeCircuits invV invU)
    _ -> check cs20 "inverse: inverse(U compose V) = inverse(V) compose inverse(U)" False
  let withT = Circuit 1
        [ mkGate 1 T [] [0] Nothing ]
        [ mkWire 1 Qubit 1 False False ]
  -- PUEIR-005: a circuit containing T IS now invertible (T -> TDagger).
  cs22 <- checkEq cs21 "inverse: circuit containing T inverts (T -> TDagger)"
    (Right (Circuit 1 [mkGate 1 TDagger [] [0] Nothing]
      [ mkWire 1 Qubit 1 False False ] :: Circuit)) (inverseCircuit withT)
  return cs22

-- ----------------------------------------------------------------------
-- Mode: semantics (state-vector reference, tolerance 1e-9)

semanticsChecks :: IO Counts
semanticsChecks = do
  let cs0 = start
      sq2 = 1 / sqrt 2 :: Double
      checkState cs name expected got = case got of
        Left e -> check cs (name ++ " (error: " ++ e ++ ")") False
        Right v -> check cs
          (name ++ " (expected " ++ show expected ++ ", got " ++ show v ++ ")")
          (stateApproxEq expected v)
      h0 = mkGate 1 Hadamard [] [0] Nothing
      x0 = mkGate 1 PauliX [] [0] Nothing
      z1 = mkGate 1 PauliZ [] [0] Nothing
      s1 = mkGate 1 S [] [0] Nothing
      t1 = mkGate 1 T [] [0] Nothing
      rxPi = mkGate 1 Rx [] [0] (Just pi)
      rz05 = mkGate 1 Rz [] [0] (Just 0.5)
      cnot01 = mkGate 1 CNOT [0] [1] Nothing
      cz01 = mkGate 1 CZ [0] [1] Nothing
      swap01 = mkGate 1 SWAP [] [0, 1] Nothing
  cs1 <- checkState cs0 "semantics: X|0> = |1>" [0, 1]
    (applyGate 1 x0 (basisState 1 0))
  cs2 <- checkState cs1 "semantics: H|0> = (|0>+|1>)/sqrt2" [sq2 :+ 0, sq2 :+ 0]
    (applyGate 1 h0 (basisState 1 0))
  cs3 <- checkState cs2 "semantics: Z|1> = -|1>" [0, -1]
    (applyGate 1 z1 (basisState 1 1))
  cs4 <- checkState cs3 "semantics: S|1> = i|1>" [0, 0 :+ 1]
    (applyGate 1 s1 (basisState 1 1))
  cs5 <- checkState cs4 "semantics: T|1> = e^(i pi/4)|1>"
    [0, cos (pi / 4) :+ sin (pi / 4)]
    (applyGate 1 t1 (basisState 1 1))
  cs6 <- checkState cs5 "semantics: Rx(pi)|0> = -i|1>" [0, 0 :+ (-1)]
    (applyGate 1 rxPi (basisState 1 0))
  cs7 <- checkState cs6 "semantics: Rz(0.5)|0> = e^(-i 0.25)|0>"
    [exp (0 :+ (-0.25)), 0]
    (applyGate 1 rz05 (basisState 1 0))
  cs8 <- checkState cs7 "semantics: Bell preparation (|00>+|11>)/sqrt2"
    [sq2 :+ 0, 0, 0, sq2 :+ 0]
    (applyCircuit 2 [h0, cnot01] (basisState 2 0))
  cs9 <- case applyCircuit 2 [h0, cnot01] (basisState 2 0) of
    Left e -> check cs8 ("semantics: Bell norm (error: " ++ e ++ ")") False
    Right v -> check cs8 "semantics: Bell norm squared = 1"
      (abs (normSq v - 1) < 1e-9)
  cs10 <- checkState cs9 "semantics: H.H = identity on |0>"
    (basisState 1 0)
    (applyCircuit 1 [h0, h0] (basisState 1 0))
  cs11 <- case (applyGate 1 (mkGate 1 Rz [] [0] (Just 0.5)) (basisState 1 0),
                applyCircuit 1
                  [ mkGate 1 Rz [] [0] (Just 0.3)
                  , mkGate 2 Rz [] [0] (Just 0.2)
                  ] (basisState 1 0)) of
    (Right e, Right v) -> check cs10 "semantics: Rz(0.3) Rz(0.2) = Rz(0.5) on |0>"
      (stateApproxEq e v)
    _ -> check cs10 "semantics: Rz(0.3) Rz(0.2) = Rz(0.5) on |0>" False
  cs12 <- checkState cs11 "semantics: CNOT.CNOT = identity on |10>"
    (basisState 2 1)
    (applyCircuit 2 [cnot01, cnot01] (basisState 2 1))
  -- Inverse composition: U then inverse(U) restores |00>.
  let uGates =
        [ mkGate 1 Hadamard [] [0] Nothing
        , mkGate 2 CNOT [0] [1] Nothing
        , mkGate 3 Rz [] [1] (Just 0.5)
        ]
      uCirc = Circuit 1 uGates
        [ mkWire 1 Qubit 1 False False, mkWire 2 Qubit 1 False False ]
  cs13 <- case inverseCircuit uCirc of
    Left e -> check cs12 ("semantics: inverse composition (inverse error: " ++ show e ++ ")") False
    Right inv -> checkState cs12 "semantics: inverse(U) compose U = identity on |00>"
      (basisState 2 0)
      (applyCircuit 2 (gates inv) =<< applyCircuit 2 uGates (basisState 2 0))
  cs14 <- checkState cs13 "semantics: Rz(0.7) Rz(-0.7) = identity on |0>"
    (basisState 1 0)
    (applyCircuit 1
      [ mkGate 1 Rz [] [0] (Just 0.7)
      , mkGate 2 Rz [] [0] (Just (-0.7))
      ] (basisState 1 0))
  cs15 <- checkState cs14 "semantics: CNOT flips target when control is |1>"
    (basisState 2 3)
    (applyGate 2 cnot01 (basisState 2 1))
  cs16 <- checkState cs15 "semantics: CNOT leaves target when control is |0>"
    (basisState 2 0)
    (applyGate 2 cnot01 (basisState 2 0))
  cs17 <- checkState cs16 "semantics: CZ adds phase when both are |1>"
    [0, 0, 0, -1]
    (applyGate 2 cz01 (basisState 2 3))
  cs18 <- checkState cs17 "semantics: CZ leaves |10> unchanged"
    (basisState 2 1)
    (applyGate 2 cz01 (basisState 2 1))
  cs19 <- checkState cs18 "semantics: SWAP exchanges |01> and |10>"
    (basisState 2 2)
    (applyGate 2 swap01 (basisState 2 1))
  cs20 <- checkState cs19 "semantics: Toffoli flips target when both controls are |1>"
    (basisState 3 6)
    (applyGate 3 (mkGate 1 Toffoli [1, 2] [0] Nothing) (basisState 3 7))
  cs21 <- checkState cs20 "semantics: Toffoli leaves |011> unchanged"
    (basisState 3 3)
    (applyGate 3 (mkGate 1 Toffoli [1, 2] [0] Nothing) (basisState 3 3))
  cs22 <- check cs21 "semantics: out-of-range target rejected"
    (case applyGate 2 (mkGate 1 Hadamard [] [2] Nothing) (basisState 2 0) of
      Left _ -> True
      Right _ -> False)
  cs23 <- check cs22 "semantics: out-of-range control rejected"
    (case applyGate 2 (mkGate 1 CNOT [5] [0] Nothing) (basisState 2 0) of
      Left _ -> True
      Right _ -> False)
  cs24 <- check cs23 "semantics: wrong-length state rejected"
    (case applyGate 2 h0 [1, 0, 0] of
      Left _ -> True
      Right _ -> False)
  cs25 <- check cs24 "semantics: Measure rejected (not unitary)"
    (case applyGate 1 (mkGate 1 Measure [] [0] Nothing) (basisState 1 0) of
      Left _ -> True
      Right _ -> False)
  return cs25

-- ----------------------------------------------------------------------
-- Mode: demonhole-circ (Circ-based DemonHole fixtures)

demonholeCircChecks :: IO Counts
demonholeCircChecks = do
  let cs0 = start
      g = 1 % 2 :: Rational
      beta = 1 % 1 :: Rational
      countCheck cs n = case demonholeGates g beta n of
        Left e -> check cs ("demonhole-circ: N=" ++ show n ++ " (error: " ++ show e ++ ")") False
        Right gs -> checkEq cs ("demonhole-circ: gate count N=" ++ show n)
          (demonholeCount n) (length gs)
  cs1 <- countCheck cs0 0
  cs2 <- countCheck cs1 1
  cs3 <- countCheck cs2 2
  cs4 <- countCheck cs3 3
  cs5 <- countCheck cs4 4
  cs6 <- countCheck cs5 5
  -- N=0 produces 0 gates; the validated finalization rejects the
  -- empty circuit as EmptyCircuit (the original validateCircuit rule).
  cs6a <- checkEq cs6 "demonhole-circ: N=0 empty circuit rejected by validation"
    (Left (CircCircuit EmptyCircuit) :: Either CircError (Circuit, [(Word32, String)]))
    (demonholeCirc g beta 0)
  let expectedN2 = Circuit 1
        [ mkGate 1 Hadamard [] [1] Nothing
        , mkGate 2 CNOT [1] [2] Nothing
        , mkGate 3 T [] [2] Nothing
        , mkGate 4 Hadamard [] [3] Nothing
        , mkGate 5 CNOT [3] [4] Nothing
        , mkGate 6 T [] [4] Nothing
        , mkGate 7 CNOT [1] [3] Nothing
        , mkGate 8 Rz [] [3] (Just 0.5)
        , mkGate 9 CNOT [1] [3] Nothing
        , mkGate 10 SWAP [] [1, 3] Nothing
        , mkGate 11 CNOT [2] [4] Nothing
        , mkGate 12 Rz [] [4] (Just 0.5)
        , mkGate 13 CNOT [2] [4] Nothing
        , mkGate 14 SWAP [] [2, 4] Nothing
        , mkGate 15 CNOT [1] [3] Nothing
        , mkGate 16 Rz [] [3] (Just 0.25)
        , mkGate 17 CNOT [1] [3] Nothing
        , mkGate 18 CNOT [2] [4] Nothing
        , mkGate 19 Rz [] [4] (Just 0.25)
        , mkGate 20 CNOT [2] [4] Nothing
        , mkGate 21 T [] [2] Nothing
        , mkGate 22 CNOT [1] [2] Nothing
        , mkGate 23 Hadamard [] [1] Nothing
        , mkGate 24 T [] [4] Nothing
        , mkGate 25 CNOT [3] [4] Nothing
        , mkGate 26 Hadamard [] [3] Nothing
        ]
        [ mkWire 1 Qubit 1 False False
        , mkWire 2 Qubit 1 False False
        , mkWire 3 Qubit 1 False False
        , mkWire 4 Qubit 1 False False
        ]
  cs7 <- case demonholeCirc g beta 2 of
    Left e -> check cs6a ("demonhole-circ: N=2 literal (error: " ++ show e ++ ")") False
    Right (circ, notes) -> do
      a <- checkEq cs6a "demonhole-circ: N=2 circuit == hand-derived literal" expectedN2 circ
      b <- checkEq a "demonhole-circ: N=2 depth 11" 11 (circuitDepth circ)
      c <- checkEq b "demonhole-circ: N=2 qubit count 4" 4 (qubitCount circ)
      d <- checkEq c "demonhole-circ: comments"
        [(0, "--- BEGIN AHMADS PLUMBLINE: DEMON HOLE U_DH ---")
        , (26, "--- END AHMADS PLUMBLINE: STATE TRANSFERRED TO SHADOW HORIZON ---")]
        notes
      return d
  cs8 <- checkEq cs7 "demonhole-circ: unequal registers fail typed"
    (Left (CircRegisterMismatch 2 3) :: Either CircError ((), CircState))
    (runCirc (validateRegisters [1, 2] [3, 4, 5]) emptyCircState)
  cs9 <- case demonholeCirc g beta 2 of
    Left e -> check cs8 ("demonhole-circ: S-expr round-trip (error: " ++ show e ++ ")") False
    Right (circ, _) -> do
      let form = encodeCircuit circ
      a <- checkEq cs8 "demonhole-circ: S-expr round-trip" (Right circ) (decodeCircuit form)
      b <- check a "demonhole-circ: canonical print idempotent"
        (printSExpr form == printSExpr (encodeCircuit circ))
      writeFile "../../kernel/go/cross-fixture-v2.sexp" (printSExpr form ++ "\n")
      return b
  let dhForm = demonholeSExpr g beta (1 % 100) 2
      dhText = printSExpr dhForm
  cs10 <- checkEq cs9 "demonhole-circ: geometry expression round-trips"
    (Right dhForm) (parseSExpr dhText)
  cs11 <- check cs10 "demonhole-circ: geometry node is distinct from circuit"
    ("(geometry (model morris-thorne) (throat-radius 1))" `isInfixOf` dhText
      && not ("(gate " `isInfixOf` dhText))
  return cs11
  where
    isInfixOf needle hay = any (needle `isPrefixOf`) (tails hay)
    isPrefixOf [] _ = True
    isPrefixOf _ [] = False
    isPrefixOf (x : xs) (y : ys) = x == y && isPrefixOf xs ys
    tails [] = [[]]
    tails l@(_ : xs) = l : tails xs

-- ----------------------------------------------------------------------
-- Mode: validators (canonical validation corpus)

data CorpusCase = CorpusCase
  { ccKind :: String
  , ccForm :: SExpr
  , ccExpect :: Word16
  }

corpusCases :: [CorpusCase]
corpusCases =
  [ -- gates (7 = ErrInvalidGate; 0 = accept)
    CorpusCase "gate" (encodeGate (mkGate 1 Hadamard [] [0] Nothing)) 0
  , CorpusCase "gate" (encodeGate (mkGate 2 CNOT [0] [1] Nothing)) 0
  , CorpusCase "gate" (encodeGate (mkGate 3 Rx [] [0] (Just 0.5))) 0
  , CorpusCase "gate" (encodeGate (mkGate 4 Rz [] [0] (Just (-0.25)))) 0
  , CorpusCase "gate" (encodeGate (mkGate 5 ControlledRz [0] [1] (Just 1.0))) 0
  , CorpusCase "gate" (encodeGate (mkGate 6 ControlledU [0] [1] Nothing)) 0
  , CorpusCase "gate" (encodeGate (mkGate 7 ControlledU [0] [1] (Just 0.5))) 0
  , CorpusCase "gate" (encodeGate (mkGate 0 Hadamard [] [0] Nothing)) 7
  , CorpusCase "gate" (encodeGate (mkGate 8 CNOT [] [1] Nothing)) 7
  , CorpusCase "gate" (encodeGate (mkGate 9 Toffoli [0] [1, 2] Nothing)) 7
  , CorpusCase "gate" (encodeGate (mkGate 10 SWAP [] [0] Nothing)) 7
  , CorpusCase "gate" (encodeGate (mkGate 11 Rx [] [0] Nothing)) 7
  , CorpusCase "gate" (encodeGate (mkGate 12 Hadamard [] [0] (Just 0.5))) 7
  , CorpusCase "gate" (encodeGate (mkGate 13 CNOT [0] [1] (Just 0.5))) 7
  , CorpusCase "gate" (encodeGate (mkGate 14 Measure [] [0, 1] Nothing)) 7
  , CorpusCase "gate" (encodeGate (mkGate 15 Hadamard [] [] Nothing)) 7
    -- wires
  , CorpusCase "wire" (encodeWire (mkWire 1 Qubit 1 False False)) 0
  , CorpusCase "wire" (encodeWire (mkWire 2 Classical 2 False False)) 0
  , CorpusCase "wire" (encodeWire (mkWire 0 Qubit 1 False False)) 7
  , CorpusCase "wire" (encodeWire (mkWire 4 Qubit 0 False False)) 7
  , CorpusCase "wire" (encodeWire (mkWire 5 Qubit 2 False False)) 7
    -- circuits
  , CorpusCase "circuit" (encodeCircuit (Circuit 1
      [mkGate 1 Hadamard [] [0] Nothing]
      [mkWire 1 Qubit 1 False False])) 0
  , CorpusCase "circuit" (encodeCircuit (Circuit 0
      [mkGate 1 Hadamard [] [0] Nothing]
      [mkWire 1 Qubit 1 False False])) 1
  , CorpusCase "circuit" (encodeCircuit (Circuit 1
      []
      [mkWire 1 Qubit 1 False False])) 6
  , CorpusCase "circuit" (encodeCircuit (Circuit 1
      [mkGate 1 CNOT [] [1] Nothing]
      [mkWire 1 Qubit 1 False False])) 7
  , CorpusCase "circuit" (encodeCircuit (Circuit 1
      [mkGate 1 Hadamard [] [0] Nothing]
      [mkWire 1 Qubit 1 False False, mkWire 1 Qubit 1 False False])) 8
  , CorpusCase "circuit" (encodeCircuit (Circuit 1
      [mkGate 1 Hadamard [] [0] Nothing]
      [mkWire 0 Qubit 1 False False])) 7
    -- manifests
  , CorpusCase "manifest" (encodeManifest (Manifest 1 1 1 0 3)) 0
  , CorpusCase "manifest" (encodeManifest (Manifest 0 1 1 0 3)) 1
  , CorpusCase "manifest" (encodeManifest (Manifest 1 0 1 0 3)) 1
  , CorpusCase "manifest" (encodeManifest (Manifest 1 1 0 0 3)) 6
  , CorpusCase "manifest" (encodeManifest (Manifest 1 1 1 0 101)) 2
    -- traces
  , CorpusCase "trace" (encodeTrace (Trace 1 1 100 100)) 0
  , CorpusCase "trace" (encodeTrace (Trace 0 1 100 100)) 1
  , CorpusCase "trace" (encodeTrace (Trace 1 0 100 100)) 6
  , CorpusCase "trace" (encodeTrace (Trace 1 1 0 0)) 6
  , CorpusCase "trace" (encodeTrace (Trace 1 1 100 101)) 3
  ]

encodeCase :: CorpusCase -> SExpr
encodeCase cc = List
  [ Atom "case"
  , List [Atom "kind", Atom (ccKind cc)]
  , ccForm cc
  , List [Atom "expect", Atom (show (ccExpect cc))]
  ]

findRecord :: String -> [SExpr] -> Maybe SExpr
findRecord _ [] = Nothing
findRecord k (f@(List (Atom h : _)) : xs)
  | h == k = Just f
  | otherwise = findRecord k xs
findRecord k (_ : xs) = findRecord k xs

-- Evaluate one parsed corpus case to its TuringError code.
evalCase :: SExpr -> Either String Word16
evalCase (List (Atom "case" : rest)) = do
  kind <- maybe (Left "case: missing kind") Right
    (lookupField "kind" rest >>= listToMaybe >>= atomText)
  case kind of
    "gate" -> do
      form <- maybe (Left "case: missing gate form") Right (findRecord "gate" rest)
      g <- decodeGate form
      return $ case validateGate g of
        Right _ -> 0
        Left e -> errorCode (fromCircuitError (GateValidationFailed e))
    "wire" -> do
      form <- maybe (Left "case: missing wire form") Right (findRecord "wire" rest)
      w <- decodeWire form
      return $ case validateWire w of
        Right _ -> 0
        Left e -> errorCode (fromCircuitError e)
    "circuit" -> do
      form <- maybe (Left "case: missing circuit form") Right (findRecord "circuit" rest)
      c <- decodeCircuit form
      return $ case validateCircuit c of
        Right _ -> 0
        Left e -> errorCode (fromCircuitError e)
    "manifest" -> do
      form <- maybe (Left "case: missing manifest form") Right (findRecord "manifest" rest)
      m <- decodeManifest form
      return $ case validateManifest m of
        Right _ -> 0
        Left e -> errorCode e
    "trace" -> do
      form <- maybe (Left "case: missing trace form") Right (findRecord "trace" rest)
      t <- decodeTrace form
      return $ case validateTrace t of
        Right _ -> 0
        Left e -> errorCode e
    _ -> Left ("case: unknown kind " ++ kind)
evalCase _ = Left "not a case form"

validatorsChecks :: IO Counts
validatorsChecks = do
  let cs0 = start
      corpusForm = List (Atom "corpus" : map encodeCase corpusCases)
  writeFile "../../kernel/go/corpus.sexp" (printSExpr corpusForm ++ "\n")
  content <- readFile "../../kernel/go/corpus.sexp"
  case parseSExpr content of
    Left e -> do
      cs1 <- check cs0 ("validators: corpus file parses (error: " ++ e ++ ")") False
      return cs1
    Right (List (Atom "corpus" : cases)) -> do
      cs1 <- checkEq cs0 "validators: corpus case count"
        (length corpusCases) (length cases)
      let evalOne cs (idx, form) = case evalCase form of
            Left e -> check cs ("validators: case " ++ show idx ++ " evaluates (error: " ++ e ++ ")") False
            Right code -> case lookupField "expect" (case form of List (_ : r) -> r; _ -> []) of
              Just [Atom e] -> case readWord16 e of
                Just expected -> checkEq cs ("validators: case " ++ show idx ++ " code")
                  expected code
                Nothing -> check cs ("validators: case " ++ show idx ++ " expect parses") False
              _ -> check cs ("validators: case " ++ show idx ++ " has expect") False
      foldlIO evalOne cs1 (zip [1 :: Int ..] cases)
    Right _ -> do
      cs1 <- check cs0 "validators: corpus form is a corpus" False
      return cs1
  where
    foldlIO _ cs [] = return cs
    foldlIO f cs (x : xs) = do
      cs' <- f cs x
      foldlIO f cs' xs

-- ----------------------------------------------------------------------
-- Mode: crosscheck-v2 (Go v2 decoded file against the Circ-built N=2)

crosscheckV2Checks :: FilePath -> IO Counts
crosscheckV2Checks path = do
  content <- readFile path
  let cs0 = start
  case parseSExpr content of
    Left e -> do
      cs1 <- check cs0 ("crosscheck-v2: parse decoded file (error: " ++ e ++ ")") False
      return cs1
    Right (List (Atom "decoded-circuit" : fields)) -> do
      expected <- case demonholeCirc (1 % 2) 1 2 of
        Left e -> error ("crosscheck-v2: cannot build expected circuit: " ++ show e)
        Right (c, _) -> return c
      let circChild = [k | k@(List (Atom "circuit" : _)) <- fields]
      c1 <- case circChild of
        [circForm] -> case decodeCircuit circForm of
          Left e -> check cs0 ("crosscheck-v2: decode failed: " ++ e) False
          Right circ -> do
            a <- checkEq cs0 "crosscheck-v2: reconstructed circuit == fixture circuit"
              expected circ
            b <- checkEq a "crosscheck-v2: canonical print matches fixture print"
              (printSExpr (encodeCircuit expected)) (printSExpr (encodeCircuit circ))
            return b
        _ -> check cs0 "crosscheck-v2: circuit field malformed" False
      let goDepth = lookupField "depth" fields >>= listToMaybe >>= atomText >>= readWord32
      c2 <- checkEq c1 "crosscheck-v2: Go depth == Haskell circuitDepth"
        (Just (circuitDepth expected)) goDepth
      let goCodes = case lookupField "error-codes" fields of
            Just pairs -> [(n, readWord16 v) | List [Atom n, Atom v] <- pairs]
            Nothing -> []
          hsCodes =
            [ ("none", Just (errorCode ErrNone))
            , ("invalid-magic", Just (errorCode ErrInvalidMagic))
            , ("unsupported-version", Just (errorCode ErrUnsupportedVersion))
            , ("checksum-mismatch", Just (errorCode ErrChecksumMismatch))
            , ("gate-count-mismatch", Just (errorCode ErrGateCountMismatch))
            , ("wire-count-mismatch", Just (errorCode ErrWireCountMismatch))
            , ("empty-circuit", Just (errorCode ErrEmptyCircuit))
            , ("invalid-gate", Just (errorCode ErrInvalidGate))
            , ("duplicate-wire", Just (errorCode ErrDuplicateWire))
            , ("qubit-count-mismatch", Just (errorCode ErrQubitCountMismatch))
            ]
      c3 <- checkEq c2 "crosscheck-v2: Go error codes == Haskell error codes" hsCodes goCodes
      return c3
    Right _ -> do
      cs1 <- check cs0 "crosscheck-v2: not a decoded-circuit form" False
      return cs1

-- ----------------------------------------------------------------------
-- Main

main :: IO ()
main = do
  hSetBuffering stdout LineBuffering
  args <- getArgs
  case args of
    ["circ"] -> circChecks >>= finish
    ["inverse"] -> inverseChecks >>= finish
    ["semantics"] -> semanticsChecks >>= finish
    ["demonhole-circ"] -> demonholeCircChecks >>= finish
    ["validators"] -> validatorsChecks >>= finish
    ["crosscheck-v2", path] -> crosscheckV2Checks path >>= finish
    ["all"] -> do
      cs1 <- circChecks
      cs2 <- inverseChecks
      cs3 <- semanticsChecks
      cs4 <- demonholeCircChecks
      cs5 <- validatorsChecks
      finish (Counts
        (passed cs1 + passed cs2 + passed cs3 + passed cs4 + passed cs5)
        (failed cs1 + failed cs2 + failed cs3 + failed cs4 + failed cs5))
    _ -> do
      putStrLn "usage: driver2 circ|inverse|semantics|demonhole-circ|validators|crosscheck-v2 <path>|all"
      exitFailure
