-- PUEIR-007 cross-backend check: the recovered dexStepFlat (with
-- top-level gridAt) must compute identically to the original.
-- Blinker (3x3) oscillates period 2; glider shifts (1,1) after 4 gens.
module Main where

import Liquid.GameOfLifeBinder

-- 3x3 blinker, horizontal -> vertical after one step.
blinker :: [Int]
blinker = [0,0,0,
           1,1,1,
           0,0,0]

blinkerStep1 :: [Int]
blinkerStep1 = [0,1,0,
                0,1,0,
                0,1,0]

-- 5x5 glider; after 4 generations it shifts by (1,1).
glider :: [Int]
glider = [0,1,0,0,0,
          0,0,1,0,0,
          1,1,1,0,0,
          0,0,0,0,0,
          0,0,0,0,0]

gliderShifted :: [Int]
gliderShifted = [0,0,0,0,0,
                 0,0,1,0,0,
                 0,0,0,1,0,
                 0,1,1,1,0,
                 0,0,0,0,0]

main :: IO ()
main = do
  let b1 = dexStepFlat 3 blinker
  putStrLn ("blinker step1 == vertical : " ++ show (b1 == blinkerStep1))
  let b2 = dexStepFlat 3 b1
  putStrLn ("blinker step2 == horizontal (period 2) : " ++ show (b2 == blinker))
  let g4 = runGenerations 4 glider
  putStrLn ("glider after 4 gens == shifted (1,1) : " ++ show (g4 == gliderShifted))
  -- Grid invariant: output length == input length (n*n).
  putStrLn ("dexStepFlat output length == n*n : " ++ show (length b1 == 9 && length g4 == 25))
  -- All output cells are binary (0/1).
  putStrLn ("all output cells binary : " ++ show (all (\x -> x == 0 || x == 1) b1 && all (\x -> x == 0 || x == 1) g4))
