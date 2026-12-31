-- PUEIR-005 unified driver (base only).
--
-- Modes:
--   semantics5    section 1 state-vector fixtures (gate_Y,
--                 controlled_phase, T_dagger)
--   demonhole5    section 2 corrected DemonHole inversion + counts
--   fixtures5     section 4 unified S-expression fixtures, Haskell
--                 side vs recorded native Dex execution
--   crosscheck5 <path> [path2]
--                 section 5: Go-decoded v2 files vs Haskell circuits
--   all           semantics5 + demonhole5 + fixtures5
--
-- Run from closure5/hs/. Relative paths: ../fixtures/unified.sexp,
-- ../../dex/, ../../dex/,
-- ../../go/.
--
-- Reuses (no copies, no duplicates): the PUEIR-001 kernel
-- (Pueir.SExpr parser, Pueir.Elab matrix compose/Kronecker), the
-- PUEIR-002 native algebra (Gates/Circuit/Turing, Circ, Inverse,
-- Semantics, DemonHoleCirc, CircuitSExpr), the repo's
-- GameOfLifeBinder (dexStepFlat, compiles base-only standalone),
-- the recorded Dex executions (dex/) and the Go v2
-- serializer (go/).
module Main where

import Data.Complex (Complex (..))
import Data.Ratio ((%))
import Data.Word (Word32)
import System.Environment (getArgs)
import System.Exit (exitFailure, exitSuccess)
import System.IO (hPutStrLn, stderr)

import Circ (CircError (..), CircState (..), emptyCircState, execCirc, freshWire, runCirc)
import CircuitSExpr (decodeCircuit, encodeCircuit, parseCircuitSExpr, printCircuitSExpr)
import DemonHoleCirc (demonholeCircCorrected, demonholeCount, demonholeGates, demonholeGatesCorrected, scrambleCirc, scrambleCount)
import DexValue (dexResultLines, flattenKron, numApproxEq, numApproxEq2, parseDexVal, toBools, toBools2, toBools3, toNums, toNums2)
import Inverse (inverseCircuit, invertGate, lowerCircuit)
import Liquid.GameOfLifeBinder (dexStepFlat)
import Quipper.Circuit (Circuit (..), circuitDepth)
import Quipper.Gates (Gate (..), GateType (..), WireType (..))
import SExpr (SExpr (..))
import qualified Pueir.Elab as Elab
import qualified Pueir.SExpr as KSExpr
import Pueir.Types (TExpr (..))
import Semantics (adjoint2, applyCircuit, basisState, matApproxEq2, matMult2, matPow2, singleMatrix, stateApproxEq)

-- ----------------------------------------------------------------------
-- Counts harness
-- ----------------------------------------------------------------------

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
  check cs (name ++ " (expected " ++ show expected ++ ", got " ++ show got ++ ")") (expected == got)

finish :: String -> Counts -> IO ()
finish label cs = do
  putStrLn (label ++ ": checks passed: " ++ show (passed cs) ++ ", failed: " ++ show (failed cs))
  if failed cs == 0 then exitSuccess else exitFailure

combine :: Counts -> Counts -> Counts
combine a b = Counts (passed a + passed b) (failed a + failed b)

-- ----------------------------------------------------------------------
-- Small helpers
-- ----------------------------------------------------------------------

mkGate :: Word32 -> GateType -> [Word32] -> [Word32] -> Maybe Double -> Gate
mkGate gid gt cs ts p = Gate
  { gateId = gid
  , gateType = gt
  , controlQubits = cs
  , targetQubits = ts
  , parameter = p
  }

-- | Apply a gate list to a state; a failure is a failed check.
applyOrFail :: Int -> [Gate] -> [Complex Double] -> Either String [Complex Double]
applyOrFail = applyCircuit

