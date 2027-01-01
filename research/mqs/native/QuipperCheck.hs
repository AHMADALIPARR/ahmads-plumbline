-- SPDX-License-Identifier: MPL-2.0
-- Replay original source using only the bundled GHC mtl package, no Aeson/Quipper runtime.
module Main where
import qualified Quipper.Syntax as S
import qualified Quipper.Primitives as P
import qualified Quipper.ToIR as Q
import Control.Monad(unless)
import System.Exit(exitFailure)
assert :: String -> Bool -> IO ()
assert k ok=do putStrLn(k++"\t"++if ok then "PASS" else "FAIL");unless ok exitFailure
bell :: S.Circ (S.Wire,S.Wire)
bell=do
 a<-P.freshQubit
 b<-P.freshQubit
 P.hadamard a
 P.cnot a b
 P.measure a 0
 P.measure b 1
 return(a,b)
main :: IO ()
main=do
 let (ops,n)=S.extractOps bell
 assert "ORIGINAL_BELL_WIRES" (n==2)
 assert "ORIGINAL_BELL_TAPE" (ops==[S.QInit False (S.Wire 0),S.QInit False (S.Wire 1),S.Hadamard (S.Wire 0),S.CNOT (S.Wire 0) (S.Wire 1),S.QMeasure (S.Wire 0) 0,S.QMeasure (S.Wire 1) 1])
 assert "ORIGINAL_CLASSICAL_COUNTEREXAMPLE" (case Q.toIR bell of Left _->True;Right _->False)
 putStrLn("ORIGINAL_TO_IR\t"++show(Q.toIR bell))
