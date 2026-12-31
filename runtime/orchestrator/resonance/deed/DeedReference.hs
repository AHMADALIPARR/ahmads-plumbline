-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main where
import Control.Monad (unless)
import Data.Word (Word32, Word64)
import Data.Char (intToDigit)
import DeedValidator
import Sha256 (readFileBytes)
import System.Environment (getArgs)
import System.Exit (ExitCode(..),exitWith)
import Text.Read (readMaybe)

split :: Char -> String -> [String]
split c s = case break (==c) s of
  (h,[]) -> [h]
  (h,_:t) -> h:split c t

actions :: String -> [String]
actions "-" = []
actions s = split ',' s

parse :: String -> Maybe (String,Deed,String,String,String)
parse line = case split '\t' line of
  [label,t,e,st,a,esc,allow,restrict,action,mode,expected] -> do
    tr <- readMaybe t :: Maybe Word32
    ex <- readMaybe e :: Maybe Word64
    pure (label,Deed a tr ex st esc (actions allow) (actions restrict),action,mode,expected)
  _ -> Nothing

alter :: String -> String
alter [] = []
alter (h:t) = intToDigit (if h == '0' then 1 else 0):t

record :: Policy -> String -> (String,Deed,String,String,String) -> IO ()
record p baseline (label,d,action,mode,expected) = do
  let digest = deedDigest d
      h = maybe (replicate 64 '0') id digest
  (seal,anchor) <- case mode of
    "valid" -> pure (h,Just h)
    "bad-seal" -> pure ('!':drop 1 h,Just h)
    "missing-seal" -> pure ("",Just h)
    "no-anchor" -> pure (h,Nothing)
    "wrong-anchor" -> pure (h,Just (alter h))
    "base-seal" -> pure (baseline,Just baseline)
    "base-anchor" -> pure (h,Just baseline)
    _ -> exitWith (ExitFailure 2)
  let result = map (\x -> if x then '1' else '0')
        [valid p d 100 seal anchor,issuer p d 100 seal anchor,authorize p d 100 seal anchor action]
  unless (result == expected) (exitWith (ExitFailure 5))
  putStrLn (label ++ "\t" ++ maybe "INVALID" id digest ++ "\t" ++ result)

main :: IO ()
main = do
  args <- getArgs
  case args of
    [file,fixture,anchor] -> do
      bytes <- readFileBytes file
      case parsePolicy bytes anchor of
        Nothing -> exitWith (ExitFailure 3)
        Just p -> do
          rows <- lines <$> readFile fixture
          case traverse parse rows of
            Just xs@(("baseline",d,_,_,_):_) -> case deedDigest d of
              Just h -> mapM_ (record p h) xs
              Nothing -> exitWith (ExitFailure 2)
            _ -> exitWith (ExitFailure 2)
    _ -> exitWith (ExitFailure 2)
