-- SPDX-License-Identifier: MPL-2.0
module Main where
import Control.Monad (unless)
import Data.Ratio ((%))
import System.Environment (getArgs)
import System.Exit (exitFailure)
import Pueir.ExactAlgebra
import Pueir.SExpr
import QuantumBridge
assert :: String -> Bool -> IO ()
assert name ok=do
 putStrLn(name++"\t"++if ok then "PASS" else "FAIL")
 unless ok exitFailure
norm :: State -> Qsqrt2
norm=foldr(qAdd . cNormSq)qZero
gate :: SExpr -> Maybe [[Csqrt2]]
gate (SList [SSym "h",SInt q])=hOn q
gate (SList [SSym "x",SInt q])=xOn q
gate (SList [SSym "cnot",SInt 0,SInt 1])=Just cnotGate
gate (SList [SSym "cz",SInt 0,SInt 1])=do
 h<-hOn 1
 return(matMul4 h(matMul4 cnotGate h))
gate _=Nothing
evaluate :: String -> Either String State
evaluate source=do
 expr<-parseSExpr source
 case expr of
  SList [SSym "circuit",SList[SSym "name",SSym "mqs-guppy"],SList[SSym "qubits",SInt 2],SList(SSym "gates":ops)]->
    case mapM gate ops of
     Nothing->Left "unsupported exact two-qubit operation"
     Just gs->Right(foldl (flip matVec4) [cOne,cZero,cZero,cZero] gs)
  _->Left "unsupported circuit"
main :: IO ()
main=do
 paths<-getArgs
 case paths of
  [b,g]->do
   bell<-evaluate <$> readFile b
   grover<-evaluate <$> readFile g
   assert "BELL_EXACT_PUEIR" (bell==Right bellPlus)
   assert "GROVER_EXACT_PUEIR" (fmap (map cNormSq) grover==Right[qZero,qZero,qZero,qOne])
  _->exitFailure
 assert "GENOTYPE_EXACT_NORM" (all((==qOne).norm.genotype)[0..7])
 assert "GENOTYPE_EXPECTATION" (map(sigmaZ.genotype)[0..3]==map Just[qOne,qZero,qFromInt(-1),qZero])
 assert "ENTANGLEMENT_NOT_CLONING" (partialClone(genotype 1)==Just bellPlus)
 assert "MUTATION_PERIOD" (all(\k->mutation k 8==k)[0..7])
 assert "MATING_UNSUPPORTED_HALF_STEP" (mate 0 1==Nothing&&mate 0 2==Just 1)
 let plus=genotype 1;rho=density plus
 assert "DAMP_ZERO_IDENTITY" ((rho >>= damp 0)==rho)
 assert "DAMP_FULL_RESET" ((rho >>= damp 1)==density(genotype 0))
 assert "DAMP_HALF_TRACE" (case rho >>= damp(1%2) of Just [[a,b],[c,d]]->cAdd a d==cOne&&cConj b==c;_->False)
 assert "DAMP_UNREPRESENTABLE_REJECT" ((rho >>= damp(1%3))==Nothing)
 -- Explicit historical counterexample: the NASM cosine polynomial starts
 -- at 2, not 1, and its gamma=0 update multiplies coherence by zero.
 let legacyCos x=2-x*x/2+x^ (4::Int)/24 :: Rational
 assert "SOURCE_DERIVED_COS_ZERO_COUNTEREXAMPLE" (legacyCos 0/=1)
 let legacyCoherence gamma c=c*gamma/2 :: Rational
 assert "SOURCE_DERIVED_GAMMA_ZERO_COUNTEREXAMPLE" (legacyCoherence 0 (1%2)/=1%2)
