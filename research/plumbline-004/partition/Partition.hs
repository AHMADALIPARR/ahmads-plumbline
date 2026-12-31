-- SOVEREIGN LEVIATHAN NODE LICENSE
-- License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where

import Control.Monad (forM_)
import Data.List (intercalate)
import Liquid.GameOfLifeBinder (dexStepFlat)
import OmegaNonRecursive (stageOK, omegaRelease)
import System.Exit (die)

type Flags = (Bool, Bool, Bool, Bool)

combine :: Flags -> Bool
combine (boundary, linear, math, policy) =
  omegaRelease (stageOK boundary linear math) policy

seed :: [Int]
seed = [0,0,0,1,1,1,0,0,0]

pureMath :: [Int] -> Bool
pureMath claimed = dexStepFlat 3 seed == claimed

flag :: Bool -> String
flag True = "1"
flag False = "0"

main :: IO ()
main = do
  let yes = [0,1,0,0,1,0,0,1,0]
      no = seed
      rows = [(b,l,m,p) | b <- [False,True], l <- [False,True],
              m <- [pureMath no,pureMath yes], p <- [False,True]]
      actual = map combine rows
      expected = replicate 15 False ++ [True]
  if pureMath no || not (pureMath yes) || actual /= expected
    then die "pure predicate or composition mismatch"
    else pure ()
  forM_ (zip rows actual) $ \((b,l,m,p), result) ->
    putStrLn (intercalate "\t" (map flag [b,l,m,p,result]))
