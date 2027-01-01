-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module TemporalFit where
import qualified Main as T
import qualified EpisodicMemoryEngine as E
import Data.Bits (testBit,popCount,shiftR,(.&.))
import Data.Char (digitToInt)
import Data.List (foldl',intercalate,sortOn,sort,groupBy)
import GHC.Clock (getMonotonicTimeNSec)
import Control.Exception (evaluate)
import System.Environment (getArgs)

m :: Integer
m = 2^ (170::Int)-1

reduceExact :: Integer -> Integer
reduceExact n | n < 0 = error "negative exponent"
              | n == 0 = 0
              | otherwise = 1 + (n-1) `mod` m

-- End-around carry over 170-bit blocks; independent of division by m.
reduceFold :: Integer -> Integer
reduceFold n | n < 0 = error "negative exponent"
             | otherwise = foldCarry (chunks n)
  where chunks 0 = 0
        chunks x = (x .&. m) + chunks (shiftR x 170)
        foldCarry x | x <= m = x
                    | otherwise = foldCarry ((x .&. m) + shiftR x 170)

ticks :: Int -> String -> Integer
ticks 0 "zero" = 0
ticks b "sparse" = 2^(b-1)
ticks b "dense" = 2^b-1
ticks b "stripe" = sum [2^i | i <- [b-1,b-3..0]]
ticks b "edge" = 2^(b-1)+1
ticks b "multiple" = m * 2^(b-170)
ticks b "below" = 2^b-2
ticks _ _ = error "invalid exponent fixture"

data Work = Work String String Int String deriving Show
parseWork :: String -> Work
parseWork s = case words s of
  [name,split,b,f] | split `elem` ["train","holdout","boundary"] && (read b :: Int) >= 0 && read b <= (4096::Int) && valid (read b :: Int) f -> Work name split (read b) f
  _ -> error "invalid workload"
  where valid b f = (b==0 && f=="zero") || (b>0 && f `elem` ["sparse","dense","stripe","edge","below"] && ((f/="edge" && f/="below") || b>1)) || (b>=170 && f=="multiple")
work :: Work -> Integer
work (Work _ _ b f) = ticks b f
ident :: Work -> String
ident (Work i _ _ _) = i
basis :: Int -> T.Ring
basis w = [fromEnum (i==4) | i <- [0..w-1]]

-- Existing direct and local CA implementations are reused unchanged.
evolve :: String -> Integer -> T.Ring
evolve "direct" n = T.jump n (basis 1021)
evolve "compressed" n = T.jump (reduceFold n) (basis 1021)
evolve "sequential" n | n >= 0 && n <= 32 = iterate (E.caStep T.learnedRule) (basis 1021) !! fromInteger n
evolve _ _ = error "strategy outside qualified workload domain"

strategies :: Integer -> [String]
strategies n = ["direct","compressed"] ++ ["sequential" | n<=32 && n>=0]

bits170 :: Integer -> String
bits170 n = T.render [fromEnum (testBit n i) | i <- [0..169]]

truth :: [Work] -> IO ()
truth ws = do
  T.expect ((2^ (170::Int) :: Integer) `mod` 1021 == 1020)
  T.expect (T.learnedRule == 90)
  T.expect (reduceExact 0 == 0 && reduceExact m == m && reduceExact (m+1) == 1)
  T.expect (T.jump m (basis 1021) /= basis 1021)
  T.expect (T.jump (2^ (170::Int)) (basis 13) /= T.jump 1 (basis 13))
  mapM_ (\w -> do
    let n = work w; red = reduceExact n; folded = reduceFold n; p = evolve "direct" n
    T.expect (red==folded && (red==0)==(n==0) && red<=m)
    mapM_ (\s -> T.expect (evolve s n == p)) (strategies n)
    T.row [ident w,bits170 red,T.render p]) ws

benchSeed :: Int -> T.Ring
benchSeed rep = [fromEnum ((i*i+13*i+rep*i+rep) `mod` 11 < 5) | i <- [0..1020]]

runStrategy :: String -> Integer -> T.Ring -> T.Ring
runStrategy "direct" = T.jump
runStrategy "compressed" = T.jump . reduceFold
runStrategy "sequential" = \n s -> if n <= 32 && n>=0 then iterate (E.caStep T.learnedRule) s !! fromInteger n else error "bounded replay"
runStrategy _ = error "invalid strategy"

bench :: [Work] -> IO ()
bench ws = mapM_ (\w -> mapM_ (\s -> mapM_ (\rep -> do
  let n=work w; input=benchSeed rep
  start <- getMonotonicTimeNSec
  let output=runStrategy s n input
  check <- evaluate $! foldl' (+) 0 output
  end <- getMonotonicTimeNSec
  T.expect (check>=0)
  if rep==0 then pure () else T.row [ident w,s,show rep,show (end-start),T.render output]) [0..3]) (strategies (work w))) ws

-- Separate fitness memory: binary features only, winner labels stored in
-- episodic records. The engine's symbolic CA induction is not used here.
features :: Work -> [Int]
features w@(Work _ _ b _) =
  let n=work w; d=popCount n in map fromEnum
       ([b>=k | k <- [1,3,5,8,16,51,128,170,256,512,1024,2048,4096]] ++
        [n<=32,d==0,d==1,d*4>=b,d*2>=b,d*4>=3*b,d==b])
methods :: [String]
methods = ["direct","compressed","sequential"]
key :: String -> [Int]
key s = [fromEnum (x==s) | x <- methods] ++ replicate 17 0

mkMemory :: [String] -> E.MemoryEngine
mkMemory = foldl' add (E.emptyEngine 20) . zip [0..]
  where add e (i,l) = case words l of
          [_,f,s] | s `elem` methods && length f==20 && all (`elem` "01") f -> E.ingestEpisode e i (map digitToInt f) (key s)
          _ -> error "invalid fitness observation"
choose :: E.MemoryEngine -> Work -> String
choose e w = case [s | r <- E.recallTopK e (E.memNextId e) (features w),
                         s <- methods, E.epNext (E.recEpisode r)==key s,
                         s `elem` strategies (work w)] of
  (s:_) -> s
  [] -> "direct" -- deterministic qualified fresh baseline

select :: Bool -> E.MemoryEngine -> [Work] -> IO ()
select timed e ws = mapM_ (\w -> do
  let s=choose e w
  if timed then do
    -- Force a fresh feature/recall evaluation inside timer, including choice.
    start <- getMonotonicTimeNSec
    label <- evaluate $! (length s)
    end <- getMonotonicTimeNSec
    T.expect (label>0)
    T.row [ident w,T.render (features w),s,show (end-start)]
  else T.row [ident w,T.render (features w),s]) ws

timingLabels :: [Work] -> [String] -> IO ()
timingLabels ws ls = mapM_ one ws
  where one w = do
          let rows = [ (s,read rep :: Int,read ns :: Integer,res) | l <- ls, [i,s,rep,ns,res] <- [words l], i==ident w]
              grouped = groupBy (\a b -> first a==first b) (sortOn first rows)
              first (a,_,_,_) = a
              med g = let (s,_,_,_)=head g; ts=sort [n | (_,_,n,_)<-g] in (ts!!1,s)
          T.expect (sort (map (first.head) grouped)==sort (strategies (work w)))
          mapM_ (\g -> T.expect (sort [r | (_,r,_,_)<-g]==[1,2,3] && all (\(_,_,n,_) -> n>0) g)) grouped
          let (_,winner)=minimum (map med grouped)
          T.row [ident w,T.render (features w),winner]

benchSelected :: E.MemoryEngine -> [Work] -> IO ()
benchSelected e ws = mapM_ (\w -> mapM_ (\rep -> do
  start <- getMonotonicTimeNSec
  let mode=choose e w; output=runStrategy mode (work w) (benchSeed rep)
  check <- evaluate $! foldl' (+) 0 output
  end <- getMonotonicTimeNSec
  T.expect (check>=0)
  if rep==0 then pure () else T.row [ident w,mode,show rep,show (end-start),T.render output]) [0..3]) ws

benchReduction :: [Work] -> IO ()
benchReduction ws = mapM_ (\w -> mapM_ (\rep -> do
  start <- getMonotonicTimeNSec
  let n=work w+toInteger rep
  r <- evaluate $! reduceFold n
  end <- getMonotonicTimeNSec
  T.expect (r==reduceExact n)
  T.row [ident w,show rep,show (end-start),show r]) [1..3::Int]) ws

main :: IO ()
main = do
  args <- getArgs
  case args of
    ["truth",path] -> readFile path >>= truth . map parseWork . lines
    ["bench",path] -> readFile path >>= bench . map parseWork . lines
    ["reduce-bench",path] -> readFile path >>= benchReduction . map parseWork . lines
    ["bench-selected",path,train] -> do
      ws <- map parseWork . lines <$> readFile path
      e <- mkMemory . lines <$> readFile train
      _ <- evaluate $! length (show e)
      benchSelected e ws
    ["timing-labels",path,raw] -> do
      ws <- map parseWork . lines <$> readFile path
      ls <- lines <$> readFile raw
      timingLabels ws ls
    ["features",path] -> do
      ws <- map parseWork . lines <$> readFile path
      mapM_ (\w -> T.row [ident w,T.render(features w),intercalate "," (strategies (work w))]) ws
    ["select",path,train] -> do
      ws <- map parseWork . lines <$> readFile path
      e <- mkMemory . lines <$> readFile train
      _ <- evaluate $! length (show e)
      select False e ws
    ["select-time",path,train] -> do
      ws <- map parseWork . lines <$> readFile path
      e <- mkMemory . lines <$> readFile train
      _ <- evaluate $! length (show e)
      select True e ws
    ["labels",p] -> do
      xs <- lines <$> readFile p
      -- timing labels are purely observational, not mathematical truth.
      mapM_ putStrLn (sortOn id xs)
    _ -> error "usage: truth|features|select|select-time"
