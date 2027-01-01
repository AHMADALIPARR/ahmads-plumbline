-- SPDX-License-Identifier: MPL-2.0
-- Bounded symbolic revision of the 1650b49 Fibonacci 3-anyon model.
-- Orthogonal basis F has sqrt(phi^-1); diagonal rescaling D=diag(1,sqrt(a))
-- gives F' = D^-1 F D = [[a,a],[1,-a]] and metric G=diag(1,a).
-- All entries in Z[z]/Phi10(z), z=e^(i*pi/5), Phi10=z^4-z^3+z^2-z+1.
-- No claim of general anyon dynamics, gravitational or biological physics.
module ExactAnyon where

import Data.List (foldl')
import Data.Complex (Complex((:+)))
import qualified MQS.AnyonModel.BraidCompiler as Original

data Z10 = Z10 Integer Integer Integer Integer deriving (Eq,Show)
coeff :: Z10 -> [Integer]
coeff (Z10 a b c d)=[a,b,c,d]
fromCoeffs :: [Integer] -> Z10
fromCoeffs [a,b,c,d]=Z10 a b c d
fromCoeffs _=error "internal coefficient width"
z0,z1,z :: Z10
z0=Z10 0 0 0 0
z1=Z10 1 0 0 0
z=Z10 0 1 0 0
add, mul :: Z10 -> Z10 -> Z10
add x y=fromCoeffs(zipWith (+) (coeff x) (coeff y))
neg :: Z10 -> Z10
neg=fromCoeffs . map negate . coeff
-- z^4 = z^3-z^2+z-1. Reduce top degree exactly, no numerical roots.
shiftZ :: Z10 -> Z10
shiftZ (Z10 a b c d)=Z10 (-d) (a+d) (b-d) (c+d)
scale :: Integer -> Z10 -> Z10
scale k=fromCoeffs . map (k*) . coeff
mul x y=foldl' add z0 (zipWith scale (coeff y) (take 4 (iterate shiftZ x)))
zpow :: Int -> Z10
zpow n=iterate shiftZ z1 !! (n `mod` 10)
conj :: Z10 -> Z10
conj x=foldl' add z0 (zipWith scale (coeff x) (map (zpow . negate) [0..3]))
aInvPhi :: Z10
aInvPhi=add (add z (zpow 9)) (neg z1)

data Mat=Mat Z10 Z10 Z10 Z10 deriving (Eq,Show)
ident, f, r, sigma2, metric :: Mat
ident=Mat z1 z0 z0 z1
f=Mat aInvPhi aInvPhi z1 (neg aInvPhi)
r=Mat (zpow 4) z0 z0 (zpow 7)
metric=Mat z1 z0 z0 aInvPhi
sigma2=mm f (mm r f)
mm :: Mat -> Mat -> Mat
mm (Mat a b c d) (Mat e g h i)=
 Mat (add (mul a e) (mul b h)) (add (mul a g) (mul b i))
     (add (mul c e) (mul d h)) (add (mul c g) (mul d i))
dagger :: Mat -> Mat
dagger (Mat a b c d)=Mat (conj a) (conj c) (conj b) (conj d)
-- In this fixed fusion basis only generators 1 and 2 are defined.
data Gen=One | Two | OneInv | TwoInv deriving (Eq,Show,Enum,Bounded)
inverse :: Gen -> Gen
inverse One=OneInv
inverse Two=TwoInv
inverse OneInv=One
inverse TwoInv=Two
matrix :: Gen -> Mat
matrix One=r
matrix Two=sigma2
matrix OneInv=Mat (zpow 6) z0 z0 (zpow 3)
matrix TwoInv=mm f (mm (matrix OneInv) f)
compile :: [Gen] -> Mat
compile=foldl' (\m g->mm (matrix g) m) ident
reverseWord :: [Gen] -> [Gen]
reverseWord=map inverse . reverse
preservesMetric :: Mat -> Bool
preservesMetric m=mm (dagger m) (mm metric m)==metric

-- Diagnostic comparison only in the original orthonormal numerical basis.
evalZ :: Z10 -> Complex Double
evalZ x=sum [fromInteger k * (cis (pi/5) ^ n) | (k,n)<-zip (coeff x) ([0..3]::[Int])]
  where cis t=cos t :+ sin t
orthonormal :: Mat -> Original.Matrix
orthonormal (Mat p q s t)=
 let b=sqrt (1/Original.phi) :+ 0
 in [[evalZ p,evalZ q/b],[b*evalZ s,evalZ t]]
numericOriginal :: Gen -> Original.Matrix
numericOriginal One=Original.rMatrix (Original.Sigma 1)
numericOriginal OneInv=Original.rMatrix (Original.SigmaInv 1)
numericOriginal Two=Original.braidWordToUnitary [Original.Sigma 2]
numericOriginal TwoInv=Original.braidWordToUnitary [Original.SigmaInv 2]
