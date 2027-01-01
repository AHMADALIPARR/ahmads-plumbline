-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main where
import qualified EpisodicMemoryEngine as E
import Data.Bits (testBit, xor)
import Data.List (foldl', elemIndex, intercalate)
import System.Environment (getArgs)

type Ring = [Int]
bits :: Int -> Int -> Ring
bits w x = [fromEnum (testBit x i) | i <- [0..w-1]]
rot :: Int -> Ring -> Ring
rot i xs = drop k xs ++ take k xs where k = i `mod` length xs
jump :: Integer -> Ring -> Ring
jump n xs
  | n < 0 = error "Rule90 has no global inverse"
  | otherwise = go n 1 xs
  where
    w = length xs
    go 0 _ s = s
    go k d s = go (k `div` 2) ((2*d) `mod` w)
      (if odd k then zipWith xor (rot d s) (rot (-d) s) else s)
orbit :: (Ring -> Ring) -> Ring -> ([Ring], Int, Int)
orbit step = go [] where
  go seen s = case elemIndex s seen of
    Just i -> (seen, i, length seen-i)
    Nothing -> go (seen ++ [s]) (step s)
render :: Ring -> String
render = concatMap show
row :: [String] -> IO ()
row = putStrLn . intercalate "\t"
expect :: Bool -> IO ()
expect True = pure ()
expect False = error "temporal parity failure"
learnedRule :: Int
learnedRule = case E.induceRule (foldl' train (E.emptyEngine 3) [0..7]) of
  Just r -> r
  Nothing -> error "unsupported learned rule"
  where train e x = let s = bits 3 x in E.ingestEpisode e x s (E.caStep 90 s)

main :: IO ()
main = do
  args <- getArgs
  expect (learnedRule == 90)
  let step = E.caStep learnedRule
  case args of
    ["dex-reference"] -> mapM_ (\k -> do
      let s = [fromEnum (i==4) | i <- [0..10::Int]]
          p = jump (toInteger k) s
      expect (p == iterate step s !! k)
      putStrLn (render p)) [0,1,2,5,16,31]
    ["bench-direct", n] -> do
      let s = bits 257 631
      row ["BENCH", render (jump (read n) s)]
    ["bench-sequential", n] -> do
      let s = bits 257 631
      row ["BENCH", render (iterate step s !! read n)]
    [] -> do
      row ["INDUCED",show learnedRule]
      mapM_ (\w -> mapM_ (\x -> do
        let s = bits w x
            (states, mu, period) = orbit step s
        row ["ORBIT",show w,show x,show mu,show period]
        mapM_ (\(k,r) -> do
          let p = jump (toInteger k) s
          expect (p == r)
          row ["REPLAY",show w,show x,show k,render p])
          (zip [0::Int ..32] (iterate step s))
        mapM_ (\(a,b,c) -> do
          let p = jump (a+b+c) s
          expect (jump a (jump b (jump c s)) == p)
          expect (jump (a+b) (jump c s) == jump a (jump (b+c) s))
          row ["COMPOSE",show w,show x,show a,show b,show c,render p])
          [(0,0,0),(1,2,3),(17,31,4),(7,0,2)]
        mapM_ (\k -> do
          let t = 2^k + 37 :: Integer
              reduced = if t < toInteger mu then t else toInteger mu + ((t-toInteger mu) `mod` toInteger period)
              p = jump t s
          expect (p == states !! fromInteger reduced)
          row ["JUMP",show w,show x,show k,show reduced,render p])
          [64::Int,128,256])
        [0..2^w-1]) [1..8]
      mapM_ (\w -> do
        let z = replicate w 0; o = replicate w 1
        expect (z /= o && step z == step o)
        row ["NONINVERTIBLE",show w,render z,render o,render (step z)])
        [1..8]
    _ -> error "usage: [bench-direct|bench-sequential ticks]"
