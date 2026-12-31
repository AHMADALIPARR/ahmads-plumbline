-- PUEIR-007 negative controls: isolated violations the verifier
-- must reject. Each function deliberately violates one property.
-- Expected: liquid reports UNSAFE (every control rejected).
module NegativeControls where

import Liquid.GameOfLifeBinder

-- 1. Binary cell membership: returns 2, which is not a Cell (0 or 1).
{-@ badCell :: Cell @-}
badCell :: Int
badCell = 2

-- 2. Grid dimensions: dexStepFlat needs len grid == n*n.
--    Here n = 3 but the grid has length 5, not 9.
{-@ badGridDim :: [Cell] @-}
badGridDim :: [Int]
badGridDim = dexStepFlat 3 [1, 0, 1, 0, 1]

-- 3. Index bounds: grid !! (i + 100) is not provably in bounds.
{-@ badIndex :: [Cell] -> Int -> Cell @-}
badIndex :: [Int] -> Int -> Int
badIndex grid i = grid !! (i + 100)

-- 4. Required positivity: dexStepFlat needs n > 0; here n = 0.
{-@ badPos :: [Cell] @-}
badPos :: [Int]
badPos = dexStepFlat 0 [1, 0, 1, 0]

-- 5. Birth predicate: when n is a birth count (n == 3) the next
--    state must be 1. This returns 0, violating the birth rule.
{-@ badBirth :: c:Cell -> n:{v:NeighbourCount | IsBirth v} -> {v:Cell | v == 1} @-}
badBirth :: Int -> Int -> Int
badBirth _ _ = 0

-- 6. Survival predicate: when the cell is alive and n is a survival
--    count (n == 2 or n == 3) the next state must be 1.
--    This returns 0, violating the survival rule.
{-@ badSurvival :: c:{v:Cell | v == 1} -> n:{v:NeighbourCount | IsSurvival v} -> {v:Cell | v == 1} @-}
badSurvival :: Int -> Int -> Int
badSurvival _ _ = 0
