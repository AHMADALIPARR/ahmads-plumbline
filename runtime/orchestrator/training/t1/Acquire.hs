-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where

import qualified EpisodicMemoryEngine as M
import Data.List (groupBy, intercalate)
import GHC.Clock (getMonotonicTimeNSec)
import Control.Monad (replicateM_, forM_)
import System.Environment (getArgs)
import System.Exit (die)
import System.IO (hFlush, stdout, stderr, hPutStrLn)

split :: String -> [String]
split s = case break (=='\t') s of
  (a,[]) -> [a]
  (a,_:rest) -> a:split rest

bits :: String -> M.State
bits = map (\c -> if c=='0' then 0 else 1)

valid :: String -> Bool
valid s = not (null s) && all (`elem` "01") s

render :: M.State -> String
render = concatMap show

row :: [String] -> IO ()
row = putStrLn . intercalate "\t"

type Context = (String,M.MemoryEngine)

readContexts :: FilePath -> IO [Context]
readContexts path = do
  rows <- map split . lines <$> readFile path
  if not (all good rows) then die "invalid blind observation" else
    mapM build (groupBy (\a b -> head a == head b) rows)
  where
    good [name,x,y] = take 4 name == "ctx-" && length x == 8 && length y == 8 && valid x && valid y
    good _ = False
    build records = do
      let name = head (head records)
          obs = [(i,bits x,bits y) | (i,[_,x,y]) <- zip [0..] records]
      pure (name,M.ingestTrace (M.emptyEngine 8) obs)

prov :: M.Provenance -> Char
prov M.SymbolicExact = 'X'
prov M.EpisodeReplay = 'E'
prov M.NeuroHebbian = 'H'
prov M.PriorZero = 'Z'

masked :: M.StepPrediction -> String
masked p = concat [if k == M.SymbolicExact then show b else "?" | (b,k)<-zip (M.predBits p) (M.predProvenance p)]

predict :: Context -> [String] -> IO ()
predict (name,engine) [ident,seed,ticks] = go 0 (read ticks :: Int) (bits seed)
  where
    go t n state
      | t >= n = pure ()
      | otherwise = do
          let p = M.predictState engine state
              m = masked p
          row ["P",name,ident,show t,render state,m,map prov (M.predProvenance p)]
          if '?' `elem` m then pure () else go (t+1) n (M.predBits p)
predict _ _ = die "query schema"

local :: Context -> IO ()
local (name,engine) =
  forM_ (zip [0::Int ..] [[a,b,c] | a<-[0,1], b<-[0,1], c<-[0,1]]) $ \(k,st) -> do
    let p=M.predictState engine st
    row ["L",name,show k,[masked p !! 1], [prov (M.predProvenance p !! 1)]]

acquire :: Context -> IO ()
acquire (name,engine) = row ["A",name,maybe "ABSTAIN" show (M.induceRule engine),show (length (M.ruleConflicts engine))]

control :: String -> Context -> IO ()
control label ctx@(name,engine) = do
  acquire ctx
  forM_ ["00010111","00000000","000000000"] $ \st -> do
    let p=M.predictState engine (bits st)
    row ["C",label,name,st,render (M.predBits p),masked p,map prov (M.predProvenance p)]

dispatch :: [String] -> IO ()
dispatch ["startup"] = pure ()
dispatch ["generate",path] = do
  ls <- map split . lines <$> readFile path
  forM_ ls $ \r -> case r of
    [rule,st,n] -> forM_ (M.caTrace (read rule) (read n) (bits st)) $ \(_,x,y) -> row [rule,render x,render y]
    _ -> die "generator plan schema"
dispatch ["predict",path,queries] = do
  contexts <- readContexts path
  q <- map split . lines <$> readFile queries
  forM_ contexts $ \c -> mapM_ (predict c) q
dispatch ["local",path] = readContexts path >>= mapM_ local
dispatch ["induce",path] = readContexts path >>= mapM_ acquire
dispatch ["control",label,path] = readContexts path >>= mapM_ (control label)
dispatch _ = die "invalid T1 adapter mode"

main :: IO ()
main = getArgs >>= \args -> case args of
  "repeat":count:rest -> replicateM_ (read count) $ do
    start <- getMonotonicTimeNSec
    dispatch rest
    hFlush stdout
    end <- getMonotonicTimeNSec
    hPutStrLn stderr (show (end-start))
  _ -> dispatch args
