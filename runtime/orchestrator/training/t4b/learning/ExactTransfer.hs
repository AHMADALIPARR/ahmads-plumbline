-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where
import qualified Pueir.ExactAlgebra as E
import System.Environment (getArgs)
import System.Exit (die)
import Data.List (intercalate)

type Matrix = [[E.Csqrt2]]
mat :: String -> Either String Matrix
mat "I2" = Right E.identity2
mat "I4" = Right E.identity4
mat "H" = Right E.hGate
mat "Y" = Right E.yGate
mat "T" = Right E.tGate
mat "CX" = Right E.cnotGate
mat "A" = ints [[1,1],[0,1]]
mat "B" = ints [[2,0],[1,1]]
mat "D" = ints [[2,0],[0,3]]
mat "E" = ints [[5,0],[0,7]]
mat "F" = ints [[-3,0],[0,4]]
mat n = Left ("unknown matrix: " ++ n)
ints :: [[Integer]] -> Either String Matrix
ints = Right . map (map E.cFromInt)

productOf :: String -> String -> Either String Matrix
productOf x "-" = mat x
productOf x y = do
  a <- mat x
  b <- mat y
  case (length a, length b) of
    (2,2) -> Right (E.matMul2 a b)
    (4,4) -> Right (E.matMul4 a b)
    _ -> Left "matrix dimension mismatch"

tabs :: String -> [String]
tabs s = case break (=='\t') s of
  (a,[]) -> [a]
  (a,_:r) -> a : tabs r
eval :: [String] -> Either String String
eval [ident,domain,_,a,b,c,d] = do
  x <- productOf a b
  y <- productOf c d
  let different = [show i ++ ":" ++ show j | (i,(r,s)) <- zip ([0..]::[Int]) (zip x y), (j,(v,w)) <- zip ([0..]::[Int]) (zip r s), v /= w]
      answer = if x==y then "TRUE" else "FALSE"
      witness = if x==y then "-" else case different of
        k:_ -> k
        [] -> "DIMENSION"
  pure (intercalate "\t" [ident,domain,answer,witness])
eval _ = Left "invalid transfer task"

main :: IO ()
main = do
  args <- getArgs
  case args of
    [path] -> do
      input <- readFile path
      case traverse (eval . tabs) (lines input) of
        Left msg -> die msg
        Right rows -> mapM_ putStrLn rows
    _ -> die "usage: exact-transfer TASKS"
