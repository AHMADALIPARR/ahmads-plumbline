-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Bounded dispatch/translation only; PUEIR and external Z3 perform evaluation.
{-# OPTIONS_GHC -Werror #-}
module ParrSymbolic where
import qualified Main as V
import Pueir.SExpr
import Data.List (nub)
import Data.Ratio (numerator, denominator)
import System.Environment (getArgs)
import Control.Monad (unless)
import System.Exit (die)

type Checked = Either String
bounded :: Integer -> Bool
bounded x = abs x <= 1000000
integer :: Integer -> String
integer n | n < 0 = "(- " ++ show (abs n) ++ ")"
integer n = show n
term :: [String] -> Int -> SExpr -> Checked String
term _ depth _ | depth > 12 = Left "depth"
term _ _ (SInt n) | bounded n = Right (integer n)
term _ _ (SRat r) | bounded (numerator r) && bounded (denominator r) =
  Right ("(/ " ++ integer (numerator r) ++ " " ++ integer (denominator r) ++ ")")
term vs _ (SSym s) | s `elem` vs = Right s
term vs d (SList [SSym "pow",a,SInt n]) | n>=0 && n<=8 = do
  t <- term vs (d+1) a
  let expr = if n==0 then "1" else if n==1 then t else "(* " ++ unwords (replicate (fromInteger n) t) ++ ")"
  unless (length expr<=8192) (Left "expansion bound")
  pure expr
term vs d (SList [SSym op,a,b]) | op `elem` ["+","sub","*"] = do
  p <- term vs (d+1) a;q <- term vs (d+1) b
  let expr = "(" ++ (if op=="sub" then "-" else op) ++ " " ++ p ++ " " ++ q ++ ")"
  unless (length expr<=8192) (Left "expansion bound")
  pure expr
term _ _ _ = Left "unsupported term"
vars :: SExpr -> Checked [String]
vars (SList (SSym "vars":ss)) = do
  xs <- mapM name ss
  unless (not (null xs) && length xs<=3 && nub xs==xs) (Left "variable list")
  pure xs
  where name (SSym s) | s `elem` ["x","y","z"] = Right s
        name _ = Left "variable"
vars _ = Left "variables"
relation :: [String] -> SExpr -> Checked String
relation vs (SList [SSym op,a,b]) | op `elem` ["eq","lt","le","gt","ge"] = do
  p<-term vs 0 a;q<-term vs 0 b
  let name=case op of "eq"->"=";"lt"->"<";"le"->"<=";"gt"->">";_->">="
  pure ("("++name++" "++p++" "++q++")")
relation _ _=Left "unsupported relation"
query :: SExpr -> Checked (String,String)
query (SList [SSym "identity",v,a,b])=do
  xs<-vars v;p<-term xs 0 a;q<-term xs 0 b
  pure ("IDENTITY",smt xs ["(not (= "++p++" "++q++"))"])
query (SList (SSym "feasible":v:rs))=do
  xs<-vars v
  unless (not(null rs)&&length rs<=16) (Left "constraint count")
  cs<-mapM (relation xs) rs
  pure ("FEASIBILITY",smt xs cs)
query _=Left "unsupported query"
smt :: [String] -> [String] -> String
smt xs cs=unlines (["(set-logic QF_NRA)"]++map (\x->"(declare-const "++x++" Real)") xs++map (\c->"(assert "++c++")") cs++["(check-sat)"])

main :: IO ()
main=do
  args<-getArgs
  input<-getContents
  let limited=take 4097 input
      parsed=if length limited > 4096 then Left "input bound" else parseSExpr (V.surfaceText limited)
  case args of
    ["pueir"]->putStrLn (either (const "UNKNOWN") id (parsed >>= V.classify)++"\tUNADMITTED")
    ["smt"]->case parsed >>= query of
      Left _->putStrLn "UNKNOWN"
      Right (k,s)->putStrLn k>>putStr s
    _->die "usage: ParrSymbolic pueir|smt"
