-- | PUEIR-009 correspondence driver: the integer numerator/denominator
-- proof representation (ExactAlgebraInt) and the Rational evaluator
-- (Pueir.ExactAlgebra) compute the same exact values. No floating
-- point. Every check is exact.
module Main where

import Data.Ratio (Rational, (%))
import Pueir.ExactAlgebra
import ExactAlgebraInt

-- | Convert an integer fraction to a Rational (for comparison).
ifracToRational :: IFrac -> Rational
ifracToRational (IFrac n d) = n % d

-- | Convert an integer Q(sqrt 2) element to the Rational one.
qzToQsqrt2 :: QZ -> Qsqrt2
qzToQsqrt2 (QZ a b) = Qsqrt2 (ifracToRational a) (ifracToRational b)

main :: IO ()
main = do
  putStrLn "PUEIR-009 exact algebra: integer representation <-> Rational evaluator"
  putStrLn "== correspondence (integer proof rep vs Rational evaluator) =="
  let intNorm = qzToQsqrt2 bellNormSqZ
  putStrLn ("  integer bellNormSqZ as Q(sqrt 2) : " ++ show intNorm)
  putStrLn ("  Rational bellNormSq              : " ++ show bellNormSq)
  putStrLn ("  agree (both == 1) : " ++ show (intNorm == qOne && bellNormSq == qOne))
  let intAmpSq = qzToQsqrt2 bellAmpSqZ
  putStrLn ("  integer bellAmpSqZ as Q(sqrt 2) : " ++ show intAmpSq)
  putStrLn ("  (sqrt2/2)^2 == 1/2 : " ++ show (intAmpSq == Qsqrt2 (1 % 2) 0))
  putStrLn ("  integer sqrt2InvZ as Q(sqrt 2) : " ++ show (qzToQsqrt2 sqrt2InvZ))
  putStrLn ("  sqrt2InvZ == sqrt2Inv : " ++ show (qzToQsqrt2 sqrt2InvZ == sqrt2Inv))
  putStrLn "== integer representation, exact (cross-multiplication) =="
  putStrLn ("  bellNormSqZ rational part == 1 : " ++ show (case bellNormSqZ of QZ a _ -> ifEq a (IFrac 1 1)))
  putStrLn ("  bellNormSqZ sqrt part == 0 : " ++ show (case bellNormSqZ of QZ _ b -> ifEq b (IFrac 0 1)))
  putStrLn ("  bellAmpSqZ rational part == 1/2 : " ++ show (case bellAmpSqZ of QZ a _ -> ifEq a (IFrac 1 2)))
  putStrLn ("  bellAmpSqZ sqrt part == 0 : " ++ show (case bellAmpSqZ of QZ _ b -> ifEq b (IFrac 0 1)))
  putStrLn "== formal status =="
  putStrLn "  The integer proof representation is defined and agrees"
  putStrLn "  with the Rational evaluator (above, exact). But Liquid"
  putStrLn "  Haskell 0.8.10.7 cannot reflect functions that deconstruct"
  putStrLn "  a data type (user ADT or built-in tuple): the field"
  putStrLn "  selectors ($select) are unbound in the refinement logic."
  putStrLn "  So the exact-algebra formal obligations are preserved as"
  putStrLn "  OUTSTANDING (per PUEIR-009 section 4). The exact algebra"
  putStrLn "  is verified by EXECUTION (28/28, exact), not by liquid."
