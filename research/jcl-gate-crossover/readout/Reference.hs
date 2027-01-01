-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Independent exact PUEIR norm and rational interval ordering reference.
{-# OPTIONS_GHC -Werror #-}
module Main where
import Pueir.ExactAlgebra
import Data.List (groupBy, sortOn, intercalate, foldl')
import Data.Ratio (numerator, denominator, (%))
import Control.Monad (forM_)
import System.Environment (getArgs)

split :: Char -> String -> [String]
split c s=case break (==c) s of (x,[])->[x];(x,_:xs)->x:split c xs
rat :: String -> Rational
rat s=case split '/' s of [a]->read a % 1;[a,b]->read a % read b;_->error "rational"
render :: Rational -> String
render r=if denominator r==1 then show (numerator r) else show (numerator r)++"/"++show (denominator r)
type Entry=(String,Bool,Csqrt2)
type Row=(String,String,Entry)
parse :: String -> Row
parse s=case split '\t' s of
 [cid,mode,name,eligible,a,b,c,d]->(cid,mode,(name,eligible=="1",Csqrt2 (Qsqrt2 (rat a) (rat b)) (Qsqrt2 (rat c) (rat d))))
 _->error "bad fixture row"
-- Independently bracket sqrt 2 by rational bisection. Equality of its two
-- rational coefficients is exact; a nonzero algebraic value eventually has
-- a sign-separated interval. No floating-point approximation.
qOrder :: Qsqrt2 -> Ordering
qOrder (Qsqrt2 a b)
 | a==0 && b==0 = EQ
 | otherwise = go (1::Rational) 2 (2048::Int)
 where
 go l h fuel
  | fuel==0=error "reference interval bound"
  | min (a+b*l) (a+b*h)>0=GT
  | max (a+b*l) (a+b*h)<0=LT
  | otherwise=let m=(l+h)/2 in if m*m<2 then go m h (fuel-1) else go l m (fuel-1)
cmp :: Qsqrt2 -> Qsqrt2 -> Ordering
cmp x y=qOrder (qSub x y)
groupPaths :: [Entry] -> [Entry]
groupPaths=map combine . groupBy (\(n,_,_) (m,_,_)->n==m) . sortOn (\(n,_,_)->n)
 where combine []=error "empty group"
       combine ((n,e,z):xs)=if all (\(_,v,_)->v==e) xs then (n,e,foldl' cAdd z [x|(_,_,x)<-xs]) else error "eligibility mismatch"
result :: [Row] -> [String]
result []=error "empty case"
result rows@((cid,mode,_):_)=
 let es=[e|(_,_,e)<-rows]
     vs=if mode=="paths" then groupPaths es else es
     scores=sortOn fst [(n,cNormSq z)|(n,True,z)<-vs]
 in case scores of
  []->[cid,"ABSTAIN_NO_ELIGIBLE","","","","","UNADMITTED"]
  _ -> let top=foldl' (\best (_,score)->if cmp best score==LT then score else best) qZero scores
           maximal=[n|(n,q)<-scores,cmp q top==EQ]
           Qsqrt2 a b=top
       in if top==qZero then [cid,"ABSTAIN_ZERO","","","0","0","UNADMITTED"]
          else case maximal of
           [n]->[cid,"SELECT_UNIQUE",n,n,render a,render b,"UNADMITTED"]
           _->[cid,"ABSTAIN_TIE","",intercalate "," maximal,render a,render b,"UNADMITTED"]
circuitRows :: IO ()
circuitRows=do
 let start=[cOne,cZero]
     h=matVec2 hGate start
     hh=matVec2 hGate h
     hth=matVec2 hGate (matVec2 tGate h)
     zroute=matVec2 hGate (iterate (matVec2 tGate) h !! 4)
     inverse=matVec2 hGate (matVec2 tDagGate (matVec2 hGate hth))
     cnot=matVec4 cnotGate [cZero,cZero,cOne,cZero]
     vectors=[("CIRCUIT_H",h),("CIRCUIT_HH",hh),("CIRCUIT_HTH",hth),("CIRCUIT_PHASE_FLIP",zroute),("CIRCUIT_INVERSE",inverse),("CIRCUIT_CNOT",cnot)]
 if inverse/=start || hh/=start || zroute/=[cZero,cOne] then error "inverse or phase flip" else pure ()
 forM_ vectors $ \(name,vs)->do
  if foldl' qAdd qZero (map cNormSq vs)/=qOne then error "norm" else pure ()
  forM_ (zip [0::Int ..] vs) $ \(ix,Csqrt2 (Qsqrt2 a b) (Qsqrt2 c d))->
   putStrLn (intercalate "\t" [name,"vector","Path_"++show ix,"1",render a,render b,render c,render d])
main :: IO ()
main=do
 args<-getArgs
 case args of
  ["circuit-fixtures"]->circuitRows
  [file]->do
   rs<-map parse . lines <$> readFile file
   forM_ (groupBy (\(x,_,_) (y,_,_)->x==y) rs) (putStrLn . intercalate "\t" . result)
  _->error "usage: reference FIXTURES"
