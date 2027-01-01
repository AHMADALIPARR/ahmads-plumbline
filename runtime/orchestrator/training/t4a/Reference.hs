-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main (main) where

import Data.List (groupBy, sortOn, intercalate)
import Data.Function (on)
import System.Environment (getArgs)
import Control.Monad (unless)

data Term = Identity | Unary Int | Binary Int Int deriving (Eq, Ord, Show)
type Signature = String

validBits :: String -> Bool
validBits s = length s == 32 && all (`elem` "01") s

baseRow :: (Int, String) -> (Signature, Term)
baseRow (n,row) = case words row of
  [i,s] | show n == i && validBits s -> (s,Unary n)
  _ -> error "invalid base row"

compositionRow :: (Int, String) -> (Signature, Term)
compositionRow (n,row) = case words row of
  [a,b,s] | show x == a && show y == b && validBits s -> (s,Binary x y)
  _ -> error "invalid composition row"
  where (x,y) = n `divMod` 256

identitySig :: Signature
identitySig = concat (replicate 4 "00001111")

render :: (Term, Term, Signature) -> String
render (Binary a b,t,s) = intercalate "\t" ([show a,show b] ++ fields t ++ [s])
  where fields Identity = ["0","-","-"]
        fields (Unary i) = ["1",show i,"-"]
        fields (Binary i j) = ["2",show i,show j]
render _ = error "not a binary input"

-- Sort all expressions (including identity and unary operators) into
-- exact signature classes, then choose the least term by length and
-- numeric lexicographic operand order. No CA implementation appears here.
main :: IO ()
main = do
  args <- getArgs
  case args of
    [b,c] -> do
      br <- lines <$> readFile b
      cr <- lines <$> readFile c
      unless (length br == 256 && length cr == 65536) (error "incomplete catalog")
      let entries = (identitySig,Identity) : map baseRow (zip [0..] br) ++ map compositionRow (zip [0..] cr)
          classes = groupBy ((==) `on` fst) (sortOn id entries)
          solutions = concatMap (\g -> [(t,snd (head g),s) | (s,t@(Binary _ _)) <- g]) classes
      unless (length solutions == 65536) (error "incomplete solutions")
      mapM_ (putStrLn . render) (sortOn (\(t,_,_) -> t) solutions)
    _ -> error "usage: reference BASE.tsv COMPOSITIONS.tsv"
