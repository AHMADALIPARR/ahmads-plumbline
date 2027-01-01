-- SPDX-License-Identifier: MPL-2.0
module Main where
import Control.Monad (unless)
import Data.List (nub)
import Data.Ratio ((%))
import System.Exit (exitFailure)
import SparseVoxel
assert :: String -> Bool -> IO ()
assert label ok=do
 putStrLn(label++"\t"++if ok then "PASS" else "FAIL")
 unless ok exitFailure
choose :: Integer -> Integer -> Integer
choose n k=product [n-k+1..n] `div` product [1..k]
independent :: Integer -> Integer -> Rational
independent a n=sum [((-1)^j)*choose a j*(a-j)^n|j<-[0..a]] % (a^n)
main :: IO ()
main=do
 let grids=[g|v<-[1..12],t<-[1..8],Right g<-[makeGrid v t 1]]
     rows=[(g,(i,j,k,u))|g@(Grid v t _)<-grids,i<-[0..v-1],j<-[0..v-1],k<-[0..v-1],u<-[0..t-1]]
 assert "ADDRESS_ROUNDTRIPS" (all (\(g,x)->(encode g x >>= decode g)==Right x) rows)
 putStrLn("ADDRESS_CASES\t"++show(length rows))
 assert "ADDRESS_FULL_DOMAIN" (all (\g@(Grid v t _)->all (\i->(decode g i >>= encode g)==Right i) [0..v^(3::Int)*t-1]) grids)
 assert "ADDRESS_BOUNDARY_REJECT" (all (\g@(Grid v t _)->either (const True) (const False) (decode g (v^(3::Int)*t)) && either (const True) (const False) (encode g (0,0,0,-1))) grids)
 assert "CLIPPING_VISIBLE" (quantize (Grid 4 1 1) (-3)==(0,True) && quantize (Grid 4 1 1) 2==(3,True))
 assert "CENTRE_EXACT" (centre (Grid 4 1 (1%2)) 0==Right(-3%4)&&errorSquaredBound (Grid 4 1 (1%2))==3%16)
 let cases=[(a,n)|a<-[1..16],n<-[0..64]]
 assert "COUPON_INCLUSION_EXCLUSION" (all (\(a,n)->complete a n==Right(independent a n)) cases)
 putStrLn("COUPON_CASES\t"++show(length cases))
 let brute a n=toInteger(length(filter ((==fromInteger a).length.nub) (sequence(replicate (fromInteger n) [1..a]))))%(a^n)
 assert "COUPON_EXHAUSTIVE_WORDS" (all (\(a,n)->complete a n==Right(brute a n)) [(a,n)|a<-[1..4],n<-[0..6]])
 assert "COUPON_SINGLETON_VARIANCE" (variance 1==Right 0)
 assert "COUPON_TEN_EXPECTATION" (expected 10==Right(7381%252))
 assert "UNIFORM_MASS" (all (\a->uniformProbability a==Right(1%a)) [1..256])