-- | Superposition (|a> + |b>)/sqrt(2) on n qubits, a and b basis indices.
superpos :: Int -> Int -> Int -> [Complex Double]
superpos n a b =
  [ if i == a || i == b then (1 / sqrt 2) :+ 0 else 0 :+ 0 | i <- [0 .. 2 ^ n - 1] ]

-- ----------------------------------------------------------------------
-- Mode: semantics5 (section 1)
-- ----------------------------------------------------------------------

semantics5Checks :: IO Counts
semantics5Checks = do
  let cs0 = start
      sq2 = 1 / sqrt 2 :: Double
      -- Pauli Y matrix and its adjoint (Y is Hermitian).
      yMat = case singleMatrix PauliY Nothing of
        Just m -> m
        Nothing -> [[0, 0], [0, 0]]
      tMat = case singleMatrix T Nothing of
        Just m -> m
        Nothing -> [[0, 0], [0, 0]]
      tdMat = case singleMatrix TDagger Nothing of
        Just m -> m
        Nothing -> [[0, 0], [0, 0]]
      ident2 = [[1 :+ 0, 0 :+ 0], [0 :+ 0, 1 :+ 0]] :: [[Complex Double]]
      yGate = mkGate 1 PauliY [] [0] Nothing
      -- State comparison uses the 1e-9 tolerance (Semantics.hs
      -- standard): Complex Double phases accumulate ~1e-16 residue
      -- (e.g. exp(i*2*pi)), so exact Eq is the wrong comparison.
      checkState cs name expected got = case got of
        Left e -> check cs (name ++ " (error: " ++ e ++ ")") False
        Right v -> if stateApproxEq expected v
          then check cs name True
          else check cs (name ++ " (expected " ++ show expected ++ ", got " ++ show v ++ ")") False
  cs1 <- checkState cs0 "semantics5: Y|0> = i|1>"
    [0 :+ 0, 0 :+ 1] (applyOrFail 1 [yGate] (basisState 1 0))
  cs2 <- checkState cs1 "semantics5: Y|1> = -i|0>"
    [0 :+ (-1), 0 :+ 0] (applyOrFail 1 [yGate] (basisState 1 1))
  cs3 <- check cs2 "semantics5: Y^2 = I (matrix)"
    (matApproxEq2 (matMult2 yMat yMat) ident2)
  cs4 <- check cs3 "semantics5: Y-dagger Y = I (matrix, adjoint computed)"
    (matApproxEq2 (matMult2 (adjoint2 yMat) yMat) ident2)
  -- -- Controlled phase --
  let theta = 0.7 :: Double
      cpGate = mkGate 1 ControlledPhase [0] [1] (Just theta)
      cpNegGate = mkGate 2 ControlledPhase [0] [1] (Just (-theta))
      crzGate = mkGate 1 ControlledRz [0] [1] (Just theta)
      crz2Gate = mkGate 1 ControlledRz [0] [1] (Just (2 * theta))
  cs5 <- checkState cs4 "semantics5: CP(theta)|00> = |00>"
    (basisState 2 0) (applyOrFail 2 [cpGate] (basisState 2 0))
  cs6 <- checkState cs5 "semantics5: CP(theta)|01> = |01>"
    (basisState 2 1) (applyOrFail 2 [cpGate] (basisState 2 1))
  cs7 <- checkState cs6 "semantics5: CP(theta)|10> = |10>"
    (basisState 2 2) (applyOrFail 2 [cpGate] (basisState 2 2))
  cs8 <- checkState cs7 "semantics5: CP(theta)|11> = e^{i theta}|11>"
    [0 :+ 0, 0 :+ 0, 0 :+ 0, exp (0 :+ theta)]
    (applyOrFail 2 [cpGate] (basisState 2 3))
  cs9 <- checkState cs8 "semantics5: CP(theta) on (|00>+|11>)/sqrt2"
    [sq2 :+ 0, 0 :+ 0, 0 :+ 0, (sq2 * cos theta) :+ (sq2 * sin theta)]
    (applyOrFail 2 [cpGate] (superpos 2 0 3))
  cs10 <- checkState cs9 "semantics5: CP(theta) CP(-theta) = I on |11>"
    (basisState 2 3) (applyOrFail 2 [cpGate, cpNegGate] (basisState 2 3))
  cs11 <- checkState cs10 "semantics5: CP(theta) CP(-theta) = I on superposition"
    (superpos 2 0 3) (applyOrFail 2 [cpGate, cpNegGate] (superpos 2 0 3))
  -- Non-equivalence: ControlledRz is NOT ControlledPhase. Qubit 0
  -- is the control and qubit 1 the target (qubit 0 = least
  -- significant bit), so the discriminating state is |01> (index 1:
  -- control 1, target 0). ControlledRz(2*theta) multiplies |01> by
  -- e^{-i theta} while ControlledPhase(theta) leaves it unchanged;
  -- on |11>, ControlledRz(theta) gives e^{i theta/2} while
  -- ControlledPhase gives e^{i theta}. (|10> has the control off,
  -- so both gates leave it unchanged and it does not discriminate.)
  let rzOn01 = applyOrFail 2 [crz2Gate] (basisState 2 1)
      cpOn01 = applyOrFail 2 [cpGate] (basisState 2 1)
      rzOn11 = applyOrFail 2 [crzGate] (basisState 2 3)
      cpOn11 = applyOrFail 2 [cpGate] (basisState 2 3)
  cs12 <- check cs11 "semantics5: ControlledRz(2 theta) != ControlledPhase(theta) on |01>"
    (case (rzOn01, cpOn01) of
      (Right a, Right b) -> not (stateApproxEq a b)
      _ -> False)
  cs13 <- check cs12 "semantics5: ControlledRz(theta) != ControlledPhase(theta) on |11>"
    (case (rzOn11, cpOn11) of
      (Right a, Right b) -> not (stateApproxEq a b)
      _ -> False)
  -- -- T-dagger --
  let tGate = mkGate 1 T [] [0] Nothing
      tdGate = mkGate 1 TDagger [] [0] Nothing
      t8 = replicate 8 tGate
      t7 = replicate 7 tGate
  cs14 <- check cs13 "semantics5: T^8 = I (matrix)"
    (matApproxEq2 (matPow2 tMat 8) ident2)
  cs15 <- checkState cs14 "semantics5: T^8 = I on |1>"
    (basisState 1 1) (applyOrFail 1 t8 (basisState 1 1))
  cs16 <- checkState cs15 "semantics5: T^8 = I on superposition"
    (superpos 1 0 1) (applyOrFail 1 t8 (superpos 1 0 1))
  cs17 <- check cs16 "semantics5: T-dagger = T^7 (matrix)"
    (matApproxEq2 tdMat (matPow2 tMat 7))
  cs18 <- checkState cs17 "semantics5: T-dagger = T^7 on |1>"
    [0 :+ 0, exp (0 :+ (7 * pi / 4))]
    (applyOrFail 1 [tdGate] (basisState 1 1))
  cs18a <- checkState cs18 "semantics5: T^7 on |1> = e^{i 7 pi/4}|1>"
    [0 :+ 0, exp (0 :+ (7 * pi / 4))]
    (applyOrFail 1 t7 (basisState 1 1))
  cs19 <- checkState cs18a "semantics5: T-dagger T = I on |1>"
    (basisState 1 1) (applyOrFail 1 [tGate, tdGate] (basisState 1 1))
  cs20 <- checkState cs19 "semantics5: T-dagger T = I on superposition"
    (superpos 1 0 1) (applyOrFail 1 [tGate, tdGate] (superpos 1 0 1))
  cs21 <- checkState cs20 "semantics5: T T-dagger = I on |1>"
    (basisState 1 1) (applyOrFail 1 [tdGate, tGate] (basisState 1 1))
  return cs21

