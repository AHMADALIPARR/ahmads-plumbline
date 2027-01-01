-- SPDX-License-Identifier: MPL-2.0
-- NASM input semantics ported only in the exact Q(sqrt2,i) domain.
-- Use the existing PUEIR algebra instead of a second state-vector engine.
module QuantumBridge where
import Pueir.ExactAlgebra
import Data.Ratio ((%))
type State=[Csqrt2]
type Density=[[Csqrt2]]
-- theta = k*pi/2, amplitude angle theta/2 = k*pi/4. State period 8.
genotype :: Integer -> State
genotype k=let (a,b)=table !! fromInteger(k `mod` 8) in [a,b]
 where h=(cFromQsqrt2 sqrt2Inv);n=cNeg
       table=[(cOne,cZero),(h,h),(cZero,cOne),(n h,h),(n cOne,cZero),(n h,n h),(cZero,n cOne),(h,n h)]
sigmaZ :: State -> Maybe Qsqrt2
sigmaZ [a,b]=Just(qSub(cNormSq a)(cNormSq b))
sigmaZ _=Nothing
-- The original "clone" squares amplitudes; corrected entanglement via CNOT.
partialClone :: State -> Maybe State
partialClone [a,b]=Just(matVec4 cnotGate [a,cZero,b,cZero])
partialClone _=Nothing
mutation :: Integer -> Integer -> Integer
mutation k delta=(k+delta) `mod` 8
-- Mean angle on the explicitly encoded unwrapped integer domain only.
mate :: Integer -> Integer -> Maybe Integer
mate x y | even(x+y)=Just((x+y) `div` 2)
         | otherwise=Nothing
density :: State -> Maybe Density
density [a,b]=Just[[cMul a(cConj a),cMul a(cConj b)],[cMul b(cConj a),cMul b(cConj b)]]
density _=Nothing
-- A discrete amplitude-damping channel, not the original Euler approximation.
-- sqrt(1-p) remains within the existing exact field for these probabilities.
damp :: Rational -> Density -> Maybe Density
damp p [[a,b],[c,d]]=do
 s<-case p of
     0->Just cOne
     1->Just cZero
     x|x==1%2->Just (cFromQsqrt2 sqrt2Inv)
     _->Nothing
 let pc=cFromRational p;keep=cFromRational(1-p)
 return [[cAdd a(cMul pc d),cMul s b],[cMul s c,cMul keep d]]
damp _ _=Nothing
-- Existing matrix arithmetic lifted to the two-qubit basis |00>,|01>,|10>,|11>.
tensor2 :: [[Csqrt2]] -> [[Csqrt2]] -> [[Csqrt2]]
tensor2 a b=[[cMul(i!!j)(k!!l)|j<-[0,1],l<-[0,1]]|i<-a,k<-b]
hOn :: Integer -> Maybe [[Csqrt2]]
hOn 0=Just(tensor2 hGate identity2)
hOn 1=Just(tensor2 identity2 hGate)
hOn _=Nothing
-- The exact X operation is H T^4 H, not a new primitive kernel.
xMat :: [[Csqrt2]]
xMat=matMul2 hGate(matMul2 (iterate (matMul2 tGate) identity2 !! 4) hGate)
xOn :: Integer -> Maybe [[Csqrt2]]
xOn 0=Just(tensor2 xMat identity2)
xOn 1=Just(tensor2 identity2 xMat)
xOn _=Nothing
