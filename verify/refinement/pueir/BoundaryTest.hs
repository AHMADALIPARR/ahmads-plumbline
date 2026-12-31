module Main where
import Liquid.GameOfLifeBinder
main :: IO ()
main = do
  let good = [0,0,0,1,1,1,0,0,0] :: [Int]  -- 3x3 blinker
  putStrLn ("valid 3x3 blinker evolves (step1 == vertical) : " ++ show (runGenerations 1 good == [0,1,0,0,1,0,0,1,0]))
  putStrLn ("valid 3x3, 2 gens == original (period 2) : " ++ show (runGenerations 2 good == good))
  putStrLn ("non-square grid (len 5) returned unchanged : " ++ show (runGenerations 3 [1,0,1,0,1] == [1,0,1,0,1]))
  putStrLn ("empty grid returned unchanged : " ++ show (runGenerations 3 [] == ([] :: [Int])))
  putStrLn ("non-square len 10 returned unchanged : " ++ show (runGenerations 1 [1,0,1,0,1,0,1,0,1,0] == [1,0,1,0,1,0,1,0,1,0]))
  putStrLn ("1x1 grid [1] dies (single cell, 0 neighbours) : " ++ show (runGenerations 1 [1] == [0]))
  putStrLn ("1x1 grid [0] stays dead : " ++ show (runGenerations 1 [0] == [0]))
  putStrLn ("dexStepFlat output length == n*n (3x3) : " ++ show (length (dexStepFlat 3 good) == 9))
  putStrLn ("runGenerationsN preserves length (5x5 glider, 8 gens) : " ++ show (length (runGenerationsN 8 5 [0,1,0,0,0,0,0,1,0,0,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0]) == 25))
