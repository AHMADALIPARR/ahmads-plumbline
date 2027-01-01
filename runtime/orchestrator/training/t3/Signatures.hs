-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where

import qualified EpisodicMemoryEngine as M
import Control.Monad (forM_, replicateM_)
import Data.Bits (testBit)
import Data.List (foldl', groupBy, intercalate, nub, sort)
import GHC.Clock (getMonotonicTimeNSec)
import System.Environment (getArgs)
import System.Exit (die)
import System.IO (hFlush, hPutStrLn, stderr, stdout)
import Text.Read (readMaybe)

split :: Char -> String -> [String]
split sep s = case break (==sep) s of
  (a,[]) -> [a]
  (a,_:rest) -> a:split sep rest

validId :: String -> Bool
validId s = length s==68 && take 4 s=="ctx-" &&
            all (`elem` "0123456789abcdef") (drop 4 s)

validateIds :: [String] -> IO ()
validateIds xs
  | length xs==256 && all validId xs && xs==sort (nub xs) = pure ()
  | otherwise = die "expected 256 unique, sorted opaque context IDs"

bits :: String -> IO M.State
bits s
  | length s==8 && all (`elem` "01") s =
      pure (map (\c -> if c=='0' then 0 else 1) s)
  | otherwise = die "invalid width-eight blind observation"

number :: String -> Int -> Int -> IO Int
number s lo hi = case readMaybe s of
  Just n | n>=lo && n<=hi && show n==s -> pure n
  _ -> die "invalid canonical integer"

type Context = (String,M.MemoryEngine)
type Step = M.State -> IO M.State
-- Each entry is the output state of the original native operator on
-- a complete five-cell ring, encoded as an index in [0,31].
type Table = (String,[Int])

readContexts :: FilePath -> IO [Context]
readContexts path = do
  observations <- map (split '\t') . lines <$> readFile path
  contexts <- mapM build (groupBy (\a b -> take 1 a==take 1 b) observations)
  validateIds (map fst contexts)
  pure contexts
  where
    build rows = case rows of
      [[name,x,y],[name2,a,b]] | name==name2 && validId name -> do
        st <- bits x; nx <- bits y; st2 <- bits a; nx2 <- bits b
        pure (name,M.ingestTrace (M.emptyEngine 8) [(0,st,nx),(1,st2,nx2)])
      _ -> die "invalid checkpoint seed rows"

predictStep :: M.MemoryEngine -> Step
predictStep engine st = do
  let p=M.predictState engine st
  if length (M.predProvenance p)==length st &&
     all (==M.SymbolicExact) (M.predProvenance p) &&
     length (M.predBits p)==length st
    then pure (M.predBits p) else die "ABSTAIN: unsupported transition"

states5 :: [M.State]
states5 = [[if testBit n k then 1 else 0 | k <- [4,3..0]] | n <- [0::Int ..31]]

encode :: M.State -> IO Int
encode st
  | length st==5 && all (`elem` [0,1]) st = pure (foldl' (\a b -> 2*a+b) 0 st)
  | otherwise = die "invalid five-cell native output"

mkTable :: (String,Step) -> IO Table
mkTable (name,step) = do
  outputs <- mapM (\s -> step s >>= encode) states5
  pure (name,outputs)

center :: Int -> Char
center x = if testBit x 2 then '1' else '0'

row :: [String] -> IO ()
row = putStrLn . intercalate "\t"

emit :: [(String,Step)] -> IO ()
emit operators = do
  -- Every native transition is evaluated, with exact provenance in
  -- predict mode. Reuse this complete finite-state table when forming
  -- compositions: an inner output is itself one of the 32 ring states.
  tables <- mapM mkTable operators
  forM_ tables $ \(name,t) -> row ["B",name,map center t]
  forM_ tables $ \(inner,t) ->
    forM_ tables $ \(outer,u) ->
      row ["C",inner,outer,map (center . (u !!)) t]

dispatch :: [String] -> IO ()
dispatch ["startup"] = pure ()
dispatch ["predict",checkpoint,idsPath] = do
  ids <- lines <$> readFile idsPath
  validateIds ids
  contexts <- readContexts checkpoint
  if map fst contexts/=ids then die "blind context identity mismatch"
    else emit [(name,predictStep engine) | (name,engine)<-contexts]
dispatch ["reference",orderPath] = do
  rows <- map (split '\t') . lines <$> readFile orderPath
  entries <- mapM parse rows
  validateIds (map fst entries)
  if sort (map snd entries)/=[0..255] then die "numeric rule domain mismatch"
    else emit [(name,pure . M.caStep r) | (name,r)<-entries]
  where
    parse [s,name] | validId name = do r <- number s 0 255; pure (name,r)
    parse _ = die "reference schema"
dispatch _ = die "usage: predict BLIND_FULL.tsv IDS.tsv | reference CONTEXT_ORDER.tsv"

main :: IO ()
main = getArgs >>= \args -> case args of
  "repeat":count:rest -> do
    n <- number count 1 100
    replicateM_ n $ do
      start <- getMonotonicTimeNSec
      dispatch rest
      hFlush stdout
      end <- getMonotonicTimeNSec
      hPutStrLn stderr (show (end-start))
  _ -> dispatch args
