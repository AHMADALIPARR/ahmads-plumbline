-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main where
import qualified EpisodicMemoryEngine as M hiding (main)
import qualified Shadow as S
import Data.Bits (testBit, xor)
import Data.List (intercalate)
import System.Environment (getArgs)
import System.Exit (die)

states :: Int -> [[Int]]
states n = [[fromEnum (testBit x i) | i <- [0..n-1]] | x <- [0..2^n-1 :: Int]]
advance :: Int -> [Int] -> [Int]
advance k x = iterate (M.caStep 90) x !! k
shift :: Int -> [Int] -> [Int]
shift k x = drop i x ++ take i x where i = k `mod` length x
allR :: ([Int] -> Bool) -> Bool
allR f = all f (concatMap states [1..8])
allQ :: (Int -> Bool) -> Bool
allQ f = all f [0..3]
exact :: String -> Maybe Bool
exact idn = case idn of
  "STA_RULE90_ZERO" -> Just (allR (\x -> advance 0 x == x))
  "STA_RULE90_ASSOC" -> Just (allR (\x -> all (\(a,b,c) -> advance (a+(b+c)) x == advance a (advance b (advance c x))) [(a,b,c) | a <- [0..3],b <- [0..3],c <- [0..3]]))
  "STA_RULE90_FROBENIUS" -> Just (allR (\x -> all (\k -> advance k x == zipWith xor (shift k x) (shift (-k) x)) [1,2,4,8,16]))
  "STA_RULE90_INVERSE" -> Just (all (\n -> M.caStep 90 (replicate n 0) /= M.caStep 90 (replicate n 1)) [1..8])
  "STA_SHADOW_ZERO" -> Just (allQ (\i -> S.runExact (S.basis i) [] == Right (S.basis i)))
  "STA_SHADOW_INVOLUTION" -> Just (allQ (\i -> S.runExact (S.basis i) (S.shadow ++ S.shadow) == Right (S.basis i)))
  "STA_SHADOW_MEASURE_INVOLUTION" -> Just (allQ (\i -> S.runExact (S.basis i) (S.expected ++ S.expected) == Right (S.basis i)))
  "STA_FULL_PREFIX_INVOLUTION" -> Just (allQ (\i -> let p=S.mirror++S.shadow in S.runExact (S.basis i) (p++p) == Right (S.basis i)))
  "STA_PHYSICAL_TIME" -> Nothing
  "STA_WORM_SKIP" -> Nothing
  _ -> error "unknown task"
main :: IO ()
main = do
  args <- getArgs
  case args of
    [tasks] -> readFile tasks >>= mapM_ (\row -> let k=takeWhile (/='\t') row in putStrLn (intercalate "\t" [k,maybe "UNESTABLISHED" (\b -> if b then "TRUE" else "FALSE") (exact k)])) . lines
    _ -> die "usage: exact TASKS"
