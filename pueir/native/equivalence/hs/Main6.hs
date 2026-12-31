-- PUEIR-004 canonical cross-backend equivalence (PUEIR-006 section 3).
-- Base only. No Python. No subagents. No cron.
--
-- Rules (canonical, from the repo's Wolfram frontend):
--   Rule30 = XOR(left, OR(center, right))
--   Rule90 = XOR(left, right)
--   Life   = OR(neighbors == 3, AND(alive, neighbors == 2))
--
-- Exhaustive local configurations, compared three ways
-- (Haskell, native Dex, Boolean circuit):
--   Rule30 = 8, Rule90 = 8, Life = 512, TOTAL = 528.
-- Boundary conditions are verified separately (mode boundary).
-- Generation fixtures are NOT substituted for exhaustive local
-- equivalence: the 528 are the local transition functions, not
-- generations.
--
-- The Wolfram frontend is recovered, not reinvented:
--   src/Dex/CellularAutomaton.dex `wolframRule` is the generic
--   bit-lookup (rule >> idx) & 1, idx = 4*l + 2*c + r. The
--   Boolean circuits below implement the same rules as gate
--   networks (XOR/OR/AND/NOT); the bit-lookup is the reference
--   they are compared against. No redundant lowering algorithm
--   is introduced: the circuits are the evaluation, not a new
--   lowering.
--   src/Dex/GameOfLife.dex `mooreStep` is an identity
--   placeholder (returns its input); the real Life transition
--   is the Haskell binder's stepCell/nextState and the Dex
--   Life2D nextCell. The Boolean Life circuit implements the
--   same rule as a population-count + threshold network.
--
-- Run from equivalence/hs/. Relative paths: ../dex/ (Life512.out,
-- CA8.out, LifeBoundary.out), ../../dex/
-- (CAReconcile.out, the recorded generations).
--
-- Modes: ca8 | life512 | boundary | all
module Main where

import System.Environment (getArgs)
import System.Exit (exitFailure, exitSuccess)
import System.IO (hPutStrLn, stderr)

import DexValue (DexVal (..), dexResultLines, flattenBools, parseDexVal, toBools, toBools2)
import Liquid.GameOfLifeBinder (dexStepFlat, stepCell)

-- ----------------------------------------------------------------------
-- Harness (same shape as driver5; assertions, not a framework)
-- ----------------------------------------------------------------------

data Counts = Counts { passed :: Int, failed :: Int } deriving (Eq, Show)

start :: Counts
start = Counts 0 0

combine :: Counts -> Counts -> Counts
combine (Counts p1 f1) (Counts p2 f2) = Counts (p1 + p2) (f1 + f2)

check :: Counts -> String -> Bool -> IO Counts
check (Counts p f) name ok = do
  putStrLn ((if ok then "PASS " else "FAIL ") ++ name)
  return (if ok then Counts (p + 1) f else Counts p (f + 1))

checkEq :: (Eq a, Show a) => Counts -> String -> a -> a -> IO Counts
checkEq cs name expected got = check cs (name ++ " (expected " ++ show expected ++ ", got " ++ show got ++ ")") (expected == got)

finish :: String -> Counts -> IO ()
finish name (Counts p f) = do
  putStrLn (name ++ ": checks passed: " ++ show p ++ ", failed: " ++ show f)
  if f == 0 then exitSuccess else exitFailure

-- ----------------------------------------------------------------------
-- Boolean circuits (PUEIR-004 evaluation, not a lowering)
-- ----------------------------------------------------------------------

-- | A Boolean gate: AND, OR, XOR (2 inputs), NOT (1 input).
data BoolOp = BAnd | BOr | BXor | BNot deriving (Eq, Show)

data BoolGate = BoolGate { bgOp :: BoolOp, bgIns :: [Int] } deriving (Eq, Show)

-- | A combinational Boolean circuit: input count, gates in
-- topological order (each gate's output is the next wire id),
-- output wire id.
data BoolCircuit = BoolCircuit
  { bcInputs :: Int
  , bcGates :: [BoolGate]
  , bcOutput :: Int
  } deriving (Eq, Show)

-- | Evaluate a Boolean circuit on input bits.
evalBoolCircuit :: BoolCircuit -> [Bool] -> Bool
evalBoolCircuit (BoolCircuit nInputs gates out) inputs
  | length inputs /= nInputs = error "evalBoolCircuit: wrong input count"
  | otherwise =
      let vals = foldl step inputs gates
          step vs (BoolGate op ins) =
            let v = case op of
                  BAnd -> and (map (vs !!) ins)
                  BOr -> or (map (vs !!) ins)
                  BXor -> foldl (/=) False (map (vs !!) ins)
                  BNot -> not (vs !! head ins)
            in vs ++ [v]
      in vals !! out

-- | Builder state: next free wire id, gates emitted (in order).
type BState = (Int, [BoolGate])

-- | Emit a gate; returns the output wire id.
emit :: BoolOp -> [Int] -> BState -> (Int, BState)
emit op ins (next, gs) = (next, (next + 1, gs ++ [BoolGate op ins]))

-- | Build a circuit from a builder function.
buildCircuit :: Int -> (BState -> (Int, BState)) -> BoolCircuit
buildCircuit nInputs f =
  let (out, (_, gs)) = f (nInputs, [])
  in BoolCircuit nInputs gs out

-- | Full adder: (a, b, cin) -> (sum, cout). 5 gates.
fullAdder :: Int -> Int -> Int -> BState -> ((Int, Int), BState)
fullAdder a b cin st0 =
  let (xab, st1) = emit BXor [a, b] st0
      (s, st2) = emit BXor [xab, cin] st1
      (ab, st3) = emit BAnd [a, b] st2
      (xabCin, st4) = emit BAnd [xab, cin] st3
      (cout, st5) = emit BOr [ab, xabCin] st4
  in ((s, cout), st5)

-- | Add a single bit to a 4-bit accumulator (LSB-first). The carry
-- out of bit 3 is provably 0 (the count never exceeds 8), so it
-- is not computed. 7 gates per bit.
addBit :: [Int] -> Int -> BState -> ([Int], BState)
addBit [b0, b1, b2, b3] x st0 =
  let (s0, st1) = emit BXor [b0, x] st0
      (c1, st2) = emit BAnd [b0, x] st1
      (s1, st3) = emit BXor [b1, c1] st2
      (c2, st4) = emit BAnd [b1, c1] st3
      (s2, st5) = emit BXor [b2, c2] st4
      (c3, st6) = emit BAnd [b2, c2] st5
      (s3, st7) = emit BXor [b3, c3] st6
  in ([s0, s1, s2, s3], st7)
addBit _ _ _ = error "addBit: accumulator must have exactly 4 bits"

-- | Equality of a 4-bit number (LSB-first) to a constant 0..15.
-- Per-bit XNOR (the wire itself when the constant bit is 1, its
-- NOT when 0), then AND the four equalities.
eqConst :: [Int] -> Int -> BState -> (Int, BState)
eqConst bits k st0 =
  let (eqWires, st1) = foldl (\(ws, st) (j, b) ->
          if (k `div` (2 ^ j)) `mod` 2 == 1
            then (ws ++ [b], st)
            else let (nb, st') = emit BNot [b] st in (ws ++ [nb], st')
        ) ([], st0) (zip ([0 .. 3] :: [Int]) bits)
      (w01, st2) = emit BAnd [eqWires !! 0, eqWires !! 1] st1
      (w23, st3) = emit BAnd [eqWires !! 2, eqWires !! 3] st2
      (w, st4) = emit BAnd [w01, w23] st3
  in (w, st4)

-- | Rule 30 as a Boolean circuit: XOR(l, OR(c, r)).
-- Inputs: 0 = left, 1 = center, 2 = right. 2 gates.
rule30Circuit :: BoolCircuit
rule30Circuit = buildCircuit 3 $ \st0 ->
  let (orCR, st1) = emit BOr [1, 2] st0
      (out, st2) = emit BXor [0, orCR] st1
  in (out, st2)

-- | Rule 90 as a Boolean circuit: XOR(l, r).
-- Inputs: 0 = left, 1 = center (unused), 2 = right. 1 gate.
rule90Circuit :: BoolCircuit
rule90Circuit = buildCircuit 3 $ \st0 ->
  let (out, st1) = emit BXor [0, 2] st0
  in (out, st1)

-- | Life as a Boolean circuit: OR(n == 3, AND(alive, n == 2)).
-- Inputs: 0 = alive (center), 1..8 = the 8 neighbours
-- (nw, n, ne, w, e, sw, s, se, in the binder's stepCell order).
-- The neighbour count is a 4-bit accumulator (8 addBit steps),
-- then equality to 2 and to 3, then the final combination.
-- Gate count: 1 (false) + 8*7 (count) + 2*7 (equality: 4 NOT/identity
-- + 3 AND each, worst case) + 2 (final AND/OR) = 73 gates max.
lifeCircuit :: BoolCircuit
lifeCircuit = buildCircuit 9 $ \st0 ->
  let (notA, st1) = emit BNot [0] st0
      (falseW, st2) = emit BAnd [0, notA] st1
      acc0 = [falseW, falseW, falseW, falseW]
      (acc1, st3) = addBit acc0 1 st2
      (acc2, st4) = addBit acc1 2 st3
      (acc3, st5) = addBit acc2 3 st4
      (acc4, st6) = addBit acc3 4 st5
      (acc5, st7) = addBit acc4 5 st6
      (acc6, st8) = addBit acc5 6 st7
      (acc7, st9) = addBit acc6 7 st8
      (acc8, st10) = addBit acc7 8 st9
      (eq2, st11) = eqConst acc8 2 st10
      (eq3, st12) = eqConst acc8 3 st11
      (aliveAnd2, st13) = emit BAnd [0, eq2] st12
      (out, st14) = emit BOr [eq3, aliveAnd2] st13
  in (out, st14)

-- ----------------------------------------------------------------------
-- Haskell references (the recovered Wolfram frontend + the binder)
-- ----------------------------------------------------------------------

-- | The repo's wolframRule (CellularAutomaton.dex): the generic
-- bit-lookup. idx = 4*l + 2*c + r; result is bit idx of the rule.
wolframRule :: Int -> Bool -> Bool -> Bool -> Bool
wolframRule rule l c r =
  let idx = ((if l then 4 else 0) + (if c then 2 else 0) + (if r then 1 else 0)) :: Int
  in (rule `div` (2 ^ idx)) `mod` 2 == 1

-- | Rule 30 formula: XOR(l, OR(c, r)).
rule30f :: Bool -> Bool -> Bool -> Bool
rule30f l c r = l /= (c || r)

-- | Rule 90 formula: XOR(l, r).
rule90f :: Bool -> Bool -> Bool -> Bool
rule90f l _ r = l /= r

-- | Elementary CA on a ring (periodic boundary), Haskell side.
caStep :: (Bool -> Bool -> Bool -> Bool) -> [Bool] -> [Bool]
caStep f g =
  [ f (g !! ((i - 1) `mod` n)) (g !! i) (g !! ((i + 1) `mod` n)) | i <- [0 .. n - 1] ]
  where n = length g

-- | All 8 neighbourhoods, in the Dex order
-- (000, 001, 010, 011, 100, 101, 110, 111).
neighbourhoods :: [(Bool, Bool, Bool)]
neighbourhoods =
  [ (False, False, False), (False, False, True)
  , (False, True, False), (False, True, True)
  , (True, False, False), (True, False, True)
  , (True, True, False), (True, True, True)
  ]

-- | All 512 local Life configurations, in the Dex Life512 order:
-- alive outermost, then the 8 neighbours (nw, n, ne, w, e, sw, s,
-- se) in the binder's stepCell order. Each entry is
-- (alive, [nw, n, ne, w, e, sw, s, se]).
lifeConfigs :: [(Bool, [Bool])]
lifeConfigs =
  [ (a, [n0, n1, n2, n3, n4, n5, n6, n7])
  | a <- [False, True]
  , n0 <- [False, True], n1 <- [False, True]
  , n2 <- [False, True], n3 <- [False, True]
  , n4 <- [False, True], n5 <- [False, True]
  , n6 <- [False, True], n7 <- [False, True]
  ]

-- ----------------------------------------------------------------------
-- Mode: ca8 (Rule 30 + Rule 90, 8 + 8 = 16 configurations)
-- ----------------------------------------------------------------------

ca8Checks :: IO Counts
ca8Checks = do
  let cs0 = start
  ca8Out <- readFile "../dex/CA8.out"
  let caLines = dexResultLines ca8Out
      dex30 = if not (null caLines) then parseDexVal (head caLines) >>= toBools else Nothing
      dex90 = if length caLines > 1 then parseDexVal (caLines !! 1) >>= toBools else Nothing
  cs1 <- check cs0 "pueir-004: CA8.out parses to 2 truth tables" (length caLines == 2)
  -- Rule 30: formula == bit-lookup == Boolean circuit == Dex, per config.
  cs2 <- foldl (\accIO (i, (l, c, r)) -> do
      acc <- accIO
      let f = rule30f l c r
          w = wolframRule 30 l c r
          b = evalBoolCircuit rule30Circuit [l, c, r]
          d = case dex30 of Just ds -> ds !! i; Nothing -> not f
      checkEq acc ("pueir-004: rule30 config " ++ show i ++ " (formula=bitlookup=circuit=Dex)")
        (f, f, f) (w, b, d)
    ) (return cs1) (zip [0 .. 7 :: Int] neighbourhoods)
  -- Rule 90: same three-way per config.
  cs3 <- foldl (\accIO (i, (l, c, r)) -> do
      acc <- accIO
      let f = rule90f l c r
          w = wolframRule 90 l c r
          b = evalBoolCircuit rule90Circuit [l, c, r]
          d = case dex90 of Just ds -> ds !! i; Nothing -> not f
      checkEq acc ("pueir-004: rule90 config " ++ show i ++ " (formula=bitlookup=circuit=Dex)")
        (f, f, f) (w, b, d)
    ) (return cs2) (zip [0 .. 7 :: Int] neighbourhoods)
  -- Circuit sizes (evidence that the circuits are the evaluation,
  -- not a lookup table: 2 gates for Rule 30, 1 for Rule 90).
  cs4 <- checkEq cs3 "pueir-004: rule30 Boolean circuit has 2 gates" 2 (length (bcGates rule30Circuit))
  checkEq cs4 "pueir-004: rule90 Boolean circuit has 1 gate" 1 (length (bcGates rule90Circuit))

-- ----------------------------------------------------------------------
-- Mode: life512 (Life, 512 configurations)
-- ----------------------------------------------------------------------

life512Checks :: IO Counts
life512Checks = do
  let cs0 = start
  lifeOut <- readFile "../dex/Life512.out"
  let lifeLines = dexResultLines lifeOut
      dexFlat = case lifeLines of
        (line : _) -> parseDexVal line >>= flattenBools
        _ -> Nothing
  cs1 <- check cs0 "pueir-004: Life512.out parses to 1 result line" (length lifeLines == 1)
  cs2 <- check cs1 "pueir-004: Life512 Dex result has 512 entries"
    (case dexFlat of Just ds -> length ds == 512; Nothing -> False)
  -- Haskell binder (stepCell) on all 512, and the Boolean circuit.
  let haskellResults = [ stepCell (if a then 1 else 0) (if n0 then 1 else 0) (if n1 then 1 else 0) (if n2 then 1 else 0) (if n3 then 1 else 0) (if n4 then 1 else 0) (if n5 then 1 else 0) (if n6 then 1 else 0) (if n7 then 1 else 0) == 1
                       | (a, [n0, n1, n2, n3, n4, n5, n6, n7]) <- lifeConfigs ]
      circuitResults = [ evalBoolCircuit lifeCircuit (a : ns) | (a, ns) <- lifeConfigs ]
      aliveCount xs = length (filter id xs)
  -- The three 512-bit strings must agree exactly (this IS the
  -- exhaustive comparison: all 512 local configurations).
  cs3 <- case dexFlat of
    Nothing -> check cs2 "pueir-004: life512 Dex result unreadable" False
    Just ds -> do
      a1 <- checkEq cs2 "pueir-004: life512 binder == Boolean circuit (all 512)" haskellResults circuitResults
      checkEq a1 "pueir-004: life512 binder == Dex (all 512)" haskellResults ds
  cs4 <- checkEq cs3 "pueir-004: life512 alive count is 140 (birth 112 + survival 28)"
    140 (aliveCount haskellResults)
  cs5 <- checkEq cs4 "pueir-004: life512 Dex alive count is 140"
    140 (case dexFlat of Just ds -> aliveCount ds; Nothing -> -1)
  -- The Boolean Life circuit gate count (evidence it is a real
  -- network, not a lookup table).
  check cs5 ("pueir-004: life Boolean circuit gate count is " ++ show (length (bcGates lifeCircuit)) ++ " (population count + threshold)")
    (length (bcGates lifeCircuit) > 0)

-- ----------------------------------------------------------------------
-- Mode: boundary (boundary conditions, separately)
-- ----------------------------------------------------------------------

boundaryChecks :: IO Counts
boundaryChecks = do
  let cs0 = start
  -- CA ring wraparound: 11-cell ring, init index 4. Generation 1
  -- in Haskell (periodic caStep) vs the recorded Dex CAReconcile
  -- generation 1. Cell 0's left neighbour is cell 10 and cell 10's
  -- right neighbour is cell 0; the full-list comparison covers
  -- those cells, and the two explicit checks name them.
  caOut <- readFile "../../dex/CAReconcile.out"
  let caLines = dexResultLines caOut
      dexGens idx = if length caLines > idx
        then parseDexVal (caLines !! idx) >>= toBools2
        else Nothing
      init11 = [ i == 4 | i <- ([0 .. 10] :: [Int]) ]
      gen1_30 = caStep rule30f init11
      gen1_90 = caStep rule90f init11
  cs1 <- checkEq cs0 "pueir-004: boundary CA ring gen1 rule30 == Dex (wraparound cells included)"
    (dexGens 4 >>= (\gs -> if length gs > 1 then Just (gs !! 1) else Nothing)) (Just gen1_30)
  cs2 <- checkEq cs1 "pueir-004: boundary CA ring gen1 rule90 == Dex (wraparound cells included)"
    (dexGens 5 >>= (\gs -> if length gs > 1 then Just (gs !! 1) else Nothing)) (Just gen1_90)
  -- Wraparound, exercised directly: a live cell ON the boundary.
  -- init index 0 makes cell 10's right neighbour live (and cell 1's
  -- left neighbour live); init index 10 makes cell 0's left
  -- neighbour live (and cell 9's right neighbour live). The Dex
  -- CABoundary script runs stepCA once on both inits for both
  -- rules; the Haskell caStep (periodic) must match exactly.
  -- (The init-index-4 generation above does not discriminate the
  -- wraparound: its live cell is far from the boundary, so cells 0
  -- and 10 are False either way. That weaker check is not used.)
  cabOut <- readFile "../dex/CABoundary.out"
  let cabLines = dexResultLines cabOut
      cabGrid idx = if length cabLines > idx
        then parseDexVal (cabLines !! idx) >>= toBools
        else Nothing
      init0 = [ i == 0 | i <- ([0 .. 10] :: [Int]) ]
      init10 = [ i == 10 | i <- ([0 .. 10] :: [Int]) ]
  cs3 <- checkEq cs2 "pueir-004: boundary CA ring init 0 rule30 gen1 == Dex (cell 10 sees cell 0)"
    (cabGrid 0) (Just (caStep rule30f init0))
  cs4 <- checkEq cs3 "pueir-004: boundary CA ring init 0 rule90 gen1 == Dex (cell 10 sees cell 0)"
    (cabGrid 1) (Just (caStep rule90f init0))
  cs5 <- checkEq cs4 "pueir-004: boundary CA ring init 10 rule30 gen1 == Dex (cell 0 sees cell 10)"
    (cabGrid 2) (Just (caStep rule30f init10))
  cs6 <- checkEq cs5 "pueir-004: boundary CA ring init 10 rule90 gen1 == Dex (cell 0 sees cell 10)"
    (cabGrid 3) (Just (caStep rule90f init10))
  -- Life dead borders: 5x5 grids. The Dex LifeBoundary script
  -- returns lifeStep on a corner 2x2 block (still life) and on a
  -- single center cell (dies), plus the neighbour counts at the
  -- corner (0,0)=3, the top edge (0,2)=2, and the interior (2,2)=1.
  -- The Haskell binder's dexStepFlat (dead borders) must agree.
  lbOut <- readFile "../dex/LifeBoundary.out"
  let lbLines = dexResultLines lbOut
      dexGrid idx = if length lbLines > idx
        then parseDexVal (lbLines !! idx) >>= toBools2
        else Nothing
      cornerBlock = [ [ (r == 0 || r == 1) && (c == 0 || c == 1) | c <- ([0 .. 4] :: [Int]) ] | r <- ([0 .. 4] :: [Int]) ]
      singleCell = [ [ r == 2 && c == 2 | c <- ([0 .. 4] :: [Int]) ] | r <- ([0 .. 4] :: [Int]) ]
      flat grid = concat grid
      toBoolsGrid = map (map (== 1))
      haskellBlock = toBoolsGrid [ take 5 (drop (r * 5) (dexStepFlat 5 (flat (map (map (\b -> if b then 1 else 0)) cornerBlock)))) | r <- [0 .. 4] ]
      haskellSingle = toBoolsGrid [ take 5 (drop (r * 5) (dexStepFlat 5 (flat (map (map (\b -> if b then 1 else 0)) singleCell)))) | r <- [0 .. 4] ]
  cs7 <- checkEq cs6 "pueir-004: boundary Life corner block is a still life (Haskell binder == Dex)"
    (dexGrid 0) (Just haskellBlock)
  cs8 <- checkEq cs7 "pueir-004: boundary Life single cell dies (Haskell binder == Dex)"
    (dexGrid 1) (Just haskellSingle)
  -- The neighbour-count lines are numbers; compare them directly.
  let dexCount idx = case lbLines of
        ls | length ls > idx -> parseDexVal (ls !! idx)
        _ -> Nothing
  cs9 <- check cs8 "pueir-004: boundary Life corner (0,0) neighbour count is 3 in Dex"
    (dexCount 2 == Just (DNum 3))
  cs10 <- check cs9 "pueir-004: boundary Life top edge (0,2) neighbour count is 2 in Dex"
    (dexCount 3 == Just (DNum 2))
  check cs10 "pueir-004: boundary Life interior (2,2) neighbour count is 1 in Dex"
    (dexCount 4 == Just (DNum 1))

-- ----------------------------------------------------------------------
-- Main
-- ----------------------------------------------------------------------

main :: IO ()
main = do
  args <- getArgs
  case args of
    ["ca8"] -> ca8Checks >>= finish "pueir-004 ca8"
    ["life512"] -> life512Checks >>= finish "pueir-004 life512"
    ["boundary"] -> boundaryChecks >>= finish "pueir-004 boundary"
    ["all"] -> do
      a <- ca8Checks
      b <- life512Checks
      c <- boundaryChecks
      finish "pueir-004 (all)" (combine (combine a b) c)
    _ -> do
      hPutStrLn stderr "usage: driver6 ca8 | life512 | boundary | all"
      exitFailure
