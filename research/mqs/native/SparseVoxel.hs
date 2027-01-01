-- SPDX-License-Identifier: MPL-2.0
-- Exact symbolic slice of the original Cartesian voxel and uniform recovery kernels.
-- No claim for unstated physical measurement or molecular reconstruction.
module SparseVoxel where
import Data.Ratio ((%))
import Data.List (foldl')
data Grid=Grid Integer Integer Rational deriving (Eq,Show) -- resolution, types, voxel size
makeGrid :: Integer -> Integer -> Rational -> Either String Grid
makeGrid v t s
 | v<=0 || t<=0 || s<=0 = Left "positive grid dimensions and voxel size required"
 | otherwise=Right(Grid v t s)
encode :: Grid -> (Integer,Integer,Integer,Integer) -> Either String Integer
encode (Grid v t _) (i,j,k,u)
 | any (\x->x<0||x>=v) [i,j,k] || u<0 || u>=t = Left "address bounds"
 | otherwise=Right(((i*v+j)*v+k)*t+u)
decode :: Grid -> Integer -> Either String (Integer,Integer,Integer,Integer)
decode (Grid v t _) c
 | c<0||c>=v^ (3::Int)*t=Left "encoded address bounds"
 | otherwise=let (a,u)=c `divMod` t;(w,k)=a `divMod` v;(i,j)=w `divMod` v in Right(i,j,k,u)
quantize :: Grid -> Rational -> (Integer,Bool)
quantize (Grid v _ s) x =
 let raw=floor((x+fromInteger v*s/2)/s)
 in (max 0 (min (v-1) raw),raw<0||raw>=v)
centre :: Grid -> Integer -> Either String Rational
centre (Grid v _ s) i
 | i<0||i>=v=Left "coordinate bounds"
 | otherwise=Right((fromInteger i+1/2)*s-fromInteger v*s/2)
errorSquaredBound :: Grid -> Rational
errorSquaredBound (Grid _ _ s)=3*s*s/4
-- Integer bit length, no logarithmic rounding. Historical minimum is one qubit.
requiredQubits :: Grid -> Integer
requiredQubits (Grid v t _)=max 1 (go (v^(3::Int)*t-1))
 where go 0=0;go n=1+go(n `div` 2)

harmonic :: Integer -> Rational
harmonic a=sum [1%k|k<-[1..a]]
expected :: Integer -> Either String Rational
expected a | a<0=Left "negative support"
           | otherwise=Right(fromInteger a*harmonic a)
variance :: Integer -> Either String Rational
variance a
 | a<0=Left "negative support"
 | otherwise=Right(fromInteger(a*a)*sum [1%(k*k)|k<-[1..a]]-fromInteger a*harmonic a)
-- Number of length-n words on a equiprobable symbols containing all a.
-- Finite exact counts, not a Brownian model or hardware recall guarantee.
complete :: Integer -> Integer -> Either String Rational
complete a n
 | a<0||n<0||a>256||n>4096=Left "bounded support/shots"
 | a==0=Right 1
 | otherwise=Right(last (foldl' (\r _->step r) (1:replicate (fromInteger a) 0) [1..n]) % (a^n))
 where step xs=zipWith3 (\k now prev->k*now+(a-k+1)*prev) [0..a] xs (0:xs)
uniformProbability :: Integer -> Either String Rational
uniformProbability a | a<=0=Left "empty support"
                     | otherwise=Right(1%a)
