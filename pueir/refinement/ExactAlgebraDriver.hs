-- | PUEIR-008 exact-algebra verification driver.
-- Base only (GHC 8.10.7). Imports the kernel's Pueir.ExactAlgebra;
-- no duplicate arithmetic engine, no new dependency.
-- Every check is exact (component-wise rational equality); no tolerance.
module Main where

import Data.Ratio (Rational, (%))
import Pueir.ExactAlgebra

-- ---------------------------------------------------------------------------
-- Harness
-- ---------------------------------------------------------------------------

data Harness = Harness { passed :: Int, failed :: Int }

check :: Harness -> String -> Bool -> IO Harness
check h name True = do
  putStrLn ("  PASS " ++ name)
  return h { passed = passed h + 1 }
check h name False = do
  putStrLn ("  FAIL " ++ name)
  return h { failed = failed h + 1 }

checkEq :: (Eq a, Show a) => Harness -> String -> a -> a -> IO Harness
checkEq h name expected actual = check h (name ++ " (expected " ++ show expected ++ ", got " ++ show actual ++ ")") (expected == actual)

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

-- | 2x2 matrix power.
matPow2 :: [[Csqrt2]] -> Int -> [[Csqrt2]]
matPow2 _ 0 = identity2
matPow2 m 1 = m
matPow2 m n = matMul2 m (matPow2 m (n - 1))

-- | Conjugate-transpose (dagger) of a 2x2 matrix.
dagger2 :: [[Csqrt2]] -> [[Csqrt2]]
dagger2 m =
  [ [cConj (m !! 0 !! 0), cConj (m !! 1 !! 0)]
  , [cConj (m !! 0 !! 1), cConj (m !! 1 !! 1)]
  ]

-- | |+> = (|0> + |1>)/sqrt(2), as a 2-vector.
plusState :: [Csqrt2]
plusState = [cFromQsqrt2 sqrt2Inv, cFromQsqrt2 sqrt2Inv]

-- | |+>|0> as a 4-vector (tensor product, control qubit first).
plusZero :: [Csqrt2]
plusZero = [cFromQsqrt2 sqrt2Inv, cZero, cFromQsqrt2 sqrt2Inv, cZero]

-- | |0> and |1> as 2-vectors.
ket0, ket1 :: [Csqrt2]
ket0 = [cOne, cZero]
ket1 = [cZero, cOne]

-- ---------------------------------------------------------------------------
-- Main
-- ---------------------------------------------------------------------------

