-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where

import qualified EpisodicMemoryEngine as M
import Data.List (intercalate)
import System.Environment (getArgs)
import System.Exit (die)

splitTab :: String -> [String]
splitTab s = case break (=='\t') s of
  (a, []) -> [a]
  (a, _:b) -> a : splitTab b

bits :: String -> [Int]
bits = map (\c -> if c=='1' then 1 else 0)

render :: [Int] -> String
render = concatMap show

row :: [String] -> IO ()
row = putStrLn . intercalate "\t"

generate :: String -> IO ()
generate line = case splitTab line of
  [rule, seed, steps] ->
    mapM_ (\(_, initial, result) -> row [rule,render initial,render result])
      (M.caTrace (read rule) (read steps) (bits seed))
  _ -> die "invalid plan row (check.sh validates the complete plan first)"

binaryStates :: Int -> [[Int]]
binaryStates 0 = [[]]
binaryStates n = [b:xs | b <- [0,1], xs <- binaryStates (n-1)]

learn :: Bool -> [[String]] -> Int -> IO ()
learn inductionOnly rows rule = do
  let seed = bits "00010111"
      matching = [bits result | [r, "00010111", result] <- rows, r == show rule]
  observed <- case matching of
    [x] -> pure x
    _ -> die "missing or duplicate admitted induction seed"
  let engine = M.ingestEpisode (M.emptyEngine 8) 0 seed observed
  inferred <- case M.induceRule engine of
    Just r | null (M.ruleConflicts engine) -> pure r
    _ -> die "rule induction failed"
  if inductionOnly then row [show rule, show inferred]
    else mapM_ (predict engine inferred) (filter (/=seed) (binaryStates 8))
  where
    predict engine inferred state = do
      let p = M.predictState engine state
      if any (/=M.SymbolicExact) (M.predProvenance p)
        then die "unsupported held-out prediction"
        else row [show rule, render state, render (M.predBits p), show inferred, "SymbolicExact"]

main :: IO ()
main = getArgs >>= \args -> case args of
  ["generate",plan] -> readFile plan >>= mapM_ generate . lines
  [mode,training] | mode == "learn" || mode == "induce" -> do
    rows <- map splitTab . lines <$> readFile training
    if length rows /= 3 then die "exactly three training seeds required"
      else mapM_ (learn (mode == "induce") rows) [30,90,110]
  _ -> die "usage: generate PLAN | learn TRAIN.tsv | induce TRAIN.tsv"
