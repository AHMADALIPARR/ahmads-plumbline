-- SOVEREIGN LEVIATHAN NODE LICENSE
-- License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
{-# OPTIONS_GHC -Wall -Werror #-}
module Main where

import Data.Ratio ((%), denominator, numerator)
import Data.List (intercalate)
import Data.Complex (Complex((:+)))
import qualified Numerical as N
import qualified DexValue as Native
import qualified Pueir3.Dex as Historical
import qualified Pueir.Elab as Elab
import Pueir.Types (TExpr(..))
import Quipper.Gates (Gate(..),GateType(..))
import Semantics (applyCircuit,basisState)
import Liquid.GameOfLifeBinder (dexStepFlat)
import System.Environment (getArgs)
import System.Exit (die)

floating32, floating64 :: N.Mode
floating32 = N.Floating N.Binary32 (1%1000000) (1%1000000)
floating64 = N.Floating N.Binary64 (1%1000000) (1%1000000)

checks :: [(String,Bool,Bool)]
checks =
  [ ("legacy-inclusive-boundary", Historical.valuesMatch (Historical.DexNum 0) (Historical.DexNum 1e-6) 1e-6, True)
  , ("legacy-exclusive-boundary", Native.numApproxEq [0] [1e-6], False)
  , ("inclusive-binary-exact-boundary", N.equivalent (N.Floating N.Binary64 (1%8) 0) "0" "0.125", True)
  , ("strictly-outside-boundary", N.equivalent (N.Floating N.Binary64 (1%8) 0) "0" "0.12500000000000003", False)
  , ("relative-large", N.equivalent (N.Floating N.Binary64 0 (1%100)) "100" "101", True)
  , ("relative-large-fail", N.equivalent (N.Floating N.Binary64 0 (1%100)) "100" "103", False)
  , ("symmetric-scale", N.equivalent (N.Floating N.Binary64 0 (1%100)) "101" "100", True)
  , ("NaN-rejected", N.finiteEqual 1 1 (0/0) (0/0), False)
  , ("infinity-rejected", N.finiteEqual 1 1 (1/0) (1/0), False)
  , ("opposite-infinity-rejected", N.finiteEqual 1 1 (1/0) (-1/0), False)
  , ("nonfinite-token", N.equivalent floating32 "NaN" "NaN", False)
  , ("negative-tolerance", N.equivalent (N.Floating N.Binary64 (-1) 0) "0" "0", False)
  , ("negative-relative-tolerance", N.equivalent (N.Floating N.Binary64 0 (-1)) "0" "0", False)
  , ("binary32-overflow", N.equivalent floating32 "1e100" "1e100", False)
  , ("binary64-overflow", N.equivalent floating64 "1e309" "1e309", False)
  , ("binary32-underflow", N.equivalent floating32 "1e-50" "1e-50", False)
  , ("signed-zero", N.equivalent floating32 "0" "-0.0", True)
  , ("precision32-rounding", N.equivalent (N.Floating N.Binary32 0 0) "16777217" "16777217", False)
  , ("precision64", N.equivalent (N.Floating N.Binary64 0 0) "16777217" "16777217", True)
  , ("integer-exact-large", N.equivalent N.ExactInteger "9007199254740993" "9007199254740993", True)
  , ("integer-no-double-rounding", N.equivalent N.ExactInteger "9007199254740992" "9007199254740993", False)
  , ("integer-no-fractional-rounding", N.equivalent N.ExactInteger "19" "19.00000000000000001", False)
  , ("integer-trailing-dot", N.equivalent N.ExactInteger "[19,22]" "[19.,22.]", True)
  , ("integer-no-tolerance", N.equivalent N.ExactInteger "10" "10.000001", False)
  , ("bool-exact", N.equivalent N.ExactBool "(True,False)" "(True,False)", True)
  , ("bool-mismatch", N.equivalent N.ExactBool "(True,False)" "(False,False)", False)
  , ("shape-mismatch", N.equivalent N.ExactInteger "[[1,2]]" "[1,2]", False)
  , ("tuple-list-distinguished", N.equivalent N.ExactBool "(True,False)" "[True,False]", False)
  , ("ragged-array", N.equivalent N.ExactInteger "[[1,2],[3,4]]" "[[1,2],[3]]", False)
  , ("trailing-garbage", N.equivalent N.ExactInteger "[1,2]" "[1,2] extra", False)
  , ("trailing-comma", N.equivalent N.ExactInteger "[1,2]" "[1,2,]", False)
  , ("malformed-exponent", N.equivalent floating64 "1" "1e", False)
  , ("finite-overflow-safe-difference", N.finiteEqual 0 2 1.7e308 (-1.7e308), True)
  ]

render :: Historical.DexValue -> String
render (Historical.DexNum n) = show n
render (Historical.DexBool b) = show b
render (Historical.DexList v) = "[" ++ intercalate "," (map render v) ++ "]"
render (Historical.DexTuple v) = "(" ++ intercalate "," (map render v) ++ ")"

quadShape :: [Historical.DexValue] -> Maybe Historical.DexValue
quadShape xs | length xs==16 = nest 4 xs
  where nest :: Int -> [Historical.DexValue] -> Maybe Historical.DexValue
        nest 0 [v] = Just v
        nest n vs | n > 0 && even (length vs) =
          let (a,b)=splitAt (length vs `div` 2) vs
          in Historical.DexList <$> sequence [nest (n-1) a,nest (n-1) b]
        nest _ _ = Nothing
quadShape _ = Nothing

caseExpected :: Historical.DexCase -> IO (N.Mode,String)
caseExpected c = case Historical.dexName c of
  "rule30" -> pure (N.ExactBool,render (Historical.dexExpected c))
  "rule90" -> pure (N.ExactBool,render (Historical.dexExpected c))
  "compose" -> do
    x <- mapM (mapM exactLeaf) (Elab.matMul matrixA matrixB)
    pure (N.ExactInteger,render (Historical.DexList (map Historical.DexList x)))
  "kronecker" -> do
    xs <- mapM exactLeaf (concat (Elab.kronecker matrixA matrixB))
    case quadShape xs of
      Just v -> pure (N.ExactInteger,render v)
      _ -> die "bad independent tensor shape"
  "bell" -> case applyCircuit 2 [Gate 1 Hadamard [] [0] Nothing,Gate 2 CNOT [0] [1] Nothing] (basisState 2 0) of
    Right amps | all (\(_ :+ i) -> i==0) amps -> pure (floating32,show [r | r :+ _ <- amps])
    _ -> die "independent Bell-state calculation failed"
  "life" -> pure (N.ExactBool,show (map (==1) (dexStepFlat 3 [0,1,0,0,1,0,0,1,0])))
  _ -> die "unknown fixture"

matrixA, matrixB :: [[TExpr]]
matrixA = map (map TRat) [[1,2],[3,4]]
matrixB = map (map TRat) [[5,6],[7,8]]

exactLeaf :: TExpr -> IO Historical.DexValue
exactLeaf (TRat r) | denominator r==1 && abs (numerator r)<=16777216 = pure (Historical.DexNum (fromRational r))
exactLeaf _ = die "nonintegral or out-of-domain independent matrix result"

report :: (String,Bool,Bool) -> IO ()
report (name,actual,expected) =
  if actual == expected then putStrLn (intercalate "\t" [name,show actual,"PASS"])
  else die ("unexpected comparison: " ++ name ++ " actual=" ++ show actual)

replay :: FilePath -> String -> IO ()
replay dir mode = mapM_ run Historical.dexCases
  where
    run c = do
      let name=Historical.dexName c
      contents <- readFile (dir ++ "/" ++ name ++ ".out")
      (comparison,expected) <- caseExpected c
      case Native.dexResultLines contents of
        [observed] -> do
          let match=N.equivalent comparison expected observed
              wanted=name/="life"
          report (mode ++ ":" ++ name,match,wanted)
          if name=="life" then report (mode ++ ":identity-translation",N.equivalent N.ExactBool (render (Historical.dexExpected c)) observed,True) else pure ()
        _ -> die ("missing or ambiguous result line: " ++ name)

main :: IO ()
main = do
  args <- getArgs
  case args of
    ["controls"] -> mapM_ report checks
    ["archived",dir] -> replay dir "ARCHIVED"
    ["fresh",dir] -> replay dir "FRESH"
    _ -> die "usage: compare controls | archived DIR | fresh DIR"