-- ----------------------------------------------------------------------
-- Mode: demonhole5 (section 2)
-- ----------------------------------------------------------------------

-- | Scramble gates for a register, as emitted (no wires needed:
-- scrambleCirc only emits gates). Used for the structural
-- unscramble check.
scrambleGates :: [Word32] -> [Gate]
scrambleGates qs = case runCirc (scrambleCirc qs) emptyCircState of
  Left _ -> []
  Right (_, s) -> csGates s

-- | Gate shape (everything except the id) for structural comparison.
gateShape :: Gate -> (GateType, [Word32], [Word32], Maybe Double)
gateShape g = (gateType g, controlQubits g, targetQubits g, parameter g)

-- | Build the scramble circuit on n qubits (wire ids 1..n).
scrambleCircuit :: Int -> Either CircError Circuit
scrambleCircuit n = case execCirc 1 prog of
  Left e -> Left e
  Right (_, c, _) -> Right c
  where
    prog = do
      ids <- mapM (const (freshWire Qubit 1)) [1 .. n]
      scrambleCirc ids

countType :: GateType -> [Gate] -> Int
countType t = length . filter ((== t) . gateType)

demonhole5Checks :: IO Counts
demonhole5Checks = do
  let cs0 = start
      g = 1 % 2
      beta = 1 % 1
  -- Counts N=0..5: historical == recurrence and corrected == recurrence.
  cs1 <- foldl (\accIO n -> do
      acc <- accIO
      let h = demonholeGates g beta n
          c = demonholeGatesCorrected g beta n
          r = demonholeCount n
      a1 <- case h of
        Left e -> check acc ("demonhole5: historical N=" ++ show n ++ " (error: " ++ show e ++ ")") False
        Right gs -> checkEq acc ("demonhole5: historical gate count N=" ++ show n) r (length gs)
      case c of
        Left e -> check a1 ("demonhole5: corrected N=" ++ show n ++ " (error: " ++ show e ++ ")") False
        Right gs -> checkEq a1 ("demonhole5: corrected gate count N=" ++ show n) r (length gs)
    ) (return cs0) [0 .. 5]
  -- N=2 T / T-dagger counts.
  let hist2 = demonholeGates g beta 2
      corr2 = demonholeGatesCorrected g beta 2
  cs2 <- case hist2 of
    Left e -> check cs1 ("demonhole5: historical N=2 gates (error: " ++ show e ++ ")") False
    Right gs -> checkEq cs1 "demonhole5: historical N=2 has 4 T, 0 TDagger"
      (4, 0) (countType T gs, countType TDagger gs)
  cs3 <- case corr2 of
    Left e -> check cs2 ("demonhole5: corrected N=2 gates (error: " ++ show e ++ ")") False
    Right gs -> checkEq cs2 "demonhole5: corrected N=2 has 2 T, 2 TDagger"
      (2, 2) (countType T gs, countType TDagger gs)
  -- Lowered primitive counts N=0..5: lowered = historical + 6 per TDagger.
  -- Uses the unvalidated gate lists (the validated finalization
  -- rejects N=0 as EmptyCircuit, which is the original rule).
  cs4 <- foldl (\accIO n -> do
      acc <- accIO
      case demonholeGatesCorrected g beta n of
        Left e -> check acc ("demonhole5: lowered N=" ++ show n ++ " (error: " ++ show e ++ ")") False
        Right gs -> do
          let lowered = length (gates (lowerCircuit (Circuit 1 gs [])))
              td = countType TDagger gs
          checkEq acc ("demonhole5: lowered primitive count N=" ++ show n)
            (demonholeCount n + 6 * td) lowered
    ) (return cs3) [0 .. 5]
  -- Scramble followed by its inverse restores the input state.
  -- Qubit 0 is a spectator (DemonHole wire ids start at 1).
  let scrInvCheck acc n states = case scrambleCircuit n of
        Left e -> check acc ("demonhole5: scramble circuit n=" ++ show n ++ " (error: " ++ show e ++ ")") False
        Right sc -> case inverseCircuit sc of
          Left e -> check acc ("demonhole5: scramble inverse n=" ++ show n ++ " (error: " ++ show e ++ ")") False
          Right inv -> foldl (\aIO (name, st) -> do
              a <- aIO
              checkState' a ("demonhole5: scramble+inverse restores " ++ name)
                st (applyCircuit (n + 1) (gates sc ++ gates inv) st)
            ) (return acc) states
      checkState' a name expected got = case got of
        Left e -> check a (name ++ " (error: " ++ e ++ ")") False
        Right v -> if stateApproxEq expected v
          then check a name True
          else check a (name ++ " (expected " ++ show expected ++ ", got " ++ show v ++ ")") False
      -- n=2 (qubits 1,2; 3-qubit state, qubit 0 spectator)
      states2 = [ ("|000>", basisState 3 0)
                , ("|110>", basisState 3 6)
                , ("(|000>+|110>)/sqrt2", superpos 3 0 6)
                ]
      -- n=3 (qubits 1,2,3; 4-qubit state)
      states3 = [ ("|0000>", basisState 4 0)
                , ("(|0000>+|1110>)/sqrt2", superpos 4 0 14)
                ]
  cs5 <- scrInvCheck cs4 2 states2
  cs6 <- scrInvCheck cs5 3 states3
  -- Structural: the corrected unscramble equals the section-4
  -- inverse of the scramble (reverse order, each gate inverted),
  -- compared by gate shape (ids differ by construction).
  let structCheck acc n = case demonholeGatesCorrected g beta n of
        Left e -> check acc ("demonhole5: structural N=" ++ show n ++ " (error: " ++ show e ++ ")") False
        Right gs -> do
          let scD = scrambleGates [1 .. fromIntegral n]
              scS = scrambleGates [fromIntegral n + 1 .. fromIntegral (2 * n)]
              expected = case mapM invertGate (reverse scD ++ reverse scS) of
                Left _ -> []
                Right invs -> map gateShape invs
              unscr = drop (length gs - 2 * scrambleCount n) gs
          checkEq acc ("demonhole5: corrected unscramble = inverse(scramble), N=" ++ show n)
            expected (map gateShape unscr)
  cs7 <- structCheck cs6 2
  cs8 <- structCheck cs7 3
  -- Write the Go fixtures for section 5 (corrected + lowered N=2).
  case demonholeCircCorrected g beta 2 of
    Left e -> hPutStrLn stderr ("demonhole5: cannot write Go fixtures: " ++ show e)
    Right (c, _) -> do
      let goDir = "../../../kernel/go/"
          corrTxt = printCircuitSExpr (encodeCircuit c)
          lowTxt = printCircuitSExpr (encodeCircuit (lowerCircuit c))
      writeFile (goDir ++ "cross-fixture5.sexp") (corrTxt ++ "\n")
      writeFile (goDir ++ "cross-fixture5-lowered.sexp") (lowTxt ++ "\n")
      putStrLn "demonhole5: wrote cross-fixture5.sexp and cross-fixture5-lowered.sexp"
  return cs8

