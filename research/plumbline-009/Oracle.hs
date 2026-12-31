-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where
import Control.Monad (forM_, unless)
import Data.Ratio (numerator, denominator)
import OmegaField (FieldElem, fieldElem, fieldDiv)
import OmegaPoly (Poly, polyZero, polyFromCoeffs, polyToCoeffs, polyAdd, polyMul, polyDerivative)
import Pueir.SExpr (SExpr(..), parseSExpr, printSExpr)
import Pueir.Elab (elaborate, eval, ratOf)
import System.Environment (getArgs)
import System.Exit (die)

data Case = Norm [Rational] | Diff [Rational] | Plus [Rational] [Rational]
          | Times [Rational] [Rational] | Compose [Rational] [Rational]

cases :: [Case]
cases = concat
  [ [Norm (p ++ [0,0]), Diff p] ++ concat [[Plus p q, Times p q, Compose p q] | q <- qs]
  | a <- cs, b <- cs, c <- cs, let p = [a,b,c] ]
  where cs = [-2,0,3/2]; qs = [[-1,0,1],[1/2,2],[0,1]]

form :: String -> [SExpr] -> SExpr
form h xs = SList (SSym h:xs)
v :: SExpr
v = SSym "x"
poly :: [Rational] -> SExpr
poly cs = form "poly" (v:map SRat cs)
query :: Case -> String
query = printSExpr . form "eval" . (:[]) . body
  where body (Norm p) = form "normalize" [poly p,v]
        body (Diff p) = form "differentiate" [poly p,v]
        body (Plus p q) = form "normalize" [form "add" [poly p,poly q],v]
        body (Times p q) = form "normalize" [form "mul" [poly p,poly q],v]
        body (Compose p q) = form "composepoly" [poly p,v,poly q]

field :: Rational -> Either String FieldElem
field r = maybe (Left "denominator not invertible") Right
                (fieldDiv (fieldElem (numerator r)) (fieldElem (denominator r)))
fp :: [Rational] -> Either String Poly
fp = fmap polyFromCoeffs . traverse field
modExpected :: Case -> Either String Poly
modExpected (Norm p) = fp p
modExpected (Diff p) = polyDerivative <$> fp p
modExpected (Plus p q) = polyAdd <$> fp p <*> fp q
modExpected (Times p q) = polyMul <$> fp p <*> fp q
modExpected (Compose p q) = do
  a <- traverse field p
  b <- fp q
  pure (foldr (\c acc -> polyAdd (polyFromCoeffs [c]) (polyMul b acc)) polyZero a)

scalar :: SExpr -> Either String Rational
scalar e = elaborate e >>= eval [] 128 >>= ratOf
bin :: String -> SExpr -> SExpr -> SExpr
bin h a b = form h [a,b]
sumTerms :: [SExpr] -> SExpr
sumTerms = foldr (bin "+") (SInt 0)
powerAt :: Rational -> Int -> SExpr
powerAt t n = foldr (bin "*") (SInt 1) (replicate n (SRat t))
at :: [Rational] -> Rational -> SExpr
at p t = sumTerms [bin "*" (SRat c) (powerAt t i) | (i,c) <- zip [0..] p]
expected :: Case -> Rational -> Either String Rational
expected (Norm p) t = scalar (at p t)
expected (Diff p) t = scalar (sumTerms
  [bin "*" (bin "*" (SInt (toInteger i)) (SRat c)) (powerAt t (i-1))
  | (i,c) <- zip [1..] (drop 1 p)])
expected (Plus p q) t = scalar (bin "+" (at p t) (at q t))
expected (Times p q) t = scalar (bin "*" (at p t) (at q t))
expected (Compose p q) t = scalar (at q t) >>= scalar . at p
degreeBound :: Case -> Int
degreeBound (Norm p) = length p - 1
degreeBound (Diff p) = max 0 (length p - 2)
degreeBound (Plus p q) = max (length p) (length q) - 1
degreeBound (Times p q) = length p + length q - 2
degreeBound (Compose p q) = (length p - 1) * (length q - 1)

number :: SExpr -> Either String Rational
number (SInt n) = Right (fromInteger n)
number (SRat r) = Right r
number _ = Left "not exact coefficient"
parseRecord :: Case -> String -> Either String [Rational]
parseRecord c line = case break (=='\t') line of
  (q,'\t':'v':'a':'l':'u':'e':' ':r) | q == query c -> do
    actual <- parseSExpr r
    case actual of
      SList (SSym "poly":SSym "x":xs) -> do
        coeffs <- traverse number xs
        unless (null coeffs || last coeffs /= 0) (Left "noncanonical trailing zero")
        unless (length coeffs <= degreeBound c + 1) (Left "degree exceeded")
        pure coeffs
      _ -> Left "not canonical poly"
  _ -> Left "record mismatch"
check :: Case -> String -> Either String ()
check c line = do
  cs <- parseRecord c line
  recovered <- fp cs
  predicted <- modExpected c
  unless (polyToCoeffs recovered == polyToCoeffs predicted) (Left "OmegaPoly discrepancy")
  -- Distinct rational points exceeding every permitted degree bound.
  forM_ [-2,-1,0,1,2] $ \t -> do
    actual <- scalar (at cs t)
    want <- expected c t
    unless (actual == want) (Left "PUEIR exact evaluation discrepancy")
main :: IO ()
main = do
  args <- getArgs
  case args of
    ["generate"] -> mapM_ (putStrLn . query) cases
    ["check",file] -> do
      rows <- lines <$> readFile file
      unless (length rows == length cases) (die "case count")
      forM_ (zip3 ([1..] :: [Int]) cases rows) $ \(i,c,row) ->
        either (die . (("record " ++ show i ++ ": ") ++)) pure (check c row)
      putStrLn ("OMEGA_POLY_RECORDS=" ++ show (length cases))
      putStrLn ("PUEIR_EXACT_POINT_CHECKS=" ++ show (5 * length cases))
    _ -> die "usage: oracle generate | check FILE"
