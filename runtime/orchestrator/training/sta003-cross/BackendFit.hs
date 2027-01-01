module Main where
import qualified EpisodicMemoryEngine as E
import Data.Char(digitToInt)
import Data.List(foldl',intercalate)
import Control.Exception(evaluate)
import GHC.Clock(getMonotonicTimeNSec)
import System.Environment(getArgs)

methods :: [String]
methods = ["fortran-direct","fortran-folded","jvm-direct","jvm-folded","dex-direct","dex-folded"]
key :: String -> [Int]
key s = [fromEnum (s==m) | m<-methods]++replicate 14 0
feature :: String -> [Int]
feature s | length s==20 && all (`elem` "01") s = map digitToInt s
          | otherwise = error "invalid feature"
loadMemory :: [String] -> E.MemoryEngine
loadMemory = foldl' step (E.emptyEngine 20) . zip [0..]
  where step mem (i,l) = case words l of
          [_,f,m] | m `elem` methods -> E.ingestEpisode mem i (feature f) (key m)
          _ -> error "invalid observation"
choose :: E.MemoryEngine -> String -> String
choose mem f = case [m|r<-E.recallTopK mem (E.memNextId mem) (feature f),
                              m<-methods,E.epNext(E.recEpisode r)==key m] of
  (m:_) -> m
  [] -> "fortran-direct" -- exact original polynomial reference, not fastest claim
main :: IO ()
main = do
  [train,hold] <- getArgs
  mem <- loadMemory . lines <$> readFile train
  _ <- evaluate $! length(show mem)
  rows <- lines <$> readFile hold
  mapM_ (\l -> case words l of
    [idn,f] -> do
      a<-getMonotonicTimeNSec
      let m=choose mem f
      _<-evaluate $! length m
      b<-getMonotonicTimeNSec
      putStrLn(intercalate "\t" [idn,f,m,show(b-a)])
    _ -> error "invalid query") rows
