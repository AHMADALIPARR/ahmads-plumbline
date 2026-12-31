-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where

import OmegaResonance
  ( PhiVal(..), QPair(..), trsExact, trsNormExact, phiApprox, phiShadow, phiNorm, phiMul, phiFromInteger )
import Control.Monad (unless)
import System.Exit (die)

main :: IO ()
main = do
  let expected = PhiVal (QPair 872 5) (QPair 534 5)
      norm = QPair (-1916) 5
  unless (trsExact == expected && trsNormExact == norm &&
          phiNorm trsExact == norm &&
          phiShadow (phiShadow trsExact) == trsExact &&
          phiMul trsExact (phiShadow trsExact) == PhiVal (QPair 0 1) norm &&
          phiMul trsExact (phiFromInteger 1) == trsExact)
    (die "exact resonance reference mismatch")
  putStrLn "TRS_A=872/5"
  putStrLn "TRS_B=534/5"
  putStrLn "TRS_NORM=-1916/5"
  putStrLn ("TRS_DISPLAY=" ++ show (phiApprox trsExact))
  putStrLn "EXACT_REFERENCE_CHECKS=6/6"
  putStrLn "PHYSICAL_MAPPING=UNDEFINED"
