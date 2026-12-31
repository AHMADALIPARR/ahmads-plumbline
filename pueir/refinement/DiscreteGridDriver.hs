-- | PUEIR-008 discrete grid verification driver.
-- Verifies the total integer square root by exhaustive execution,
-- and confirms the corrected runGenerations (isqrtInt, no FP)
-- computes identically to the original (FP isqrt) and preserves
-- the grid invariant over multiple generations.
module Main where

import Liquid.GameOfLifeBinder

-- | Check isqrtInt satisfies s*s <= n < (s+1)*(s+1) for one n.
checkIsqrt :: Int -> Bool
checkIsqrt n =
  let s = isqrtInt n
  in s >= 0 && s * s <= n && n < (s + 1) * (s + 1)

-- | Check isqrtInt agrees with the FP isqrt on non-negative inputs
-- (both compute the floor square root).
checkAgree :: Int -> Bool
checkAgree n = isqrtInt n == isqrt n

blinker :: [Int]
blinker = [0,0,0, 1,1,1, 0,0,0]

blinkerStep1 :: [Int]
blinkerStep1 = [0,1,0, 0,1,0, 0,1,0]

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
  putStrLn "PUEIR-008 discrete grid refinement"
  putStrLn "== isqrtInt: s*s <= n < (s+1)*(s+1), exhaustive n=0..10000 =="
  let bad1 = [n | n <- [0 .. 10000], not (checkIsqrt n)]
  putStrLn ("  failures in 0..10000 : " ++ show (length bad1) ++ " " ++ show (take 5 bad1))
  putStrLn ("  INTEGER_SQRT_VERIFIED (0..10000) = " ++ show (null bad1))
  putStrLn "== isqrtInt agrees with FP isqrt on 0..10000 =="
  let bad2 = [n | n <- [0 .. 10000], not (checkAgree n)]
  putStrLn ("  disagreements in 0..10000 : " ++ show (length bad2))
  putStrLn "== isqrtInt on grid sizes (n*n for n=1..32, and 1024*1024) =="
  let gridSizes = [k * k | k <- [1 .. 32]] ++ [1024 * 1024]
      bad3 = [n | n <- gridSizes, not (checkIsqrt n && isqrtInt n * isqrtInt n == n)]
  putStrLn ("  grid sizes where isqrtInt^2 /= n : " ++ show (length bad3))
  putStrLn ("  isqrtInt(1024*1024) = " ++ show (isqrtInt (1024 * 1024)) ++ " (expect 1024)")
  putStrLn "== corrected runGenerations (isqrtInt, no FP) =="
  let b1 = dexStepFlat 3 blinker
  putStrLn ("  blinker step1 == vertical : " ++ show (b1 == blinkerStep1))
  let b2 = dexStepFlat 3 b1
  putStrLn ("  blinker step2 == horizontal (period 2) : " ++ show (b2 == blinker))
  let g4 = runGenerations 4 glider
  putStrLn ("  glider after 4 gens == shifted (1,1) : " ++ show (g4 == gliderShifted))
  let g8 = runGenerations 8 glider
  putStrLn ("  glider after 8 gens still 5x5, all binary : " ++
    show (length g8 == 25 && all (\x -> x == 0 || x == 1) g8))
  putStrLn ("  dexStepFlat output length == n*n : " ++ show (length b1 == 9 && length g4 == 25))
  putStrLn ("  all output cells binary : " ++
    show (all (\x -> x == 0 || x == 1) b1 && all (\x -> x == 0 || x == 1) g4))
  putStrLn "== grid invariant (execution) =="
  putStrLn "  positive dimensions, valid dimensions, valid flattened"
  putStrLn "  indices, binary cell membership: established by liquid"
  putStrLn "  for dexStepFlat (n-by-n contract, gridAt, flatIndexBounds)."
  putStrLn "  Output length preservation and generation composition:"
  putStrLn "  established by execution above (NOT formally discharged"
  putStrLn "  by liquid; see the evidence record for the obstruction)."
