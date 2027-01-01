-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Independent closed fixed-rule model, not a second graph rewrite engine.
module Main where
import Data.List (intercalate)
import Text.Read (readMaybe)
import System.Environment (getArgs)
import System.Exit (die)

split :: String -> [String]
split s = case break (=='\t') s of (a,[]) -> [a]; (a,_:b) -> a:split b
nat :: String -> Maybe Integer
nat s = do
  n <- readMaybe s
  if n >= 0 && n <= 999 && show n == s then Just n else Nothing
parse :: [[String]] -> Maybe (Integer,[(Integer,Integer)])
parse (["INITIAL",b]:rs) = do
  initial <- nat b
  ps <- traverse pair rs
  if length ps <= 8 && not (null ps) && map fst ps == [1..fromIntegral (length ps)]
    then Just (initial,ps) else Nothing
  where pair [a,b'] = (,) <$> nat a <*> nat b'
        pair _ = Nothing
parse _ = Nothing

rows :: Integer -> [(Integer,Integer)] -> [[Integer]]
rows start = go start 1 0 where
  go _ _ _ [] = []
  go balance vertices total ((tick,supply):rest) =
    let cost = if balance+supply >= 4 then 4 else 0
        grew = if cost==4 then 1 else 0
        nextBalance=balance+supply-cost
        nextVertices=vertices+grew
        nextTotal=total+cost
    in [tick,balance,supply,cost,nextBalance,nextVertices,nextVertices-1,1,vertices-1,grew,nextTotal]
        : go nextBalance nextVertices nextTotal rest
main :: IO ()
main = do
  args <- getArgs
  case args of
    [file] -> do
      raw <- readFile file
      case parse (map split (lines raw)) of
        Nothing -> die "invalid environment"
        Just (initial,ps) -> mapM_ (putStrLn . intercalate "\t" . map show) (rows initial ps)
    _ -> die "usage: reference ENVIRONMENT"