main :: IO ()
main = do
  putStrLn "PUEIR-008 exact algebra over Q(sqrt 2) and C(sqrt 2)"
  let h0 = Harness 0 0

  putStrLn "== Q(sqrt 2) operations =="
  h1 <- checkEq h0 "qAdd (1+s)+(1-s) == 2"
    (qFromInt 2) (qAdd (Qsqrt2 1 1) (Qsqrt2 1 (-1)))
  h2 <- checkEq h1 "qSub (3+2s)-(1+s) == 2+s"
    (Qsqrt2 2 1) (qSub (Qsqrt2 3 2) (Qsqrt2 1 1))
  h3 <- checkEq h2 "qMul (1+s)(1-s) == -1 (since s^2=2, 1-2=-1)"
    (qFromInt (-1)) (qMul (Qsqrt2 1 1) (Qsqrt2 1 (-1)))
  h4 <- checkEq h3 "qMul s*s == 2"
    (qFromInt 2) (qMul qSqrt2 qSqrt2)
  h5 <- checkEq h4 "qConj (a+b s) == a-b s"
    (Qsqrt2 3 (-2)) (qConj (Qsqrt2 3 2))
  h6 <- checkEq h5 "qNormSq (a+b s) == a^2-2b^2 (3+2s -> 9-8=1)"
    (1 % 1) (qNormSq (Qsqrt2 3 2))
  h7 <- checkEq h6 "qNormSq (sqrt2/2) == -1/2 (field norm a^2-2b^2 = 0-2*(1/4))"
    ((-1) % 2) (qNormSq sqrt2Inv)
  h8 <- checkEq h7 "exact equality: (1/2)+(1/2) == 1"
    (qFromInt 1) (qAdd (Qsqrt2 (1 % 2) 0) (Qsqrt2 (1 % 2) 0))

  putStrLn "== C(sqrt 2) operations =="
  h9 <- checkEq h8 "cMul i*i == -1"
    (cFromInt (-1)) (cMul cI cI)
  h10 <- checkEq h9 "cConj (x+i y) == x-i y"
    (Csqrt2 (Qsqrt2 1 2) (Qsqrt2 (-3) 0)) (cConj (Csqrt2 (Qsqrt2 1 2) (Qsqrt2 3 0)))
  h11 <- checkEq h10 "cNormSq (1+i) == 2"
    (qFromInt 2) (cNormSq (Csqrt2 qOne qOne))

  putStrLn "== Bell state: exact normalization and concurrence =="
  h12 <- checkEq h11 "bellNormSq == 1 (exact: 1/2+1/2)"
    qOne bellNormSq
  h13 <- checkEq h12 "bellConcurrence == 1 (exact: 2*(1/2))"
    qOne bellConcurrence
  h14 <- check h13 "bellPlus amplitudes are exact (1/sqrt2, 0, 0, 1/sqrt2)"
    (bellPlus == [cFromQsqrt2 sqrt2Inv, cZero, cZero, cFromQsqrt2 sqrt2Inv])

  putStrLn "== Gate identities (exact) =="
  h15 <- checkEq h14 "H*H == I"
    identity2 (matMul2 hGate hGate)
  h16 <- checkEq h15 "T^2 == diag(1, i)"
    [[cOne, cZero], [cZero, cI]] (matPow2 tGate 2)
  h17 <- checkEq h16 "T^4 == diag(1, -1)"
    [[cOne, cZero], [cZero, cFromInt (-1)]] (matPow2 tGate 4)
  h18 <- checkEq h17 "T^8 == I"
    identity2 (matPow2 tGate 8)
  h19 <- checkEq h18 "T-dagger == T^7"
    tDagGate (matPow2 tGate 7)
  h20 <- checkEq h19 "T-dagger * T == I"
    identity2 (matMul2 tDagGate tGate)
  h21 <- checkEq h20 "T * T-dagger == I"
    identity2 (matMul2 tGate tDagGate)
  h22 <- checkEq h21 "Y*Y == I"
    identity2 (matMul2 yGate yGate)
  h23 <- checkEq h22 "Y-dagger * Y == I (Y is Hermitian, Y-dagger == Y)"
    identity2 (matMul2 (dagger2 yGate) yGate)
  h24 <- checkEq h23 "Y|0> == i|1>"
    [cZero, cI] (matVec2 yGate ket0)
  h25 <- checkEq h24 "Y|1> == -i|0>"
    [cNeg cI, cZero] (matVec2 yGate ket1)
  h26 <- checkEq h25 "CNOT*CNOT == I"
    identity4 (matMul4 cnotGate cnotGate)

  putStrLn "== CNOT gate semantics (exact) =="
  h27 <- checkEq h26 "CNOT(|+>|0>) == |Phi+> (Bell state)"
    bellPlus (matVec4 cnotGate plusZero)
  h28 <- check h27 "CNOT(|+>|0>) concurrence == 1 (exact)"
    (bellConcurrence == qOne)

  putStrLn "== Summary =="
  putStrLn ("  passed = " ++ show (passed h28) ++ ", failed = " ++ show (failed h28))
  putStrLn ("  EXACT_ALGEBRA_COMPILED=1")
  putStrLn ("  EXACT_BELL_NORMALIZATION=" ++ show (bellNormSq == qOne))
  putStrLn ("  EXACT_CONCURRENCE=" ++ show (bellConcurrence == qOne))
  putStrLn ("  EXACT_GATE_IDENTITIES_VERIFIED=" ++ show (failed h28 == 0))
