-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main where
import qualified Pueir.ExactAlgebra as Q
import OmegaResonance
import System.Environment (getArgs)
import Data.Ratio ((%))
import Control.Monad (forM_,unless)
import System.Exit(die)

names :: [String]
names=["INVOLUTION","NORM_INVARIANT","NORM_MULT","NORM_RATIONAL","GEN_NEGATION","GEN_SQUARE_TWO","GEN_INVERSE_HALF","ZERO_POWER"]
source :: [Bool]
source=
  let z=Q.Qsqrt2 (3%7) (-2%5); w=Q.Qsqrt2 (-4%9) (5%3); g=Q.qSqrt2
  in [Q.qConj(Q.qConj z)==z,Q.qNormSq(Q.qConj z)==Q.qNormSq z,
      Q.qNormSq(Q.qMul z w)==Q.qNormSq z*Q.qNormSq w,
      Q.qMul z (Q.qConj z)==Q.qFromRational(Q.qNormSq z),Q.qConj g==Q.qNeg g,
      Q.qMul g g==Q.qFromInt 2,Q.qMul g (Q.qMul g (Q.qFromRational (1%2)))==Q.qOne,
      foldr Q.qMul Q.qOne ([]::[Q.Qsqrt2])==Q.qOne]
target :: [Bool]
target=
  let z=PhiVal (mkQPair 7 11) (mkQPair (-5) 13);w=PhiVal (mkQPair 9 17) (mkQPair 4 19);g=phiPower 1
      n=phiNorm z;m=phiNorm w
      mulNorm=phiNorm (phiMul z w)
  in [phiShadow(phiShadow z)==z,phiNorm(phiShadow z)==n,
      PhiVal (qFromInteger 0) mulNorm==phiMul (PhiVal (qFromInteger 0) n) (PhiVal (qFromInteger 0) m),
      phiMul z (phiShadow z)==PhiVal (qFromInteger 0) n,phiShadow g==phiNeg g,
      phiMul g g==phiFromInteger 2,phiMul g (phiScale (mkQPair 1 2) g)==phiOne,phiPower 0==phiOne]
main :: IO ()
main=do
  args<-getArgs
  case args of
    ["source"] -> do
      unless (and source) (die "source relationship failed")
      forM_ (zip names source) (\(n,_)->putStrLn (n++"\tTRUE"))
    ["target"] -> forM_ (zip names target) (\(n,v)->putStrLn (n++"\t"++if v then "TRUE" else "FALSE"))
    _ -> die "usage: source|target"
