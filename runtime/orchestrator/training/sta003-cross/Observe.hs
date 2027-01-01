module Main where
import Data.List (groupBy,sort,sortOn)
import System.Environment (getArgs)
import Control.Monad (unless)
import Data.List (intercalate)
main :: IO ()
main = do
 [raw,features] <- getArgs
 timings <- map words . lines <$> readFile raw
 fs <- map words . lines <$> readFile features
 let obs = [(i,b++"-"++m,read r::Int,read t::Integer)|[i,b,m,r,t]<-timings]
     groups=groupBy (\a b -> groupKey a==groupKey b) (sortOn groupKey obs)
     groupKey (i,m,_,_)=(i,m)
     med g=let (i,m)=groupKey(head g) in (i,sort[t|(_,_,_,t)<-g]!!2,m)
     meds=map med groups
 unless (length timings==length obs && all (\g->sort [r|(_,_,r,_)<-g]==[1..5] && all (\(_,_,_,t)->t>0) g) groups) (error "invalid timing rows")
 mapM_ (\(i,f)->do
    let ms=[(t,m)|(j,t,m)<-meds,i==j]
    unless (length ms==6) (error "missing backend strategy")
    putStrLn(intercalate "\t" [i,f,snd(minimum ms)]))
    [(i,f)|[i,split,f]<-fs,split=="train"]
