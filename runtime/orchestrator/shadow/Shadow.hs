-- Exact two-qubit Shadow Operator model; uses the existing PUEIR algebra.
-- This is circuit semantics only: no OS signals, process termination or
-- scheduler authority. Basis ordering is |q1 q0>, q0 least significant.
module Shadow where

import Data.Bits (testBit, xor, bit)
import Data.Char (isSpace)
import Data.List (stripPrefix)
import Control.Monad (foldM)
import qualified Pueir.ExactAlgebra as E
import qualified Quipper.Gates as G
import qualified Semantics as S
import Data.Complex (Complex((:+)))

data Op = H Int | CX Int Int | CZ Int Int | Measure Int Int
  deriving (Eq, Show)

type State = [E.Csqrt2]
type Matrix = [[E.Csqrt2]]

mirror, shadow, expected :: [Op]
mirror = [H 0, CX 0 1]
shadow = [H 0, CZ 0 1, H 0]
expected = mirror ++ shadow ++ [Measure 1 1, Measure 0 0]

-- Restricted OpenQASM 2.0 reader, not a general QASM compiler.
-- Exactly two quantum and classical bits; one statement per line.
-- All unsupported statements fail closed.
parseQasm :: String -> Either String [Op]
parseQasm input =
  case stripPrefix header statements of
    Nothing -> Left "unsupported QASM header or register dimensions"
    Just body -> do
      ops <- traverse parseOp body
      if ops == expected
        then Right ops
        else Left "Shadow circuit does not match the frozen gate/measurement sequence"
  where
    header = ["OPENQASM2.0;", "include\"qelib1.inc\";", "qregq[2];", "cregc[2];"]
    statements = filter (not . null) (map (filter (not . isSpace) . stripComment) (lines input))
    stripComment ('/':'/':_) = []
    stripComment (c:cs) = c : stripComment cs
    stripComment [] = []
    parseOp s = case lookup s grammar of
      Just op -> Right op
      Nothing -> Left ("unsupported QASM statement: " ++ s)
    grammar =
      [ ("hq[0];", H 0), ("hq[1];", H 1)
      , ("cxq[0],q[1];", CX 0 1), ("cxq[1],q[0];", CX 1 0)
      , ("czq[0],q[1];", CZ 0 1), ("czq[1],q[0];", CZ 1 0)
      , ("measureq[0]->c[0];", Measure 0 0)
      , ("measureq[1]->c[1];", Measure 1 1)
      ]

indices :: [Int]
indices = [0..3]

validQubit :: Int -> Bool
validQubit q = q == 0 || q == 1

basis :: Int -> State
basis k = [if i == k then E.cOne else E.cZero | i <- indices]

-- Construct the exact embedded matrix using the existing H matrix and
-- bit permutations. Avoid the endianness ambiguity of a fixed CX matrix.
exactMatrix :: Op -> Either String Matrix
exactMatrix (H q)
  | validQubit q = Right
      [[if other r == other c
          then E.hGate !! b r !! b c else E.cZero | c <- indices] | r <- indices]
  where
    b i = if testBit i q then 1 else 0
    other i = i - b i * bit q
exactMatrix (CX c t)
  | validQubit c && validQubit t && c /= t = Right
      [[if r == target col then E.cOne else E.cZero | col <- indices] | r <- indices]
  where target col = if testBit col c then xor col (bit t) else col
exactMatrix (CZ c t)
  | validQubit c && validQubit t && c /= t = Right
      [[if r /= col then E.cZero else
          if testBit r c && testBit r t then E.cNeg E.cOne else E.cOne
        | col <- indices] | r <- indices]
exactMatrix (Measure _ _) = Left "measurement is not a unitary matrix"
exactMatrix _ = Left "invalid qubit or repeated control/target"

applyExact :: State -> Op -> Either String State
applyExact v op
  | length v /= 4 = Left "state vector must have four amplitudes"
  | otherwise = fmap (\m -> E.matVec4 m v) (exactMatrix op)

runExact :: State -> [Op] -> Either String State
runExact = foldM applyExact

-- Independent numerical reference: existing PUEIR Semantics.applyGate.
-- No numerical tolerance is used by the exact model.
numericGate :: Op -> Either String G.Gate
numericGate (H q) | validQubit q =
  Right (G.Gate 1 G.Hadamard [] [fromIntegral q] Nothing)
numericGate (CX c t) | validQubit c && validQubit t && c /= t =
  Right (G.Gate 1 G.CNOT [fromIntegral c] [fromIntegral t] Nothing)
numericGate (CZ c t) | validQubit c && validQubit t && c /= t =
  Right (G.Gate 1 G.CZ [fromIntegral c] [fromIntegral t] Nothing)
numericGate _ = Left "unsupported numeric unitary"

runNumeric :: Int -> [Op] -> Either String [Complex Double]
runNumeric k ops = do
  gs <- traverse numericGate ops
  S.applyCircuit 2 gs (S.basisState 2 k)

toComplex :: E.Csqrt2 -> Complex Double
toComplex (E.Csqrt2 x y) = real x :+ real y
  where real (E.Qsqrt2 a b) = fromRational a + fromRational b * sqrt 2

parity :: Int -> [Op] -> Either String Bool
parity k ops = do
  exact <- runExact (basis k) ops
  numeric <- runNumeric k ops
  pure (S.stateApproxEq (map toComplex exact) numeric)

normSq :: State -> E.Qsqrt2
normSq = foldr E.qAdd E.qZero . map E.cNormSq

-- Pure two-qubit separability test: determinant of 2x2 amplitude array.
-- The determinant vanishes exactly iff a nonzero pure state is separable.
determinant :: State -> Either String E.Csqrt2
determinant [a,b,c,d] = Right (E.cSub (E.cMul a d) (E.cMul b c))
determinant _ = Left "state vector must have four amplitudes"

-- Enumerate both Z-basis measurement outcomes, without sampling.
-- We return P(c1,c0) in ascending binary order. The fixed register
-- mapping q1->c1 and q0->c0 is enforced by parseQasm.
probabilities :: State -> Either String [E.Qsqrt2]
probabilities v
  | length v /= 4 = Left "state vector must have four amplitudes"
  | normSq v /= E.qOne = Left "measurement requires a normalized state"
  | otherwise = Right (map E.cNormSq v)

-- Project a branch without dividing by square roots; return its exact
-- probability and unnormalized projected vector. Zero probability is
-- represented explicitly, not treated as a valid normalized state.
projectZ :: Int -> Bool -> State -> Either String (E.Qsqrt2, State)
projectZ q outcome v
  | not (validQubit q) = Left "invalid measured qubit"
  | length v /= 4 = Left "state vector must have four amplitudes"
  | otherwise =
      let projected = [if testBit i q == outcome then a else E.cZero
                      | (i,a) <- zip indices v]
      in Right (normSq projected, projected)
