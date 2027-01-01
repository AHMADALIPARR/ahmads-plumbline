-- SPDX-License-Identifier: AGPL-3.0-only
-- Read-only canonical interface to the independently checked upstream-derived
-- diagnostic mathematics. No private CAS runtime or authority entry point.
module LevyCas where
import qualified Main as R
import Pueir.SExpr
import Data.Ratio (numerator,denominator)
import System.Exit (die)
import Control.Monad (unless)

rat :: SExpr -> Either String Rational
rat (SInt n)=rat(SRat(fromInteger n))
rat (SRat r)
  | abs(numerator r)<=2^(40::Int) && denominator r<=2^(32::Int) = Right r
rat _=Left "bounded exact rational required"
vec :: SExpr -> Either String [Rational]
vec (SList (SSym "list":xs))
  | not(null xs) && length xs<=64 = traverse rat xs
vec _=Left "nonempty list of at most 64 exact values required"
form :: String -> [SExpr] -> SExpr
form name xs=SList(SSym name:xs)
run :: SExpr -> Either String SExpr
run (SList [SSym "levy-path-1-64", ds, ls])=do
  d<-vec ds;l<-vec ls
  unless(length d==length l)(Left "increment/filter shape mismatch")
  case R.records [d] [l] of
    [w:q:s:s2:m2:m4:pre] -> pure(form "levy-result"
       [form "terminal" [SRat w],form "quadratic-variation" [SRat q],
        form "martingale-transform" [SRat s],form "left-endpoint-sum" [SRat s2],
        form "second-moment" [SRat m2],form "fourth-moment" [SRat m4],
        form "prefix" (map SRat pre),form "authority" [SSym "UNADMITTED"]])
    _ -> Left "path result shape mismatch"
run _=Left "unsupported symbolic head"
main :: IO ()
main=do
  s<-getContents
  unless(length s<=32768)(die "request too large")
  case parseSExpr s >>= run of
    Left e -> die e
    Right e -> putStrLn(printSExpr e)
