-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Independent finite rational reference for the bounded objective-selection port.
module Main where
import Data.Char (ord)
import Data.List (groupBy, intercalate, maximumBy)
import Data.Ord (comparing)
import Data.Ratio ((%),numerator,denominator)
import qualified Sha256 as S
import System.Environment (getArgs)
import System.Exit (die)

type Key = (Int,String)
type Candidate = (Int,Key,Int,Int)
split :: String -> [String]
split s = case break (=='\t') s of (a,[]) -> [a]; (a,_:r) -> a:split r
h :: String -> [Int]
h = S.sha256Bytes . map ord
identity :: Key -> [[Int]]
identity (r,st) = [h ("ECA-RING:"++show r++":"++st),h ("ECA-RING:PERIODIC:WIDTH:"++show (length st)),h "ECA-RING:EXACT-NEXT-STATE-V1"]
sim :: Key -> Key -> Int
sim a b = length [() | (x,y)<-zip (identity a) (identity b), (u,v)<-take 8 (zip x y), u==v]
score :: [Key] -> Candidate -> Rational
score old (_,key,cost,_) = let novelty=(24-maximum (0:map (sim key) old))%24; c=cost%200000 in (2%5)*fromIntegralRat novelty+(1%5)*(1-fromIntegralRat c)+(1%5)*fromIntegralRat c+1%5
  where fromIntegralRat q=toInteger (numerator q)%toInteger (denominator q)
rat :: Rational -> String
rat q = show (numerator q) ++ if denominator q==1 then "" else '/':show (denominator q)
parse :: String -> Candidate
parse s = case split s of [ep,r,st,c,p] -> (read ep,(read r,st), read c,read p); _ -> error "plan row"
parseRef :: String -> Key
parseRef s = case split s of [r,st,_] -> (read r,st); _ -> error "reference row"
keyOf :: Candidate -> Key
keyOf (_,k,_,_) = k
epochOf :: Candidate -> Int
epochOf (e,_,_,_) = e
row :: [String] -> String
row = intercalate "\t"
loop :: [Key] -> Int -> [Key] -> [[Candidate]] -> ([String],[String])
loop _ _ _ [] = ([],[])
loop allowed budget old (cs:rest) =
 let ep=epochOf (head cs); es=filter (\(_,k,c,_)->k `elem` allowed && k `notElem` old && c<=budget) cs in
 if null es then let b=min 200000 (budget+10000); (ls,ss)=loop allowed b old rest in
   (row [show ep,"ABSTAIN",show budget,show b,"0","-"]:ls,ss)
 else let best@(_,k,c,_)=maximumBy (comparing (score old)) es; b=budget-c; (ls,ss)=loop allowed b (k:old) rest in
   (row [show ep,"SELECT",show budget,show b,show (length es),rat (score old best)]:ls,row [show ep,show (fst k),snd k]:ss)
main :: IO ()
main=do
 args<-getArgs
 case args of
  [plan,ref,led,sel]->do
   ps<-map parse . lines <$> readFile plan
   rs<-map parseRef . lines <$> readFile ref
   let (l,s)=loop rs 200000 [] (groupBy (\a b->epochOf a==epochOf b) ps)
   writeFile led (unlines l);writeFile sel (unlines s)
  _->die "usage: Reference PLAN REF LEDGER SELECTED"
