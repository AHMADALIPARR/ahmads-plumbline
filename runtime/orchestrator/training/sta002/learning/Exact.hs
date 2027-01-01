-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main where
import qualified EpisodicMemoryEngine as M
import qualified Shadow as S
import Data.Bits (testBit, xor)
import Data.List (intercalate, elemIndex, foldl')
import System.Environment (getArgs)
import System.Exit (die)

states :: Int -> [[Int]]
states n = [[fromEnum (testBit x i) | i <- [0..n-1]] | x <- [0..2^n-1 :: Int]]
advance :: Int -> [Int] -> [Int]
advance k x = iterate (M.caStep 90) x !! k
rot :: Int -> [Int] -> [Int]
rot k x = drop i x ++ take i x where i = k `mod` length x
pairShift :: Int -> [Int] -> [Int]
pairShift k x = zipWith xor (rot k x) (rot (-k) x)
allR :: ([Int] -> Bool) -> Bool
allR f = all f (concatMap states [1..8])
orbit :: [Int] -> ([[Int]], Int, Int)
orbit = go [] where
  go seen s = case elemIndex s seen of
    Just i -> (seen, i, length seen-i)
    Nothing -> go (seen ++ [s]) (M.caStep 90 s)
isPowerIdentity :: Int -> [S.Op] -> Bool
isPowerIdentity n ops = all (\i -> S.runExact (S.basis i) (concat (replicate n ops)) == Right (S.basis i)) S.indices
verdict :: String -> Maybe Bool
verdict k = case k of
  "STA2_R90_SPARSE_POWER" -> Just (allR (\x -> all (\n -> advance n x == pairShift n x) [1,2,4,8,16]))
  "STA2_R90_DENSE_TWO_SHIFT" -> Just (allR (\x -> all (\n -> advance n x == pairShift n x) [3,5,7]))
  "STA2_R90_DENSE_COMPOSITION" -> Just (allR (\x -> all (\ns -> advance (sum ns) x == foldl' (flip pairShift) x ns) [[1,2],[1,4],[1,2,4],[2,4,8]]))
  "STA2_R90_PERIODIC_WIDTH3" -> Just (let x=[1,1,0]; (xs,mu,p)=orbit x in mu==0 && all (\t -> advance t x == xs !! (t `mod` p)) [0..32])
  "STA2_R90_TRANSIENT_MOD_ONLY" -> Just (let x=[1,0,0,0]; (xs,_,p)=orbit x in all (\t -> advance t x == xs !! (t `mod` p)) [0..32])
  "STA2_R90_TRANSIENT_OFFSET" -> Just (let x=[1,0,0,0]; (xs,mu,p)=orbit x in mu>0 && all (\t -> advance t x == xs !! (if t<mu then t else mu+((t-mu) `mod` p))) [0..32])
  "STA2_R90_GLOBAL_INVERSE" -> Just (all (\n -> M.caStep 90 (replicate n 0) /= M.caStep 90 (replicate n 1)) [1..8])
  "STA2_SHADOW_LOCAL2" -> Just (isPowerIdentity 2 S.shadow && not (isPowerIdentity 1 S.shadow))
  "STA2_SHADOW_LOCAL24" -> Just (isPowerIdentity 24 S.shadow)
  "STA2_SHADOW_PREFIX24" -> Just (isPowerIdentity 24 prefix && all (\n -> not (isPowerIdentity n prefix)) [1..23])
  "STA2_SHADOW_PREFIX2" -> Just (isPowerIdentity 2 prefix)
  "STA2_SHADOW_MEASURE_INVERSE" -> Just (isPowerIdentity 1 (S.expected ++ reverse S.expected))
  "STA2_UNKNOWN_QUANTUM" -> Nothing
  "STA2_GENERAL_COMPLEXITY" -> Nothing
  "STA2_PHYSICAL_TIME" -> Nothing
  "STA2_WORM_SKIP" -> Nothing
  _ -> error "unknown STA002 task"
  where prefix = S.mirror ++ S.shadow

main :: IO ()
main = do
  args <- getArgs
  case args of
    [tasks] -> readFile tasks >>= mapM_ (\row -> let k=takeWhile (/='\t') row in putStrLn (intercalate "\t" [k,maybe "UNESTABLISHED" (\b -> if b then "TRUE" else "FALSE") (verdict k)])) . lines
    _ -> die "usage: exact TASKS"
