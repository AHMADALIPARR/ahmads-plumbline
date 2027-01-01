-- SPDX-License-Identifier: MPL-2.0
-- Exact discrete port of the Rust CouplingMap representation only.
-- Values specify abstract symmetric graph weights, not a physical Hamiltonian.
module CouplingMap
 (CouplingMap,newMap,setCoupling,setField,coupling,field,energy,canonical)
 where
import Data.List (sort)
data CouplingMap=CM Integer [((Integer,Integer),Rational)] [(Integer,Rational)] deriving(Eq,Show)
newMap :: Integer -> Either String CouplingMap
newMap n | n<=0 || n>4096=Left "site bound"
         | otherwise=Right(CM n [] [])
valid :: Integer -> Integer -> Bool
valid n i=i>=0&&i<n
key :: Integer -> Integer -> (Integer,Integer)
key i j=(min i j,max i j)
upsert :: Ord k => k -> Rational -> [(k,Rational)] -> [(k,Rational)]
upsert k v xs=sort(if v==0 then rest else (k,v):rest) where rest=filter((/=k).fst) xs
setCoupling :: CouplingMap -> Integer -> Integer -> Rational -> Either String CouplingMap
setCoupling (CM n cs fs) i j v
 | not(valid n i&&valid n j)||i==j=Left "two-body index or self coupling"
 | otherwise=Right(CM n (upsert(key i j)v cs) fs)
setField :: CouplingMap -> Integer -> Rational -> Either String CouplingMap
setField (CM n cs fs) i v
 | not(valid n i)=Left "field index"
 | otherwise=Right(CM n cs(upsert i v fs))
coupling :: CouplingMap -> Integer -> Integer -> Either String Rational
coupling (CM n cs _) i j
 | not(valid n i&&valid n j)||i==j=Left "two-body index"
 | otherwise=Right(maybe 0 id(lookup(key i j)cs))
field :: CouplingMap -> Integer -> Either String Rational
field (CM n _ fs) i | valid n i=Right(maybe 0 id(lookup i fs))
                   | otherwise=Left "field index"
-- Abstract quadratic expression over ternary assignments, not physical energy.
energy :: CouplingMap -> [Integer] -> Either String Rational
energy (CM n cs fs) xs
 | toInteger(length xs)/=n || any (\x->x<(-1)||x>1) xs=Left "invalid ternary state"
 | otherwise=Right(sum[v*at i*at j|((i,j),v)<-cs]+sum[v*at i|(i,v)<-fs])
 where at i=fromInteger(xs!!fromInteger i)
canonical :: CouplingMap -> (Integer,[((Integer,Integer),Rational)],[(Integer,Rational)])
canonical(CM n cs fs)=(n,cs,fs)
