-- | PUEIR-009 negative controls for the closed GameOfLifeBinder.
-- Each control violates the grid invariant or the shape contract
-- and MUST be rejected by the verifier (LIQUID: UNSAFE).
-- Uses the buildN-based dexStepFlat and the explicit-dimension
-- runGenerationsN.
module NegativeControls009 where

import Liquid.GameOfLifeBinder

-- | Invalid dimensions: dexStepFlat 3 with a 5-element grid (not 9).
--   Violates len g == n*n.
badDim :: [Cell]
badDim = dexStepFlat 3 [1, 0, 1, 0, 1]

-- | Invalid dimensions: runGenerationsN 2 3 with a 5-element grid.
--   Violates len g == n*n for the explicit dimension n=3.
badDimN :: [Cell]
badDimN = runGenerationsN 2 3 [1, 0, 1, 0, 1]

-- | Non-positive dimension: dexStepFlat 0 (n must be > 0).
badPos :: [Cell]
badPos = dexStepFlat 0 [0, 0, 0, 0]

-- | Incorrect output length: claims dexStepFlat returns length n
--   (not n*n). The actual output has length n*n, so this refinement
--   is false and must be rejected.
{-@ badLen :: n:{v:Int | v > 0} -> {g:[Cell] | len g == n * n} -> {v:[Cell] | len v == n} @-}
badLen :: Int -> [Int] -> [Int]
badLen n g = dexStepFlat n g

-- | Generation invariant violation: claims runGenerationsN returns
--   a grid of length n (not n*n). False; must be rejected.
{-@ badGenLen :: Generation -> n:{v:Int | v > 0} -> {g:[Cell] | len g == n * n} -> {v:[Cell] | len v == n} @-}
badGenLen :: Int -> Int -> [Int] -> [Int]
badGenLen k n g = runGenerationsN k n g

-- | Binary cell violation: a grid containing a 2 is not [Cell].
badCell :: [Cell]
badCell = dexStepFlat 3 [2, 0, 0, 0, 0, 0, 0, 0, 0]

-- | buildN length violation: claims buildN 3 f has length 5.
--   False (buildN 3 f has length 3); must be rejected.
{-@ badBuildN :: {v:[Int] | len v == 5} @-}
badBuildN :: [Int]
badBuildN = buildN 3 (\i -> i)