-- | Real part of a complex amplitude (fixtures5 Bell check).
realPart :: Complex Double -> Double
realPart (a :+ _) = a

-- ----------------------------------------------------------------------
-- Mode: fixtures5 (section 4)
-- ----------------------------------------------------------------------

-- | Elementary cellular automaton on a ring (Haskell side).
caStep :: (Bool -> Bool -> Bool -> Bool) -> [Bool] -> [Bool]
caStep f g =
  [ f (g !! ((i - 1) `mod` n)) (g !! i) (g !! ((i + 1) `mod` n)) | i <- [0 .. n - 1] ]
  where n = length g

caGens :: (Bool -> Bool -> Bool -> Bool) -> [Bool] -> Int -> [[Bool]]
caGens f init' k = take k (iterate (caStep f) init')

rule30f :: Bool -> Bool -> Bool -> Bool
rule30f l c r = l /= (c || r)

rule90f :: Bool -> Bool -> Bool -> Bool
rule90f l _ r = l /= r

-- | Flat 5x5 Life grids (0/1) for the binder's dexStepFlat.
-- Cells are (row, col) pairs; the grid is row-major.
lifeGrid :: [(Int, Int)] -> [Int]
lifeGrid cells = [ if (r, c) `elem` cells then 1 else 0 | r <- [0 .. 4], c <- [0 .. 4] ]

