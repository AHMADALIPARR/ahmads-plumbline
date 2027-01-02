-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main (main) where
import Control.Monad (unless)
import Data.List (intercalate, nub, sort)
import Text.Read (readMaybe)
import System.Environment (getArgs)

data Case = Case Int Int Int [Int] [Int] [Int] [(Int,Int)] [Int] [Int]
decode :: String -> Maybe Case
decode line = do
  values <- traverse readMaybe (words line)
  case values of
    ident:n:j:ne:s:rest | n>=2 && n<=8 && abs j<=8 && ne>=0 && ne<=28 && s==4*n -> do
      let (x,r1)=splitAt n rest
          (m,r2)=splitAt n r1
          (b,r3)=splitAt n r2
          (es,r4)=splitAt (2*ne) r3
          pairs []=[]
          pairs (a:k:more)=(a,k):pairs more
          pairs _=error "edge length"
          edges=pairs es
          (order,draws)=splitAt s r4
          validOrder=all (\i -> sort (take n (drop (i*n) order))==[0..n-1]) [0..3]
      if length rest/=3*n+2*ne+2*s || any ((>1).abs) x || any (\p -> p< -16 || p>32) m
        || any ((>16).abs) b || any (\(a,k)->a<0||a>=k||k>=n) edges
        || length (nub edges)/=ne || not validOrder || any (\u->u<0||u>5) draws
        then Nothing else Just (Case ident n j x m b edges order draws)
    _ -> Nothing
csv :: [Int] -> String
csv = intercalate "," . map show
set :: Int -> Int -> [Int] -> [Int]
set i t xs=take i xs++[t]++drop (i+1) xs

energy :: [Int] -> [Int] -> [(Int,Int)] -> Int -> [Int] -> Int
energy m b edges j x=sum (zipWith3 (\mi bi q -> (16-2*mi)*q*q-4*bi*q) m b x)
  -j*sum [(x!!a)*(x!!k)|(a,k)<-edges]

-- Independent reference evaluates the full global energy of all three
-- possible successor populations; it does not compute the local field.
run :: Case -> Int -> Int -> [String]
run (Case ident _ j initial m b edges order draws) lane mirror =
  let sg=1-2*mirror
      en=energy m (map (*sg) b) edges (if lane==2 then j else 0)
      go _ [] [] _=[]
      go t (i:is) (u0:us) x =
        let u=if mirror==1 then 5-u0 else u0
            opts=[(q,en (set i q x))|q<-[-1..1]]
            best=minimum (map snd opts)
            mins=[q|(q,e)<-opts,e==best]
            mask=sum [2^(q+1)|q<-mins]
            status=if length mins==1 then 1 else if lane==0 then 0 else 2
            y=if status==0 then x else set i (mins!!(u `mod` length mins)) x
            row=unwords (map show [ident,lane,mirror,t,i,u,mask,status,x!!i,y!!i,en x,en y]++[csv x,csv y])
        in if en y>en x then error "global energy increased" else row:go (t+1) is us y
      go _ _ _ _=error "schedule"
  in go 0 order draws (map (*sg) initial)

-- Separate exact witness only: simultaneous unique local minima evaluated
-- against the same initial state can increase the global energy.
syncWitness :: Case -> String
syncWitness (Case ident n j x m b edges _ _) =
  let en=energy m b edges j
      opts i=[(q,en(set i q x))|q<-[-1..1]]
      pick i=let os=opts i;best=minimum(map snd os) in case [q|(q,e)<-os,e==best] of
        [q]->q
        _->error "witness does not have unique local minimum"
      y=map pick [0..n-1]
  in if ident==1 && en y>en x then unwords [show ident,show(en x),show(en y),csv x,csv y] else error "witness failed"
main :: IO ()
main=do
  args<-getArgs
  content<-getContents
  cases<-maybe (fail "invalid plan") pure (traverse decode (lines content))
  unless (not(null cases)&&[i|Case i _ _ _ _ _ _ _ _<-cases]==[1..length cases]) (fail "case ids")
  case args of
    []->mapM_ putStrLn [r|c<-cases,lane<-[0..2],mirror<-[0..1],r<-run c lane mirror]
    ["sync-witness"]->putStrLn (syncWitness(head cases))
    _->fail "usage: reference [sync-witness]"
