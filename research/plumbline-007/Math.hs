-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where
import Pueir.SExpr
import Pueir.Elab (elaborate, typeOf, eval)
import Pueir.Types (TExpr(..))
import Liquid.GameOfLifeBinder (dexStepFlat)
import System.Exit (die)
import System.Environment (getArgs)

serialise :: TExpr -> Either String SExpr
serialise (TInt n) = Right (SInt n)
serialise (TRat r) = Right (SRat r)
serialise (TVec xs) = SList . (SSym "vector":) <$> traverse serialise xs
serialise (TMat rows) = SList . (SSym "matrix":) <$> traverse (fmap SList . traverse serialise) rows
serialise _ = Left "unsupported result type"

math :: SExpr -> Either String SExpr
math (SList [SSym "life", SList (SSym "vector":xs)]) = do
  cells <- traverse bit xs
  if length cells /= 9 then Left "life shape" else
    Right (SList (SSym "vector" : map (SInt . toInteger) (dexStepFlat 3 cells)))
  where bit (SInt n) | n==0 || n==1 = Right (fromInteger n)
        bit _ = Left "life cell"
math ex@(SList [SSym op,a,b]) | op `elem` ["+","*","/"] =
  if numeric a && numeric b then elaborate ex >>= eval [] 32 >>= serialise
  else Left "numeric operands"
math (SList [SSym "compose",a,b]) = do
  aa <- matrix a
  bb <- matrix b
  let t = TCompose aa bb
  _ <- typeOf [] t
  eval [] 32 t >>= serialise
math _ = Left "unsupported operation"

numeric :: SExpr -> Bool
numeric (SInt _) = True
numeric (SRat _) = True
numeric _ = False

matrix :: SExpr -> Either String TExpr
matrix (SList (SSym "matrix":rows))
  | not (null rows) && length rows <= 4 = TMat <$> traverse oneRow rows
  where oneRow (SList xs) | not (null xs) && length xs <= 4 = traverse exact xs
        oneRow _ = Left "matrix row"
        exact (SInt n) = Right (TRat (fromInteger n))
        exact (SRat r) = Right (TRat r)
        exact _ = Left "matrix scalar"
matrix _ = Left "matrix form"

main :: IO ()
main = do
  args <- getArgs
  case args of
    [source] -> case parseSExpr source >>= math of
      Right y -> putStrLn (printSExpr y)
      _ -> die "REJECT"
    _ -> die "REJECT"
