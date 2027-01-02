-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main where
import qualified LifeGrammar as L
import Control.Monad (forM_,unless)
import Data.List (intercalate)
import System.Environment (getArgs)
import System.IO (withFile,IOMode(WriteMode),hPutStrLn)
import Text.Read (readMaybe)
type Code = Int
digits :: Int -> Int -> Int -> [Int]
digits base n v = reverse (take n (iterate (`div` base) v >>= (\x->[x `mod` base])))
bits :: Int -> Int -> [Int]
bits n v = map (\x->2*x-1) (digits 2 n v) ++ replicate (9-n) 0
compile :: Int -> [Int] -> L.Expr
compile _ [x] = L.Lit (2*x-1)
compile i xs | length xs>1 && even (length xs) =
 let (a,b)=splitAt (length xs `div` 2) xs in L.mkT (L.Var i) (compile (i+1) a) (compile (i+1) b)
compile _ _=error "non-power-of-two table"
binary :: Int -> [L.Expr]
binary r=[compile 0 [r `div` 2^i `mod` 2|i<-[0..7::Int]]]
table :: (Int->Int->Int->Int) -> [L.Expr]
table f =
 let vals=[case digits 4 3 i of [a,b,c] | maximum [a,b,c]<3 -> Just(f a b c);_ -> Nothing|i<-[0..63]]
     valid=map (maybe 0 (const 1)) vals
     hi=map (maybe 0 (`div` 2)) vals
     lo=map (maybe 0 (`mod` 2)) vals
 in map (compile 0) [valid,hi,lo]
totalistic :: Int -> [L.Expr]
totalistic r=table (\a b c->r `div` 3^(a+b+c) `mod` 3)
readT :: [L.Expr] -> Code -> Maybe Code
readT [v,h,l] i
 | i>=0 && i<64 = case L.eval (bits 6 i) v of
  -1 -> Nothing
  1 -> let q=(L.eval (bits 6 i) h+1)+(L.eval (bits 6 i) l+1)`div`2 in if q<3 && q>=0 then Just q else error "illegal output"
  _ -> error "non-Boolean validity"
readT _ _=error "invalid encoded frame"
outputs :: Char -> [L.Expr] -> String
outputs 'B' [e]=concatMap (show . (`div` 2) . (+1) . (\i->L.eval (bits 3 i) e)) [0..7]
outputs 'T' es=concatMap (maybe "x" show . readT es) [0..63]
outputs _ _=error "invalid family"
programs :: [(Char,Int,[L.Expr])]
programs=[('B',r,binary r)|r<-[0..255]]++[('T',r,totalistic r)|r<-[0..2186]]
renderRow :: (Char,Int,[L.Expr]) -> String
renderRow (f,r,es)=intercalate "\t" ([ [f],show r]++map L.render es)
resultRow :: (Char,Int,[L.Expr]) -> String
resultRow (f,r,es)=intercalate "\t" [[f],show r,outputs f es]
decodeRow :: String -> Maybe (Char,Int,[L.Expr])
decodeRow s=case split s of
 ([f]:rs:xs)->do
  r<-readMaybe rs;es<-traverse L.parseCanonical xs
  let row=(f,r,es)
  if renderRow row==s && ((f=='B' && r>=0 && r<256 && es==binary r)||(f=='T' && r>=0 && r<2187 && es==totalistic r)) then Just row else Nothing
 _->Nothing
 where split []=[""];split (c:cs)|c=='\t'="":split cs|otherwise=case split cs of y:ys->(c:y):ys;[]->error "split"
fixture :: Int -> Int -> Int -> Int -> Int
fixture 0 a _ c=(a+c)`mod`3
fixture 1 a b c=(a+b+c)`mod`3
fixture 2 a b c=(2*a+b+c)`mod`3
fixture 3 a b c=[0,1,2,1,0,2,1]!!(a+b+c)
fixture _ _ _ _=error "unknown fixture"
paired :: [String]
paired=[intercalate "\t" (map show [f,p,c]++map (concatMap show) [n,back])|
 f<-[0..3],let es=table (fixture f),p<-[0..26],c<-[0..26],
 let ps=digits 3 3 p;cs=digits 3 3 c
     vs=[maybe (error "valid trit rejected") id (readT es (16*(cs!!((i+2)`mod`3))+4*(cs!!i)+cs!!((i+1)`mod`3)))|i<-[0..2]]
     n=zipWith (\v old->(v-old)`mod`3) vs ps
     back=zipWith (\v new->(v-new)`mod`3) vs n,
 if ps==back then True else error "inverse failure"]
main :: IO ()
main=do
 args<-getArgs
 case args of
  [out]->do
    withFile (out++"/programs.h.tsv") WriteMode $ \h->forM_ programs (hPutStrLn h . renderRow)
    withFile (out++"/outputs.h.tsv") WriteMode $ \h->forM_ programs (hPutStrLn h . resultRow)
    writeFile (out++"/paired.h.tsv") (unlines paired)
  ["restore",p]->do
    src<-lines <$> readFile p
    rows<-maybe (fail "invalid canonical program") pure (traverse decodeRow src)
    unless (rows==programs) (fail "missing, altered or reordered programs")
    mapM_ (putStrLn.resultRow) rows
  _->fail "usage: cellular-h OUT | restore PROGRAMS"
