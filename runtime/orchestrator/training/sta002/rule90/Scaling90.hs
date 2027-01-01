-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Scaling90 where
import qualified Main as T
import qualified EpisodicMemoryEngine as E
import Data.Bits (testBit, xor, setBit, shiftR, popCount)
import Data.List (foldl')
import GHC.Clock (getMonotonicTimeNSec)
import Control.Exception (evaluate)
import System.Environment (getArgs)

type Ring = T.Ring
sizes :: [Int]
sizes = [0,1,8,16,51,128,512,2048,4096]
forms :: [String]
forms = ["sparse","dense"]
ticks :: Int -> String -> Integer
ticks 0 _ = 0
ticks b "sparse" = 2^(b-1)
ticks b "dense" = 2^b-1
ticks _ _ = error "invalid form"
seed :: Int -> Ring
seed w = [fromEnum (i == 4 || (w /= 11 && (i*i+13*i) `mod` 7 < 3)) | i <- [0..w-1]]
encode :: Ring -> Integer
encode = foldl' (\x (i,b) -> if b == 0 then x else setBit x i) 0 . zip [0..]
decode :: Int -> Integer -> Ring
decode w x = [fromEnum (testBit x i) | i <- [0..w-1]]
-- Independent general cyclic polynomial multiplication: sum monomials
-- by pairwise exponent addition modulo w. No shift-factor identity.
mul :: Int -> Integer -> Integer -> Integer
mul w a b = foldl' toggle 0 [(i,j) | i <- [0..w-1], testBit a i,
                                      j <- [0..w-1], testBit b j]
  where toggle x (i,j) = x `xor` setBit 0 ((i+j) `mod` w)
poly :: Int -> Integer -> Ring -> Ring
poly w n s = decode w (mul w (power n) (encode s))
  where
    a = setBit 0 1 `xor` setBit 0 (w-1)
    power 0 = 1
    power k =
      let p = power (shiftR k 1)
          q = mul w p p
      in if odd k then mul w q a else q

run :: IO ()
run = do
  T.expect (T.learnedRule == 90)
  mapM_ (\w -> do
    let s = seed w
        (states, mu, period) = T.orbit (E.caStep T.learnedRule) s
    mapM_ (\b -> mapM_ (\f -> do
      let n = ticks b f
          p = T.jump n s
          x = poly w n s
          count = popCount n
      T.expect (p == x)
      if w == 11 then do
        let t = if n < toInteger mu then n else toInteger mu + (n-toInteger mu) `mod` toInteger period
        T.expect (p == states !! fromInteger t)
        else pure ()
      if n <= 255 then T.expect (p == iterate (E.caStep T.learnedRule) s !! fromInteger n) else pure ()
      T.row [show w,show b,f,show count,show b,show (count*w),T.render p])
      forms) sizes) [11,23,37]

-- Force every output bit into a weighted integer checksum; vary seed across
-- samples to avoid repeatedly timing a cached pure value. Inputs are
-- computed in each measured process/sample.
checksum :: Int -> Ring -> Int
checksum k = foldl' (\x (i,b) -> x + (k+i+1)*b) 0 . zip [0..]
bench :: Int -> Int -> String -> Int -> IO Int
bench w b f rep = evaluate $! checksum rep $ T.jump (ticks b f)
  [fromEnum ((i*i + 13*i + rep*i + rep) `mod` 11 < 5) | i <- [0..w-1]]
boundedSeed :: Int -> Ring
boundedSeed rep = [fromEnum ((i*i + 13*i + rep*i + rep) `mod` 11 < 5) | i <- [0..256]]
bounded :: String -> Int -> Int -> IO Int
bounded mode n rep = evaluate $! checksum rep $ evolve (boundedSeed rep)
  where evolve = case mode of
          "direct" -> T.jump (toInteger n)
          "sequential" -> (\s -> iterate (E.caStep T.learnedRule) s !! n)
          _ -> error "invalid bounded method"
main :: IO ()
main = do
  args <- getArgs
  case args of
    [] -> run
    ["cold",w,b,f,rep] -> bench (read w) (read b) f (read rep) >>= print
    ["bounded-check"] -> mapM_ (\(n,rep) -> do
      let s = boundedSeed rep
          p = T.jump (toInteger n) s
      T.expect (p == iterate (E.caStep T.learnedRule) s !! n)
      T.row [show n,show rep,T.render p]) [(n,rep) | n <- [16,64,256],rep <- [1..3]]
    ["bounded",mode,n,rep] -> bounded mode (read n) (read rep) >>= print
    ["bounded-warm"] -> mapM_ (\n -> mapM_ (\mode -> do
      _ <- bounded mode n 0
      mapM_ (\rep -> do
        start <- getMonotonicTimeNSec
        c <- bounded mode n rep
        end <- getMonotonicTimeNSec
        T.row [show n,mode,show rep,show (end-start),show c]) [1..3]) ["direct","sequential"]) [16,64,256]
    ["warm"] -> mapM_ (\w -> mapM_ (\b -> mapM_ (\f -> do
      -- warm-up is excluded, not counted as measured
      _ <- bench w b f 0
      mapM_ (\rep -> do
        start <- getMonotonicTimeNSec
        c <- bench w b f rep
        end <- getMonotonicTimeNSec
        T.row [show w,show b,f,show rep,show (end-start),show c]) [1..5]) forms)
      [51,128,512,2048,4096]) [257,1021]
    _ -> error "usage: [cold WIDTH ENCODED_BITS FORM TRIAL|warm]"
