-- SPDX-License-Identifier: AGPL-3.0-only OR LicenseRef-SnapKitty-Opaque-1.0
-- Read-only adapter to the checked finite information reference.
module Main where
import qualified InformationReference as R
import Pueir.SExpr
import Data.Ratio (numerator, denominator)
import Control.Monad (unless)
import System.Exit (die)

rat :: SExpr -> Either String Rational
rat (SInt n)=rat (SRat (fromInteger n))
rat (SRat r)
  | abs (numerator r) <= 2^(64::Int) && denominator r <= 2^(64::Int) = Right r
rat _=Left "bounded rational required"

int :: SExpr -> Either String Integer
int (SInt n) | abs n <= 2^(64::Int) = Right n
int _=Left "bounded integer required"

vec :: (SExpr -> Either String a) -> SExpr -> Either String [a]
vec f (SList (SSym "list":xs)) | not (null xs) && length xs <= 256 = traverse f xs
vec _ _=Left "nonempty bounded list required"

pair :: SExpr -> Either String (Integer,Integer)
pair (SList [SSym "list",a,b])=(,) <$> int a <*> int b
pair _=Left "pair required"

form :: String -> [SExpr] -> SExpr
form name xs=SList (SSym name:xs)

exact :: [SExpr] -> SExpr
exact xs=form "information-result" (form "arithmetic" [SSym "EXACT"]:xs++[form "authority" [SSym "UNADMITTED"]])

numerical :: Double -> SExpr
numerical x=form "information-result" [form "arithmetic" [SSym "APPROXIMATE_BINARY64"],form "bits" [SStr (show x)],form "authority" [SSym "UNADMITTED"]]

run :: SExpr -> Either String SExpr
run (SList [SSym "scalar-projection-parity", n, xs])=do
  a<-int n; t<-vec int xs; (b,c,p)<-R.scalarProjectionParity a t
  pure (exact [form "before" [SInt b],form "after" [SInt c],form "preserved" [SBool p]])
run (SList [SSym "quadratic-ring-multiply", q,d,a,b])=do
  m<-int q;k<-int d;x<-pair a;y<-pair b
  (u,v)<-R.quadraticMul m k x y
  pure (exact [form "residue" [SInt u,SInt v]])
run (SList [SSym "entropy-bits", xs])=numerical <$> (vec rat xs >>= R.entropyBits)
run (SList [SSym "kl-bits", xs,ys])=do
  a<-vec rat xs;b<-vec rat ys;numerical <$> R.klBits a b
run (SList [SSym "joint-mi-bits-2x2", xs])=numerical <$> (vec rat xs >>= R.jointMIBits2)
run _=Left "unsupported symbolic head"

main :: IO ()
main=do
  s<-getContents
  unless (length s<=32768) (die "request too large")
  case parseSExpr s >>= run of
    Left e -> die e
    Right x -> putStrLn (printSExpr x)