lifeGens :: [(Int, Int)] -> Int -> [[[Bool]]]
lifeGens cells k =
  [ [ [ grid !! (r * 5 + c) == 1 | c <- [0 .. 4] ] | r <- [0 .. 4] ]
  | grid <- take k (iterate (dexStepFlat 5) (lifeGrid cells)) ]

fixtures5Checks :: IO Counts
fixtures5Checks = do
  let cs0 = start
  fxText <- readFile "../fixtures/unified.sexp"
  forms <- case KSExpr.parseSExprFile fxText of
    Left e -> do
      hPutStrLn stderr ("fixtures5: cannot parse unified.sexp: " ++ e)
      return []
    Right fs -> return fs
  cs1 <- check cs0 "fixtures5: unified.sexp parses to 6 fixtures" (length forms == 6)
  let init11 = [ i == 4 | i <- ([0 .. 10] :: [Int]) ]
      -- Rule 30 / Rule 90 neighbourhood truth tables (Dex order:
      -- 000, 001, 010, 011, 100, 101, 110, 111).
      nbhds = [ (False, False, False), (False, False, True)
              , (False, True, False), (False, True, True)
              , (True, False, False), (True, False, True)
              , (True, True, False), (True, True, True)
              ]
      truth f = [ f l c r | (l, c, r) <- nbhds ]
  -- Dex: PUEIR-003 dex-out/rule30.out, rule90.out (truth tables).
  r30Out <- readFile "../../dex/rule30.out"
  r90Out <- readFile "../../dex/rule90.out"
  let dexTruth txt = case dexResultLines txt of
        (line : _) -> parseDexVal line >>= toBools
        _ -> Nothing
  cs2 <- checkEq cs1 "fixtures5: rule-30 neighbourhoods == Dex"
    (dexTruth r30Out) (Just (truth rule30f))
  cs3 <- checkEq cs2 "fixtures5: rule-90 neighbourhoods == Dex"
    (dexTruth r90Out) (Just (truth rule90f))
  -- Dex generations: dex-run/CAReconcile.out (runCA5, 6 gens, init 4).
  caOut <- readFile "../../dex/CAReconcile.out"
  let caLines = dexResultLines caOut
      dexGens idx = if length caLines > idx
        then parseDexVal (caLines !! idx) >>= toBools2
        else Nothing
  cs4 <- checkEq cs3 "fixtures5: rule-30 generations == Dex (6 gens, init 4)"
    (dexGens 4) (Just (caGens rule30f init11 6))
  cs5 <- checkEq cs4 "fixtures5: rule-90 generations == Dex (6 gens, init 4)"
    (dexGens 5) (Just (caGens rule90f init11 6))
  -- Game of Life: Haskell binder vs Dex 2D extension (Life2D.out).
  lifeOut <- readFile "../../dex/Life2D.out"
  let lifeLines = dexResultLines lifeOut
      dexLife idx = if length lifeLines > idx
        then parseDexVal (lifeLines !! idx) >>= toBools3
        else Nothing
      blockCells = [(1, 1), (1, 2), (2, 1), (2, 2)]
      blinkerCells = [(1, 2), (2, 2), (3, 2)]
      gliderCells = [(0, 1), (1, 2), (2, 0), (2, 1), (2, 2)]
  cs6 <- checkEq cs5 "fixtures5: game-of-life block (still life) == Dex 2D"
    (dexLife 0) (Just (lifeGens blockCells 5))
  cs7 <- checkEq cs6 "fixtures5: game-of-life blinker (period 2) == Dex 2D"
    (dexLife 1) (Just (lifeGens blinkerCells 5))
  cs8 <- checkEq cs7 "fixtures5: game-of-life glider (shift (1,1) after 4) == Dex 2D"
    (dexLife 2) (Just (lifeGens gliderCells 5))
  -- The repo's mooreStep placeholder (PUEIR-003 life.dx): Dex returns
  -- its input unchanged while the Haskell binder gives the horizontal
  -- blinker. MISMATCH is the recorded result, not a pass.
  phOut <- readFile "../../dex/life.out"
  let phDex = case dexResultLines phOut of
        (line : _) -> parseDexVal line >>= toBools
        _ -> Nothing
      verticalBlinker = [ i == 1 || i == 4 || i == 7 | i <- ([0 .. 8] :: [Int]) ]
      horizBlinker = [ i == 3 || i == 4 || i == 5 | i <- ([0 .. 8] :: [Int]) ]
      haskellBlinker1 = map (== 1) (dexStepFlat 3 (map (\b -> if b then 1 else 0) verticalBlinker))
  cs9 <- check cs8 "fixtures5: game-of-life placeholder MISMATCH recorded (Dex identity vs Haskell blinker)"
    (phDex == Just verticalBlinker && haskellBlinker1 == horizBlinker && phDex /= Just haskellBlinker1)
  -- Bell state: Haskell Semantics vs Dex bell.out (Float32, tol 1e-6).
  bellOut <- readFile "../../dex/bell.out"
  let dexBell = case dexResultLines bellOut of
        (line : _) -> parseDexVal line >>= toNums
        _ -> Nothing
      bellGates = [ mkGate 1 Hadamard [] [0] Nothing
                  , mkGate 2 CNOT [0] [1] Nothing
                  ]
      haskellBell = applyCircuit 2 bellGates (basisState 2 0)
  cs10 <- check cs9 "fixtures5: bell-state amplitudes == Dex (tol 1e-6)"
    (case (dexBell, haskellBell) of
      (Just ds, Right hs) -> numApproxEq ds [ realPart a | a <- hs ]
      _ -> False)
  -- Tensor: kernel matMul / kronecker vs Dex compose.out / kronecker.out.
  compOut <- readFile "../../dex/compose.out"
  kronOut <- readFile "../../dex/kronecker.out"
  let dexComp = case dexResultLines compOut of
        (line : _) -> parseDexVal line >>= toNums2
        _ -> Nothing
      dexKron = case dexResultLines kronOut of
        (line : _) -> parseDexVal line >>= flattenKron
        _ -> Nothing
      ratMat = map (map (TRat . fromIntegral))
      aMat = ratMat ([[1, 2], [3, 4]] :: [[Int]])
      bMat = ratMat ([[5, 6], [7, 8]] :: [[Int]])
      toDoubles m = map (map (\e -> case e of TRat r -> fromRational r; _ -> 0 / 0)) m
  cs11 <- checkEq cs10 "fixtures5: tensor compose == Dex"
    dexComp (Just (toDoubles (Elab.matMul aMat bMat)))
  cs12 <- check cs11 "fixtures5: tensor kronecker == Dex (tol 1e-6)"
    (case dexKron of
      Just ds -> numApproxEq2 ds (toDoubles (Elab.kronecker aMat bMat))
      Nothing -> False)
  -- DemonHole fixture: corrected N=2, 26 gates, 2 TDagger, depth 11.
  cs13 <- case demonholeCircCorrected (1 % 2) (1 % 1) 2 of
    Left e -> check cs12 ("fixtures5: demonhole N=2 (error: " ++ show e ++ ")") False
    Right (c, _) -> checkEq cs12 "fixtures5: demonhole N=2 corrected (26 gates, 2 TDagger, depth 11)"
      (26, 2, 11 :: Word32)
      (length (gates c), countType TDagger (gates c), circuitDepth c)
  return cs13

