-- SOVEREIGN LEVIATHAN NODE LICENSE
-- License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where

import Data.Char (isAscii, isAlphaNum, ord)
import Data.List (nub)
import OmegaNonRecursive (stageOK)
import OmegaSeal (encodeField)
import Sha256 (sha256Hex)
import System.Environment (getArgs)
import System.Exit (die)
import Text.Read (readMaybe)

data Episode = Episode String Bool Bool String

splitTabs :: String -> [String]
splitTabs s =
  case break (=='\t') s of
    (a, []) -> [a]
    (a, _:rest) -> a : splitTabs rest

bit :: String -> Maybe Bool
bit "0" = Just False
bit "1" = Just True
bit _ = Nothing

digits :: String -> Bool
digits s = not (null s) && all (\c -> c >= '0' && c <= '9') s

decimal :: String -> Maybe Integer
decimal s = do
  n <- readMaybe s
  if show n == s then Just n else Nothing

canonicalId :: String -> Maybe Integer
canonicalId s = do
  n <- decimal s
  if n > 0 && n <= 2147483647 then Just n else Nothing

probability :: String -> Bool
probability s =
  case break (=='/') s of
    (a, '/':b) | digits a && digits b ->
      case (decimal a, decimal b) of
        (Just n, Just d) -> d > 0 && n <= d
        _ -> False
    _ -> False

episode :: String -> Maybe Episode
episode row = case splitTabs row of
  [cid,t,p,v,a,m,k,n]
    | not (null cid) && all (\c -> isAscii c && (isAlphaNum c || c == '_')) cid
    , probability p -> do
      _ <- bit t
      vv <- bit v
      aa <- bit a
      _ <- decimal m
      _ <- decimal k
      nn <- decimal n
      if nn < 0 || nn > 32 then Nothing else Just (Episode cid vv aa (row ++ "\n"))
  _ -> Nothing

episodes :: String -> Maybe [Episode]
episodes s = case lines s of
  header:rows
    | not (null s) && last s == '\n'
    , header == "CASE\tTRUTH\tPOSTERIOR\tVERIFIED\tAUTHORIZED\tMODIFY_REWARD\tKEEP_REWARD\tAFFECTED_VERIFIED" -> do
      es <- traverse episode rows
      let names = [name | Episode name _ _ _ <- es]
      if length names == length (nub names) then Just es else Nothing
  _ -> Nothing

flag :: Bool -> String
flag True = "1"
flag False = "0"

wire :: Integer -> Integer -> Episode -> String
wire datumId epoch (Episode _ v a raw) =
  concatMap encodeField
    [ "PLUMBLINE-004A"
    , show datumId
    , show epoch
    , sha256Hex (map ord raw)
    , flag v
    , flag a
    , flag (stageOK True v a)
    ]

main :: IO ()
main = do
  args <- getArgs
  case args of
    [datumId, epoch, fixture, name, output] -> do
      s <- readFile fixture
      case (canonicalId datumId, canonicalId epoch, episodes s) of
        (Just d, Just e, Just es) ->
          case [x | x@(Episode cid _ _ _) <- es, cid == name] of
            [x] -> writeFile output (wire d e x)
            _ -> die "unknown fixture episode"
        _ -> die "invalid identity, epoch or fixture"
    _ -> die "usage: producer DATUM EPOCH FIXTURE CASE OUTPUT"
