-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main where
import OmegaResonance
import Data.List (sortOn,intercalate)
import System.Environment (getArgs)
import Control.Monad (unless)
import System.Exit (die)

cap :: Int
cap = 65536
readQ :: String -> QPair
readQ s = case break (=='/') s of
  (n,'/':d) | read d > (0::Integer) -> mkQPair (read n) (read d)
  _ -> error "invalid rational"
qstr :: QPair -> String
qstr (QPair a b) = show a ++ "/" ++ show b
fields :: PhiVal -> [String]
fields (PhiVal a b) = [qstr a,qstr b]
tsv :: [String] -> String
tsv = intercalate "\t"
assert :: Bool -> IO ()
assert c = unless c (die "reference assertion failed")
inv :: PhiVal -> PhiVal
inv z = case phiNorm z of
  QPair 0 _ -> error "zero inverse"
  QPair a b -> phiScale (if a<0 then mkQPair (-b) (-a) else mkQPair b a) (phiShadow z)
readN :: String -> Int
readN s = let n=read s::Integer in if abs n<=toInteger cap then fromInteger n else error "range"
q :: Integer -> QPair
q=qFromInteger
-- Horner evaluation of independently differentiated coefficient vectors.
derivativeAt :: [QPair] -> [QPair] -> QPair -> PhiVal
derivativeAt as bs x = foldr (\(i,z) r -> phiAdd (phiScale (q i) z) (phiScale x r)) phiZero
                          (zip [1..] (zipWith PhiVal (drop 1 as) (drop 1 bs)))
row :: [String] -> IO ()
row xs = case xs of
  ["PAIR",a,b,c,d] -> do
    let z=PhiVal (readQ a) (readQ b); w=PhiVal (readQ c) (readQ d)
        p=phiMul z w; nz=phiNorm z
        zero=nz==q 0
    assert (phiShadow (phiShadow z)==z && phiNorm (phiShadow z)==nz)
    assert (phiMul z (phiShadow z)==PhiVal (q 0) nz)
    assert (phiNorm p==phiConst (phiMul (PhiVal (q 0) nz) (PhiVal (q 0) (phiNorm w))))
    assert (phiShadow p==phiMul (phiShadow z) (phiShadow w))
    assert (phiMul z (phiAdd w phiOne)==phiAdd p z)
    unless zero (assert (phiMul z (inv z)==phiOne))
    putStrLn (tsv (xs++fields (phiAdd z w)++fields p++fields (phiShadow z)++
                   [qstr nz,qstr (phiNorm p)]++if zero then ["UNDEFINED","UNDEFINED"] else fields (inv z)))
  ["POWER",s] -> do
    let n=readN s; p=phiPower n; parity=if odd n then (-1) else 1
    assert (phiNorm p==q parity)
    assert (phiMul p (phiScale (q parity) (phiShadow p))==phiOne)
    putStrLn (tsv (xs++fields p++[qstr (phiNorm p)]))
  ["DIFF",a,b,c,d,e,f,x] -> putStrLn
    (tsv (xs++fields (derivativeAt (map readQ [a,b,c]) (map readQ [d,e,f]) (readQ x))))
  _ -> die "invalid fixture"
main :: IO ()
main = do
  [path] <- getArgs
  mapM_ (\(name,bias) -> putStrLn(tsv (["BIAS",name]++fields (symbolSumExact bias)))) (sortOn fst biases)
  assert (trsExact==PhiVal (mkQPair 872 5) (mkQPair 534 5) && trsNormExact==mkQPair (-1916) 5)
  putStrLn (tsv (["TRS"]++fields trsExact++[qstr trsNormExact]))
  mapM_ (row . words) . lines =<< readFile path
