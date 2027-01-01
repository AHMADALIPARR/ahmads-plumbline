-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where

import qualified EpisodicMemoryEngine as M
import Data.List (groupBy, intercalate)
import Control.Monad (forM_)
import System.Environment (getArgs)
import System.Exit (die)
import Text.Read (readMaybe)

split :: Char -> String -> [String]
split sep s = case break (==sep) s of
  (a,[]) -> [a]
  (a,_:rest) -> a:split sep rest

bits :: String -> IO M.State
bits s
  | null s || length s > 8192 || any (`notElem` "01") s = die "invalid binary state"
  | otherwise = pure (map (\c -> if c=='0' then 0 else 1) s)

render :: M.State -> String
render = concatMap show

row :: [String] -> IO ()
row = putStrLn . intercalate "\t"

number :: String -> Int -> Int -> IO Int
number s lo hi = case readMaybe s of
  Just n | n >= lo && n <= hi && show n == s -> pure n
  _ -> die "invalid number"

type Context = (String,M.MemoryEngine)

readContexts :: FilePath -> IO [Context]
readContexts path = do
  observations <- map (split '\t') . lines <$> readFile path
  contexts <- mapM build (groupBy (\a b -> take 1 a==take 1 b) observations)
  if length contexts/=256 then die "expected 256 checkpoint contexts" else pure contexts
  where
    build rows = case rows of
      [[name,x,y],[name2,a,b]] | name==name2 && length name==68 && take 4 name=="ctx-" -> do
        st <- bits x; nx <- bits y; st2 <- bits a; nx2 <- bits b
        if map length [st,nx,st2,nx2]/=[8,8,8,8] then die "invalid checkpoint width" else
          pure (name,M.ingestTrace (M.emptyEngine 8) [(0,st,nx),(1,st2,nx2)])
      _ -> die "invalid checkpoint seed rows"

lookupStep :: [Context] -> String -> IO (M.State -> IO M.State)
lookupStep contexts name = case lookup name contexts of
  Nothing -> die "unknown opaque context"
  Just engine -> pure (\st -> do
    let p=M.predictState engine st
    if all (==M.SymbolicExact) (M.predProvenance p) && length (M.predBits p)==length st
      then pure (M.predBits p) else die "ABSTAIN: unsupported transition")

referenceStep :: String -> IO (M.State -> IO M.State)
referenceStep s = do
  r <- number s 0 255
  pure (pure . M.caStep r)

runPlan :: (String -> IO (M.State -> IO M.State)) -> FilePath -> IO ()
runPlan resolve path = do
  plan <- map (split '\t') . lines <$> readFile path
  forM_ plan $ \entry -> case entry of
    [ident,seed,ticks,schedule] -> do
      st <- bits seed; n <- number ticks 1 256
      ops <- mapM resolve (split ',' schedule)
      if null ops || length ops>16 then die "invalid schedule" else evolve ident st 0 (take n (cycle ops))
    _ -> die "invalid query schema"
  where
    evolve _ _ _ [] = pure ()
    evolve ident st t (op:ops) = do
      nx <- op st
      row [ident,show (t::Int),render st,render nx]
      evolve ident nx (t+1) ops

main :: IO ()
main = getArgs >>= \args -> case args of
  ["predict",checkpoint,plan] -> readContexts checkpoint >>= \contexts -> runPlan (lookupStep contexts) plan
  ["reference",plan] -> runPlan referenceStep plan
  _ -> die "usage: predict BLIND_CHECKPOINT PLAN | reference NUMERIC_PLAN"