-- ----------------------------------------------------------------------
-- Mode: crosscheck5 (section 5)
-- ----------------------------------------------------------------------

-- | Find the (circuit ...) sub-form inside a Go decoded file.
-- The Go decoded form is (decoded-circuit (circuit ...) (depth N)
-- (error-codes ...)), not a bare circuit form.
findCircuitForm :: SExpr -> Maybe SExpr
findCircuitForm e@(List (Atom "circuit" : _)) = Just e
findCircuitForm (List xs) = case [c | c@(List (Atom "circuit" : _)) <- xs] of
  (c : _) -> Just c
  [] -> Nothing
findCircuitForm _ = Nothing

-- | Compare one Go-decoded v2 file against the Haskell circuit it
-- should reconstruct. Four checks per file (decode, canonical
-- print, depth, gate/wire counts).
crosscheckFile :: Counts -> FilePath -> Circuit -> IO Counts
crosscheckFile cs path expected = do
  txt <- readFile path
  case parseCircuitSExpr txt of
    Left e -> check cs ("crosscheck5: " ++ path ++ " parse failed: " ++ e) False
    Right sexpr -> case findCircuitForm sexpr of
      Nothing -> check cs ("crosscheck5: " ++ path ++ " no circuit form") False
      Just circForm -> case decodeCircuit circForm of
        Left e -> check cs ("crosscheck5: " ++ path ++ " decode failed: " ++ e) False
        Right got -> do
          a1 <- checkEq cs ("crosscheck5: " ++ path ++ " canonical print")
            (printCircuitSExpr (encodeCircuit expected))
            (printCircuitSExpr (encodeCircuit got))
          a2 <- checkEq a1 ("crosscheck5: " ++ path ++ " depth")
            (circuitDepth expected) (circuitDepth got)
          a3 <- checkEq a2 ("crosscheck5: " ++ path ++ " gate count")
            (length (gates expected)) (length (gates got))
          checkEq a3 ("crosscheck5: " ++ path ++ " wire count")
            (length (wires expected)) (length (wires got))

