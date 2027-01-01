-- Fixed exact two-qubit temporal operators, no physical execution authority.
module ShadowScale where

import Control.Exception (evaluate)
import Control.Monad (forM_, unless)
import Data.Either (isLeft)
import Data.List (intercalate)
import Data.Ratio (numerator, denominator, (%))
import GHC.Clock (getMonotonicTimeNSec)
import System.Environment (getArgs)
import System.Exit (die)
import Text.Read (readMaybe)
import qualified Main as T
import qualified Shadow as S
import qualified Pueir.ExactAlgebra as E

type Tick = Integer

cases :: [(String, Tick)]
cases = [("ZERO",0),("ONE",1)] ++
  [(family,n) | b <- [8,16,32,50,64,128,256] :: [Integer],
   (family,n) <- [("SPARSE",2^b),("DENSE",2^b-1)]]

lanes :: [(String,[S.Op])]
lanes = [("LOCAL",S.shadow),("PREFIX",S.mirror ++ S.shadow)]

render :: [String] -> IO ()
render = putStrLn . intercalate "\t"

-- The timed expression is fully forced, excluding parsing, period discovery,
-- report formatting and process startup. Rational components are forced
-- separately; no matrix result is cached across executions.
forceMatrix :: T.M -> ()
forceMatrix = foldr (\row z -> forceRow row `seq` z) ()
  where
    forceRow = foldr (\(E.Csqrt2 a b) z -> forceQ a `seq` forceQ b `seq` z) ()
    forceQ (E.Qsqrt2 a b) = numerator a `seq` denominator a `seq` numerator b `seq` denominator b `seq` ()

seqMatrix :: [S.Op] -> Tick -> Either String T.M
seqMatrix ops n
  | n < 0 || n > 256 = Left "sequential fixture cap"
  | otherwise = traverse (\k -> S.runExact (S.basis k) (concat (replicate (fromInteger n) ops))) S.indices >>= pure . transpose4
  where
    transpose4 xs = [[row !! k | row <- xs] | k <- S.indices]

verify :: IO ()
verify = do
  render ["lane","family","ticks","encoded_bits","period","residue","binary_muls","reduced_muls","sequential_steps_per_basis","binary_reduced_equal","sequential"]
  forM_ lanes $ \(label,ops) -> do
    m <- either die pure (T.operator ops)
    p <- either die pure (T.period m)
    forM_ cases $ \(family,n) -> do
      let (bmat,bc) = T.binary m n
          (rmat,rc) = T.binary m (n `mod` p)
          seqEvidence = if n <= 256 then if seqMatrix ops n == Right rmat then "PASS" else "FAIL" else "NOT_EXECUTED_OVER_CAP"
          eq = bmat == rmat && rmat == T.reduced m p n
      unless (eq && seqEvidence /= "FAIL" && bc <= 2*T.bitSize n-1) (die "temporal comparison failed")
      render [label,family,show n,show (T.bitSize n),show p,show (n `mod` p),show bc,show rc,show n,"PASS",seqEvidence]
  let r = E.cFromRational (3%5)
      s = E.cFromRational (4%5)
      z = E.cZero
      o = E.cOne
      rotation = [[r,E.cNeg s,z,z],[s,r,z,z],[z,z,o,z],[z,z,z,o]]
  unless (E.matMul4 rotation (T.adjoint rotation) == E.identity4 &&
          isLeft (T.period rotation) && isLeft (T.operator S.expected))
    (die "negative controls failed")
  putStrLn "# GENERAL_UNITARY_PERIOD_WITHIN_128=UNESTABLISHED"
  putStrLn "# MEASURED_CIRCUIT_POWER=REJECTED"
  putStrLn "# AUTHORITY=NONE"

-- Exactly one timed computation per process: avoids shared thunks across
-- repeated inputs. Reference comparison happens after the clock stops.
bench :: String -> String -> String -> IO ()
bench label mode raw = do
  n <- maybe (die "invalid exponent") pure (readMaybe raw :: Maybe Tick)
  unless (n >= 0 && T.bitSize n <= 257) (die "outside benchmark range")
  ops <- maybe (die "invalid lane") pure (lookup label lanes)
  m <- either die pure (T.operator ops)
  p <- either die pure (T.period m)
  _ <- evaluate (forceMatrix m)
  _ <- evaluate p
  start <- getMonotonicTimeNSec
  result <- case mode of
    "binary" -> pure (fst (T.binary m n))
    "reduced" -> pure (T.reduced m p n)
    "sequential" -> either die pure (seqMatrix ops n)
    _ -> die "invalid mode"
  _ <- evaluate (forceMatrix result)
  stop <- getMonotonicTimeNSec
  unless (result == T.reduced m p n) (die "timed result differs")
  render [label,mode,show n,show (T.bitSize n),show (stop-start)]

main :: IO ()
main = do
  args <- getArgs
  case args of
    ["verify",path] -> do
      ops <- readFile path >>= either die pure . S.parseQasm
      unless (ops == S.expected) (die "frozen sequence changed")
      verify
    ["bench",label,mode,raw] -> bench label mode raw
    _ -> die "usage: verify QASM | bench LOCAL|PREFIX binary|reduced|sequential TICKS"
