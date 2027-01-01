-- SPDX-License-Identifier: AGPL-3.0-only OR LicenseRef-SnapKitty-Opaque-1.0
-- Bounded symbolic diagnostic functions; exact and approximate results separate.
module InformationReference
  ( scalarProjectionParity, quadraticMul, entropyBits, klBits, jointMIBits2 ) where

-- Exact sum-of-entries parity for a finite nonempty Nat array and scalar Nat.
scalarProjectionParity :: Integer -> [Integer] -> Either String (Integer,Integer,Bool)
scalarProjectionParity n xs
  | n<0 || null xs || any (<0) xs = Left "nonnegative scalar and nonempty Nat array required"
  | otherwise = Right (before,after,before==after)
  where before=sum xs `mod` 2
        after=sum(map (*n) xs) `mod` 2

-- Z_q[u]/(u^2-d), not necessarily a field. Canonical nonnegative residues.
quadraticMul :: Integer -> Integer -> (Integer,Integer) -> (Integer,Integer)
             -> Either String (Integer,Integer)
quadraticMul q d (a,b) (c,e)
  | q<=0 = Left "positive modulus required"
  | otherwise = Right ((a*c+d*b*e)`mod`q,(a*e+b*c)`mod`q)

distribution :: [Rational] -> Bool
distribution xs=not(null xs) && all (>=0) xs && sum xs==1
-- These values are numerical approximations, not exact real proofs.
entropyBits :: [Rational] -> Either String Double
entropyBits xs
  | not(distribution xs) = Left "normalized nonnegative distribution required"
  | otherwise = finiteResult $ negate $ sum [p*logBase 2 p | x<-xs,x>0,let p=fromRational x]
klBits :: [Rational] -> [Rational] -> Either String Double
klBits p q
  | length p/=length q || not(distribution p && distribution q) = Left "matching normalized nonnegative distributions required"
  | or(zipWith (\x y -> x>0&&y==0) p q) = Left "reference has zero probability on positive target support"
  | otherwise = finiteResult $ sum [fromRational x*logBase 2 (fromRational (x/y)) | (x,y)<-zip p q,x>0]
jointMIBits2 :: [Rational] -> Either String Double
jointMIBits2 joint@[a,b,c,d] = do
  h1 <- entropyBits [a+b,c+d]
  h2 <- entropyBits [a+c,b+d]
  h12 <- entropyBits joint
  finiteResult(h1+h2-h12)
jointMIBits2 _=Left "row-major 2 by 2 joint probability matrix required"
finiteResult :: Double -> Either String Double
finiteResult x
  | isNaN x || isInfinite x = Left "nonfinite numerical result"
  | otherwise = Right x
