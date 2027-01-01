-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main (main) where

import qualified EpisodicMemoryEngine as M
import Control.Monad (forM_, unless)
import Data.Bits (testBit)
import Data.List (intercalate, sort, nub)
import System.Environment (getArgs)

states :: Int -> [M.State]
states w = [[if testBit i k then 1 else 0 | k <- [w-1,w-2..0]] | i <- [0..2^w-1::Int]]

render :: M.State -> String
render = concatMap show

row :: [String] -> IO ()
row = putStrLn . intercalate "\t"

-- First return to a previously visited state gives the exact transient
-- and cycle length for this finite deterministic ring.
orbit :: M.Rule -> M.State -> (Int, Int, M.State)
orbit r initial = walk [] 0 initial
  where
    walk seen t s = case lookup s seen of
      Just k -> (k,t-k,s)
      Nothing | t < 2^(length initial) -> walk ((s,t):seen) (t+1) (M.caStep r s)
      Nothing -> error "finite orbit bound violated"

data Term = Identity | Unary Int | Binary Int Int

term :: [String] -> Term
term ["0","-","-"] = Identity
term ["1",a,"-"] = Unary (read a)
term ["2",a,b] = Binary (read a) (read b)
term _ = error "invalid reduced term"

evaluate :: Term -> M.State -> M.State
evaluate Identity = id
evaluate (Unary a) = M.caStep a
evaluate (Binary a b) = M.caStep a . M.caStep b

pairs :: [(Int,Int)]
pairs = sort . nub $ concat [[(a,a),(a,204),(204,a),(a,mod (73*a+19) 256)] | a <- [0..255]]

main :: IO ()
main = do
  args <- getArgs
  case args of
    [path] -> do
      rows <- map words . lines <$> readFile path
      unless (length rows==65536) (error "catalog size")
      forM_ [0..255] $ \r ->
        forM_ [1..5] $ \w ->
          forM_ (states w) $ \st -> do
            let (mu,lambda,entry) = orbit r st
            row ["O",show r,show w,render st,show mu,show lambda,render entry]
      forM_ pairs $ \(a,b) -> do
        let rec = rows !! (256*a+b)
        unless (take 2 rec == [show a,show b] && length rec == 6) (error "invalid catalog row")
        let reduced = term (take 3 (drop 2 rec))
        forM_ [1..5] $ \w ->
          forM_ (states w) $ \st -> do
            let result = evaluate (Binary a b) st
            unless (result == evaluate reduced st) (error "ring reduction mismatch")
            row ["R",show a,show b,show w,render st,render result]
    _ -> error "usage: periodicity REDUCTION.tsv"
