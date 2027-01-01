-- Exact symbolic exponents; no World Tick, lease, or journal mutation.
module Main where

import Control.Monad (foldM, forM_, unless)
import Data.Either (isLeft)
import Data.List (transpose)
import System.Environment (getArgs)
import System.Exit (die)
import qualified Pueir.ExactAlgebra as E
import qualified Shadow as S

type M = S.Matrix

operator :: [S.Op] -> Either String M
operator = foldM (\acc op -> (\m -> E.matMul4 m acc) <$> S.exactMatrix op) E.identity4

adjoint :: M -> M
adjoint = transpose . map (map E.cConj)

-- Count exact 4x4 matrix multiplications, not bit operations.
binary :: M -> Integer -> (M, Integer)
binary m n | n < 0 = binary (adjoint m) (-n)
binary m n = go n m E.identity4 0
  where
    go 0 _ acc count = (acc, count)
    go k base acc count =
      let oddBit = k `mod` 2
          acc' = if oddBit == 1 then E.matMul4 base acc else acc
          count' = count + oddBit
      in if k == 1 then (acc', count') else
           go (k `div` 2) (E.matMul4 base base) acc' (count'+1)

period :: M -> Either String Integer
period m = case [k | (k,v) <- zip [1..128] (take 128 (tail (iterate (E.matMul4 m) E.identity4))), v == E.identity4] of
  k:_ -> Right k
  [] -> Left "no exact period within declared search cap"

reduced :: M -> Integer -> Integer -> M
reduced m p n = fst (binary m (n `mod` p))

bitSize :: Integer -> Integer
bitSize n | n < 0 = bitSize (-n) + 1
bitSize 0 = 1
bitSize n = go n
  where
    go 0 = 0
    go k = 1 + go (k `div` 2)

check :: String -> [Bool] -> IO ()
check label xs = do
  let good = length (filter id xs)
  putStrLn (label ++ "=" ++ show good ++ "/" ++ show (length xs))
  unless (and xs) (die ("failed: " ++ label))

runLane :: String -> [S.Op] -> IO ()
runLane name ops = do
  m <- either die pure (operator ops)
  p <- either die pure (period m)
  let pow = reduced m p
      basis = map S.basis S.indices
      seqRun v n = S.runExact v (concat (replicate (fromInteger n) ops))
      nrange = [-8..8]
      pr label = name ++ "_" ++ label
  putStrLn (pr "EXACT_PERIOD" ++ "=" ++ show p)
  check (pr "UNITARY") [E.matMul4 m (adjoint m) == E.identity4, E.matMul4 (adjoint m) m == E.identity4]
  check (pr "OPERATOR_FROM_FROZEN_BASIS") [traverse (`S.runExact` ops) basis == Right (transpose m)]
  check (pr "ZERO_IDENTITY") [pow 0 == E.identity4]
  check (pr "PERIOD_MINIMAL") [fst (binary m p) == E.identity4, all ((/= E.identity4) . fst . binary m) [1..p-1]]
  check (pr "SEQUENTIAL_EXACT") [seqRun v n == Right (E.matVec4 (pow n) v) | n <- [0..32], v <- basis]
  check (pr "SEQUENTIAL_NUMERIC") [S.parity k (concat (replicate n ops)) == Right True | n <- [0..8], k <- S.indices]
  check (pr "SIGNED_BASIS_REPLAY") [S.runExact v (concat (replicate (fromInteger (abs n)) (if n < 0 then reverse ops else ops))) == Right (E.matVec4 (pow n) v) | n <- nrange, v <- basis]
  check (pr "SIGNED_BINARY") [fst (binary m n) == pow n | n <- [-64..64]]
  check (pr "COMPOSITION") [E.matMul4 (pow x) (pow y) == pow (x+y) | x <- nrange, y <- nrange]
  check (pr "ASSOCIATIVITY") [E.matMul4 (E.matMul4 (pow x) (pow y)) (pow z) == E.matMul4 (pow x) (E.matMul4 (pow y) (pow z)) | x <- [-3..3], y <- [-3..3], z <- [-3..3]]
  check (pr "INVERSE") [E.matMul4 (pow n) (pow (-n)) == E.identity4 | n <- nrange]
  check (pr "LARGE_ENCODED_EXPONENT")
    [let n = 2^b+1; (v,c) = binary m n in v == pow n && c <= 2*bitSize n-1 | b <- [8,16,32,64,128,256] :: [Integer]]
  forM_ ([8,16,32,64,128,256] :: [Integer]) $ \b -> do
    let n = 2^b+1
        (_, binaryCount) = binary m n
        (_, reducedCount) = binary m (n `mod` p)
    putStrLn (unwords [pr "COMPLEXITY",show (bitSize n),show n,show binaryCount,show reducedCount])

main :: IO ()
main = do
  args <- getArgs
  path <- case args of [p] -> pure p; _ -> die "usage: shadow-time frozen-qasm"
  src <- readFile path
  ops <- either die pure (S.parseQasm src)
  let prefix = take 5 ops
      step = drop 2 prefix
  check "FROZEN_SEQUENCE" [ops == S.expected, step == S.shadow, prefix == S.mirror ++ S.shadow]
  runLane "SHADOW_LOCAL" step
  runLane "REVERSIBLE_PREFIX" prefix
  m <- either die pure (operator step)
  h <- either die pure (operator [S.H 1])
  full <- either die pure (operator prefix)
  check "NEGATIVE_CONTROLS"
    [ isLeft (operator ops), m /= E.identity4
    , E.matMul4 m h /= E.matMul4 h m
    , E.matMul4 full full /= E.identity4
    , isLeft (operator [S.CX 0 0])
    ]
  putStrLn "AUTHORITY=NONE_SYMBOLIC_PREDICTION_ONLY"
