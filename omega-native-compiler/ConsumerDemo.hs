-- ConsumerDemo.hs -- Omega-native-compiler Quipper-consumer demo wiring.
--
-- Wires ONE consumer, Quipper.CNOTEntangle (src/Quipper/CNOTEntangle.hs
-- in the PR #5 tree at 4530900), to the native Circ algebra
-- (pueir/native/circuit/Circ.hs) and the native state-vector
-- reference (pueir/native/circuit/Semantics.hs), and runs the result
-- through the Omega compiler entry (omega-acceptance/OmegaCompiler.hs).
--
-- Source re-implemented (verbatim logic, native names):
--   cnot control target = do controlled_not control target
--                            return (control, target)
--   bellFromPlus = do c <- qinit False; t <- qinit False
--                     hadamard c; (c', t') <- cnot c t
--                     return (c', t')
-- Mapping (per-call-site qinit check, done here, both sites):
--   qinit False  -> freshWire Qubit 1   (fresh |0> wire; both call
--                                        sites pass the literal False)
--   hadamard     -> gateH
--   controlled_not -> cnotGate
--   Qubit        -> Word32 wire id (native Circ convention)
--   Circ         -> native Circ
-- NOT wired: measureBell (measure c / measure t). Semantics.applyGate
-- rejects Measure ("Measure is not a unitary operation"), so the
-- measurement part has no native execution semantics. It stays
-- OUTSTANDING; the negative control below executes that rejection.
--
-- Differential expectations and their sources:
--   (a) gate list [Hadamard [1], CNOT [1] [2]] -- the source itself:
--       one hadamard, one controlled_not, in that order.
--   (b) Bell state (|00> + |11>)/sqrt2 -- source comment "Prepare |+>
--       on control, |0> on target, then CNOT -> Bell state", and the
--       identical vector in the PUEIR-002 driver semantics fixture
--       (driver/Main2.hs, "semantics: Bell preparation
--       (|00>+|11>)/sqrt2", [sq2,0,0,sq2], tolerance 1e-9).
--   (c) Omega pipeline entry: compileOmega stops at S1 (simdField has
--       no existing Haskell implementation; OmegaCompiler.hs says so).
--       The EXPECTED outcome here is Left (StageUnimplemented ...),
--       recorded as EXPECTED-STOP, not as a compiled pipeline.
--   (d) Isolated wired stages S9 -> S10 -> S11 (linearCheck, wormSeal,
--       agentGovernance) run on the circuit payload via the TEST-ONLY
--       unsafeTestArtifact escape hatch. This exercises the stages in
--       isolation only; it carries NO pipeline evidence (OmegaCompiler.hs
--       says so), and the demo labels it as such.
--
-- Base only. GHC 8.10.7. No Python. No repo edits; this file lives in
-- the isolated workspace only.
module Main where

import Data.Complex (Complex (..))
import Data.List (isSuffixOf)
import Data.Word (Word32)
import System.Exit (exitFailure, exitSuccess)
import System.IO (BufferMode (LineBuffering), hSetBuffering, stdout)

import Circ (Circ, CircState (..), cnotGate, emptyCircState, execCirc,
             freshWire, gateH, runCirc)
import Quipper.Circuit (Circuit (..), circuitDepth, gates, qubitCount)
import Quipper.Gates (Gate (..), GateType (..), WireType (..))
import Semantics (applyCircuit, applyGate, basisState, normSq,
                  stateApproxEq)
import OmegaCompiler (StageError (..), artifactPayload, compileOmega,
                      mkRaw, runStage, stageAgentGovernance,
                      stageLinearCheck, stageWormSeal, unsafeTestArtifact)

-- ----------------------------------------------------------------------
-- Harness

data Counts = Counts { passed :: Int, failed :: Int }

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
  check cs (name ++ " (expected " ++ show expected ++ ", got " ++ show got ++ ")")
        (expected == got)

-- A gate reduced to its semantic content (id dropped: ids are
-- allocation order, not source semantics).
gateSig :: Gate -> (GateType, [Word32], [Word32], Maybe Double)
gateSig g = (gateType g, controlQubits g, targetQubits g, parameter g)

-- | Index-convention adapter: native Circ allocates wire ids from 1
-- (canonical contract: id 0 is invalid), while the Semantics
-- state-vector reference indexes qubits from 0 (its Bell fixture
-- uses targets [0] and [1]). Remap wire ids down by 1 before
-- applying the reference. This is a demo-side adapter, not a change
-- to either module.
toZeroBased :: Gate -> Gate
toZeroBased g = g { controlQubits = map (subtract 1) (controlQubits g)
                  , targetQubits = map (subtract 1) (targetQubits g) }

-- ----------------------------------------------------------------------
-- Native re-implementation of Quipper.CNOTEntangle (unitary part only)

-- | cnot control target: one controlled_not.
cnotNative :: Word32 -> Word32 -> Circ (Word32, Word32)
cnotNative control target = do
  cnotGate control target
  return (control, target)

-- | bellFromPlus: qinit False x2, hadamard, cnot.
bellFromPlusNative :: Circ (Word32, Word32)
bellFromPlusNative = do
  c <- freshWire Qubit 1   -- qinit False, call site 1 (literal False)
  t <- freshWire Qubit 1   -- qinit False, call site 2 (literal False)
  gateH c                  -- hadamard c
  cnotNative c t           -- (c', t') <- cnot c t

-- ----------------------------------------------------------------------
-- Main

main :: IO ()
main = do
  hSetBuffering stdout LineBuffering
  let sq2 = 1 / sqrt 2 :: Double
      cs0 = start

  -- 1. cnot structure: exactly one CNOT [1] [2].
  cs1 <- case runCirc (cnotNative 1 2) emptyCircState of
    Left e -> check cs0 ("demo: cnot native runs (error: " ++ show e ++ ")") False
    Right (_, s) -> checkEq cs0 "demo: cnot emits exactly [CNOT [1] [2]]"
      [(CNOT, [1], [2], Nothing)] (map gateSig (csGates s))

  -- 2. bellFromPlus structure: validated circuit, 2 gates in order,
  --    2 qubits, depth 2 (qubit 1 touched by H and by CNOT).
  cs2 <- case execCirc 1 bellFromPlusNative of
    Left e -> check cs1 ("demo: bellFromPlus validates (error: " ++ show e ++ ")") False
    Right (_, circ, _) -> do
      a <- checkEq cs1 "demo: bellFromPlus gate list [H [1], CNOT [1] [2]]"
        [(Hadamard, [], [1], Nothing), (CNOT, [1], [2], Nothing)]
        (map gateSig (gates circ))
      b <- checkEq a "demo: bellFromPlus qubit count 2" 2 (qubitCount circ)
      checkEq b "demo: bellFromPlus depth 2" 2 (circuitDepth circ)

  -- 3. Bell semantics: H then CNOT on |00> gives (|00>+|11>)/sqrt2.
  --    Gates are remapped 1-based -> 0-based for the reference (see
  --    toZeroBased); the circuit itself is unchanged.
  let bellGates = case execCirc 1 bellFromPlusNative of
        Right (_, circ, _) -> map toZeroBased (gates circ)
        Left _ -> []
  cs3 <- case applyCircuit 2 bellGates (basisState 2 0) of
    Left e -> check cs2 ("demo: Bell semantics runs (error: " ++ e ++ ")") False
    Right v -> do
      a <- check cs2
        ("demo: Bell state (|00>+|11>)/sqrt2 (got " ++ show v ++ ")")
        (stateApproxEq [sq2 :+ 0, 0, 0, sq2 :+ 0] v)
      check a "demo: Bell norm squared = 1"
        (abs (normSq v - 1) < 1e-9)

  -- 4. Negative control: Measure has no native execution semantics.
  cs4 <- case applyGate 1 (Gate 1 Measure [] [1] Nothing) (basisState 1 0) of
    Left e -> checkEq cs3 "demo: measure rejected (measureBell NOT wired)"
      "Measure is not a unitary operation" e
    Right _ -> check cs3 "demo: measure rejected (measureBell NOT wired)" False

  -- 5. Omega pipeline entry: EXPECTED stop at S1 (simdField
  --    unimplemented). Anything else is a FAIL.
  let omegaPayload = "H1;C1,2"  -- PIRTM-style encoding of the Bell circuit
  cs5 <- case compileOmega (mkRaw omegaPayload) of
    Left (StageUnimplemented msg) ->
      check cs4 ("demo: Omega compileOmega stops at S1 as documented ("
                 ++ msg ++ ")") True
    Left (StageFailed msg) ->
      check cs4 ("demo: Omega compileOmega unexpected StageFailed: " ++ msg) False
    Right _ ->
      check cs4 "demo: Omega compileOmega unexpectedly succeeded" False

  -- 6. Isolated wired stages S9 -> S10 -> S11 on the circuit payload.
  --    TEST-ONLY: unsafeTestArtifact carries NO pipeline evidence.
  cs6 <- case runStage stageLinearCheck
               (unsafeTestArtifact omegaPayload) of
    Left e -> check cs5 ("demo: Omega S9 linearCheck isolated (error: " ++ show e ++ ")") False
    Right lin -> case runStage stageWormSeal lin of
      Left e -> check cs5 ("demo: Omega S10 wormSeal isolated (error: " ++ show e ++ ")") False
      Right sealed -> case runStage stageAgentGovernance sealed of
        Left e -> check cs5 ("demo: Omega S11 agentGovernance isolated (error: " ++ show e ++ ")") False
        Right gov -> check cs5
          ("demo: Omega S9/S10/S11 isolated PASS (sealed payload carries circuit: "
           ++ artifactPayload gov ++ ")")
          (("|payload:" ++ omegaPayload) `isSuffixOf` artifactPayload gov)

  putStrLn ("demo: " ++ show (passed cs6) ++ " passed, "
            ++ show (failed cs6) ++ " failed")
  if failed cs6 == 0 then exitSuccess else exitFailure
