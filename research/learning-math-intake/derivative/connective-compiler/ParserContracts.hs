module Main where
import Control.Monad (unless)
import Data.Ratio ((%))
import LiquidLean.Jacobian.QuantumFortranBridge (parsePolynomialString)
import LiquidLean.Jacobian.Theorem3Kernel (fromTerms)
main :: IO ()
main=do
 let positive=[("1*u^4 + 2*u^2*x + 1*x^4",[(4,0,1),(2,1,2),(0,4,1)]),("1.0*u^2*x^0+ 2.0*u^1*x^1+ 1.0*u^0*x^2",[(2,0,1),(1,1,2),(0,2,1)]),("-0.125*u + 3/8*x",[(1,0,-1%8),(0,1,3%8)]),("u^3+x^3",[(3,0,1),(0,3,1)]),("2-3*x-4*u",[(0,0,2),(0,1,-3),(1,0,-4)]),("u*u*x",[(2,1,1)])]
     invalid=["u^(-1)","3/0*x","1*u^65","1*x+","u**x","nan*x","1e*2"]
 mapM_ (\(s,ts)->unless (parsePolynomialString s==Right(fromTerms ts)) (fail s)) positive
 mapM_ (\s->case parsePolynomialString s of Left _->pure ();Right _->fail s) invalid
 putStrLn "parser_exact_checks=13"
