-- | Game of Life demo: runs the Liquid.GameOfLifeBinder rules on a
--   blinker and a glider and prints each generation.
--   The binder's dexStepFlat was a placeholder (it returned its
--   input unchanged); it now applies the per-cell stepCell across
--   the flat grid. This executable is the Haskell port of the
--   Game of Life cellular automaton — the Dex (.dex) versions
--   still need a working Dex toolchain (see the full audit).

module Main where

import Liquid.GameOfLifeBinder (dexStepFlat, runGenerations)

-- | Print a flat n-by-n grid: '#' alive, '.' dead.
printGrid :: Int -> [Int] -> IO ()
printGrid n grid = mapM_ putStrLn
  [ [ if grid !! (r * n + c) == 1 then '#' else '.' | c <- [0 .. n - 1] ]
  | r <- [0 .. n - 1] ]

-- | An empty n-by-n grid with the given (row, col) cells alive.
seed :: Int -> [(Int, Int)] -> [Int]
seed n alive =
  [ if (r, c) `elem` alive then 1 else 0 | r <- [0 .. n - 1], c <- [0 .. n - 1] ]

main :: IO ()
main = do
  let n = 8
      blinker = seed n [(3, 3), (3, 4), (3, 5)]
  putStrLn "Blinker, generations 0-4 (period 2: gen 0 == gen 2 == gen 4):"
  mapM_ (\g -> do printGrid n g; putStrLn "") (take 5 (iterate (dexStepFlat n) blinker))
  putStrLn $ "blinker period 2: " ++ show (runGenerations 2 blinker == blinker)
  putStrLn ""
  let glider = seed n [(0, 1), (1, 2), (2, 0), (2, 1), (2, 2)]
      shifted = seed n [(1, 2), (2, 3), (3, 1), (3, 2), (3, 3)]
  putStrLn "Glider, generation 0:"
  printGrid n glider
  putStrLn ""
  putStrLn "Glider, generation 4 (moves down-right by 1 every 4 gens):"
  printGrid n (runGenerations 4 glider)
  putStrLn $ "glider shifts (1,1) after 4 gens: " ++ show (runGenerations 4 glider == shifted)
