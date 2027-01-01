-- SPDX-License-Identifier: AGPL-3.0-only OR LicenseRef-SnapKitty-Opaque-1.0
-- Bounded structural-information checks, not a semantic or experiential model.
module Main where
import qualified AlgebraicTokenProjection as A
import Data.Bits (testBit)
import Data.Char (chr,ord)
import Data.List (foldl',intercalate,nub,sort)
import Data.Ratio ((%),denominator,numerator)
import System.Environment (getArgs)
import System.Exit (die)

type Pair = (Integer,Integer)
parity :: [Integer] -> Integer
parity xs = sum xs `mod` 2
bits :: Int -> [Integer]
bits n = [if testBit n i then 1 else 0 | i <- [0..7]]
-- Polynomial convolution followed by reduction of X^2 to -1.
productRef :: Integer -> Pair -> Pair -> Pair
productRef q (a,b) (c,d) =
  let coeffs = [sum [x*y | (i,x)<-zip [0::Int,1] [a,b],(j,y)<-zip [0::Int,1] [c,d],i+j==k] | k<-[0..2]]
  in ((head coeffs-last coeffs)`mod`q,(coeffs!!1)`mod`q)
native :: Pair -> Pair -> Pair
native (a,b) (c,d)=let A.G x y=A.mulGaussianMod 2462 (A.G a b) (A.G c d) in (x,y)
ringPairs :: [Pair]
ringPairs=[(x,y)|x<-[-1,0,1,2,2461],y<-[-1,0,1,2,2461]]
encodeRef :: String -> Integer
encodeRef = foldl' (\a c -> a*257+toInteger(ord c)) 1
gaussSumRef :: [String] -> A.Gaussian
gaussSumRef xs = let es=map encodeRef xs in A.G (sum es) (sum (map (^(2::Int)) es))
log2Power :: Integer -> Integer
log2Power 1=0
log2Power n | n>1 && even n = 1+log2Power(n`div`2)
log2Power _=error "not a positive power of two"
entropyBits :: [Rational] -> Rational
entropyBits ps
  | sum ps /= 1 || any (<0) ps = error "invalid probability distribution"
  | otherwise = sum [if numerator p /= 1 then error "non-reciprocal-power-of-two probability"
                     else p * fromInteger(log2Power(denominator p)) | p<-ps,p/=0]
-- The finite joint distribution is explicitly 2x2 (row-major), rather
-- than concatenating marginal vectors to manufacture a joint.
mutualInfo :: [Rational] -> Rational
mutualInfo [a,b,c,d]=entropyBits [a+b,c+d]+entropyBits [a+c,b+d]-entropyBits [a,b,c,d]
mutualInfo _=error "expected 2x2 joint distribution"
qstr :: Rational -> String
qstr x=show(numerator x)++"/"++show(denominator x)
rows :: [String] -> String
rows=intercalate "\t"
data Lab=Verified Bool | Unknown
render :: Lab -> String
render (Verified b)=if b then "TRUE" else "FALSE"
render Unknown="UNESTABLISHED"
main :: IO ()
main=do
  args<-getArgs
  case args of
    [tasks,witness] -> do
      let domain=map bits [0..255]
          parityScaled n x=parity(map (*n) x)
          collision=[(a,b)|a<-[0..255::Int],b<-[a+1..255],parity(bits a)==parity(bits b)]
          aa=[chr 7,chr 260];bb=[chr 8,chr 3]
          s1=["CY","DX"];s2=reverse s1
          weights=[1%2,1%4,1%8,1%8]
          labels=[2::Int,0,3,1]
          relabel=[weights!!i|i<-labels]
          uniform=replicate 8 (1%8)
          projected=[sum [w|(i,w)<-zip [0..7::Int] uniform,parity(bits i)==p] | p<-[0,1]]
          iJoint=replicate 4 (1%4);cJoint=[1%2,0,0,1%2]
          exact k=case k of
            "SIA_ODD_SCALAR_PARITY" -> Verified(all (\x -> all (\n -> parityScaled n x==parity x) [9,11,13]) domain)
            "SIA_ALL_SCALAR_PARITY" -> Verified(all (\x -> all (\n -> parityScaled n x==parity x) [8..13]) domain)
            "SIA_PARITY_COLLISION" -> Verified(not(null collision))
            "SIA_RING_ASSOCIATIVE" -> Verified(and [native(native x y) z==native x(native y z)|x<-ringPairs,y<-ringPairs,z<-ringPairs])
            "SIA_RING_NONZERO_PRODUCT" -> Verified(native(2,0)(1231,0)/=(0,0))
            "SIA_TOKEN_ENCODING_INJECTIVE" -> Verified(A.encodeToken aa/=A.encodeToken bb)
            "SIA_TOKEN_ORDER_SENSITIVE" -> Verified(A.smashTokens s1/=A.smashTokens s2)
            "SIA_BOUNDED_LATCH" -> Verified(and [A.smash 16 (A.Embedding a b)==A.Embedding 0 0|a<-[0..63],b<-[0..63]])
            "SIA_RELABEL_ENTROPY" -> Verified(length(nub labels)==4&&sort labels==[0..3]&&entropyBits weights==entropyBits relabel)
            "SIA_PARITY_ENTROPY_PRESERVED" -> Verified(entropyBits uniform==entropyBits projected)
            "SIA_INDEPENDENT_MI_ZERO" -> Verified(mutualInfo iJoint==0)
            "SIA_IDENTICAL_MARGINALS_SAME_MI" -> Verified(mutualInfo iJoint==mutualInfo cJoint)
            "SIA_EXPERIENTIAL_BRIDGE" -> Unknown
            "SIA_PHYSICAL_IDENTIFICATION" -> Unknown
            "SIA_LATCH_SEMANTIC_CORRECTNESS" -> Unknown
            "SIA_GENERAL_CONSCIOUSNESS" -> Unknown
            "SIA_WORM_SKIP" -> Unknown
            _ -> error "unknown SIA proposition"
          nativeParity=and [native x y==productRef 2462 x y|x<-ringPairs,y<-ringPairs]
                      && A.encodeToken aa==encodeRef aa && A.encodeToken bb==encodeRef bb
                      && A.smashTokens s1==gaussSumRef s1 && A.smashTokens s2==gaussSumRef s2
          witnessRows=[rows["EVEN_SCALAR_COUNTEREXAMPLE","8","1",show(parity(bits 1)),show(parityScaled 8 (bits 1))],
                       rows["PARITY_COLLISION_COUNT",show(length collision)],
                       rows["GAUSSIAN_ZERO_DIVISOR","2,0","1231,0",show(native(2,0)(1231,0))],
                       rows["UNICODE_COLLISION","7,260","8,3",show(A.encodeToken aa),show(A.encodeToken bb)],
                       rows["ORDER_COLLISION","CY,DX","DX,CY",show(A.smashTokens s1),show(A.smashTokens s2)],
                       rows["RELABEL_ENTROPY",qstr(entropyBits weights),qstr(entropyBits relabel)],
                       rows["PARITY_ENTROPY",qstr(entropyBits uniform),qstr(entropyBits projected)],
                       rows["JOINT_MI",qstr(mutualInfo iJoint),qstr(mutualInfo cJoint)],
                       rows["NATIVE_NORMALIZED_PRODUCT_REFERENCE",show(length ringPairs^ (2::Int))],
                       rows["ASSOCIATIVITY_CASES",show(length ringPairs^ (3::Int))],
                       rows["ODD_SCALAR_CASES",show(3*length domain)],
                       rows["BOUNDED_LATCH_CASES","4096"]]
      if nativeParity then pure () else die "normalized-original parity failed"
      writeFile witness(unlines witnessRows)
      mapM_ (\line -> let k=takeWhile (/='\t') line in putStrLn(rows[k,render(exact k)])) . lines =<< readFile tasks
    _ -> die "usage: exact TASKS WITNESSES"