crosscheck5Checks :: [FilePath] -> IO Counts
crosscheck5Checks paths = do
  let cs0 = start
      g = 1 % 2
      beta = 1 % 1
  case demonholeCircCorrected g beta 2 of
    Left e -> check cs0 ("crosscheck5: corrected N=2 (error: " ++ show e ++ ")") False
    Right (corr, _) -> do
      let lowered = lowerCircuit corr
      case paths of
        [p] -> crosscheckFile cs0 p corr
        [p, q] -> do
          a <- crosscheckFile cs0 p corr
          crosscheckFile a q lowered
        _ -> check cs0 "crosscheck5: expected one or two files" False

-- ----------------------------------------------------------------------
-- Main
-- ----------------------------------------------------------------------

main :: IO ()
main = do
  args <- getArgs
  case args of
    ["semantics5"] -> semantics5Checks >>= finish "semantics5"
    ["demonhole5"] -> demonhole5Checks >>= finish "demonhole5"
    ["fixtures5"] -> fixtures5Checks >>= finish "fixtures5"
    ("crosscheck5" : ps) -> crosscheck5Checks ps >>= finish "crosscheck5"
    ["all"] -> do
      a <- semantics5Checks
      b <- demonhole5Checks
      c <- fixtures5Checks
      finish "pueir-005 (all)" (combine (combine a b) c)
    _ -> do
      hPutStrLn stderr "usage: driver5 semantics5 | demonhole5 | fixtures5 | crosscheck5 <file> [file] | all"
      exitFailure
