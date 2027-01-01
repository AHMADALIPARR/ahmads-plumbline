-- SPDX-License-Identifier: AGPL-3.0-only
module Main where
import Control.Monad (forM_, unless)
import Data.Bits (xor)
import Data.Complex (Complex, magnitude)
import Data.Either (isLeft)
import Data.List (intercalate)
import Data.Ratio ((%))
import System.Environment (getArgs)
import System.Exit (die)
import Text.Printf (printf)
import qualified Pueir.ExactAlgebra as E
import qualified Shadow as Sh
import qualified Semantics as S
import qualified Quipper.Gates as G

type C = Complex Double
require :: String -> Bool -> IO ()
require name ok = unless ok (die ("FAIL " ++ name))
near :: Double -> Double -> Bool
near a b = abs (a-b) < 1e-9
number :: Double -> String
number = printf "%.12f"

row :: String -> String -> Int -> String -> Int -> [Double] -> String
row backend sha n op k values = intercalate "\t"
  ["DEX_QASM", show (2^n :: Int), "REAL", op, show k,
   intercalate "," (map number values), "APPROX", "0.000000001",
   "born-prob-basis-lsb-v1", backend, sha]

unwrap :: Either String a -> IO a
unwrap = either die pure

numerical :: Int -> Int -> [G.Gate] -> IO [C]
numerical n k gates = unwrap (S.applyCircuit n gates (S.basisState n k))
h :: Int -> G.Gate
h q = G.Gate 1 G.Hadamard [] [fromIntegral q] Nothing
cx :: Int -> Int -> G.Gate
cx a b = G.Gate 1 G.CNOT [fromIntegral a] [fromIntegral b] Nothing
prob :: [C] -> [Double]
prob = map (\v -> magnitude v ^ (2 :: Int))

-- Literal GHZ support formula independent of numerical gate evaluation.
ghzRef :: Int -> [Double]
ghzRef k = [if i == low || i == 4 + xor low 3 then 0.5 else 0 | i <- [0..7]]
  where low = mod k 4

minor :: Int -> [C] -> C
minor bitMask v = v!!0 * v!!7 - v!!bitMask * v!!(xor 7 bitMask)

main :: IO ()
main = do
  args <- getArgs
  case args of
    [prefix, exactSha, numericSha, ghzSha] -> do
      let suites =
            [("h-msb",[Sh.H 1]),("h-lsb",[Sh.H 0]),
             ("cx-msb-lsb",[Sh.CX 1 0]),("cx-lsb-msb",[Sh.CX 0 1]),
             ("bell-msb",[Sh.H 1,Sh.CX 1 0]),("bell-lsb",[Sh.H 0,Sh.CX 0 1])]
      pairs <- sequence
        [ do ex <- unwrap (Sh.runExact (Sh.basis k) ops)
             nu <- unwrap (Sh.runNumeric k ops)
             exP <- unwrap (Sh.probabilities ex)
             require ("exact-norm " ++ op ++ show k) (Sh.normSq ex == E.qOne)
             require ("numeric-amplitude " ++ op ++ show k) (S.stateApproxEq (map Sh.toComplex ex) nu)
             let observed = prob nu
                 expected = [case x of E.Qsqrt2 a b -> fromRational a + fromRational b * sqrt 2 | x <- exP]
             require ("probabilities " ++ op ++ show k) (and (zipWith near expected observed))
             pure (row "shadow-exact" exactSha 2 op k expected, row "pueir-numeric" numericSha 2 op k observed)
        | (op,ops) <- suites, k <- [0..3] ]
      ghzPairs <- sequence
        [ do nu <- numerical 3 k [h 2,cx 2 1,cx 2 0]
             let observed = prob nu
             require ("ghz norm " ++ show k) (near 1 (S.normSq nu))
             require ("ghz distribution " ++ show k) (and (zipWith near (ghzRef k) observed))
             pure (row "ghz-fixture" ghzSha 3 "ghz-msb" k (ghzRef k), row "pueir-numeric" numericSha 3 "ghz-msb" k observed)
        | k <- [0..7] ]
      forM_ [Sh.H 0,Sh.H 1,Sh.CX 1 0,Sh.CX 0 1] $ \g ->
        forM_ [0..3] $ \k -> require "involution" (Sh.runExact (Sh.basis k) [g,g] == Right (Sh.basis k))
      b <- unwrap (Sh.runExact (Sh.basis 0) [Sh.H 1,Sh.CX 1 0])
      require "Bell existing exact algebra" (b == E.bellPlus && E.bellNormSq == E.qOne && E.bellConcurrence == E.qOne)
      require "Bell determinant" (Sh.determinant b == Right (E.cFromRational (1%2)))
      p <- unwrap (Sh.runExact (Sh.basis 0) [Sh.H 1])
      require "product determinant" (Sh.determinant p == Right E.cZero)
      g <- numerical 3 0 [h 2,cx 2 1,cx 2 0]
      forM_ [1,2,4] $ \cut -> do
        require "GHZ nonfactorizable cut" (near (magnitude (minor cut g)) 0.5)
        require "product cut determinant zero" (near (magnitude (minor cut (S.basisState 3 0))) 0)
      require "invalid H index" (isLeft (Sh.applyExact b (Sh.H 2)))
      require "invalid CX duplicate" (isLeft (Sh.applyExact b (Sh.CX 1 1)))
      require "invalid state length" (isLeft (Sh.applyExact [] (Sh.H 0)))
      require "unnormalized state" (isLeft (Sh.probabilities (replicate 4 E.cZero)))
      require "measurement not unitary" (isLeft (Sh.applyExact b (Sh.Measure 0 0)))
      require "MSB/XOR permutation" (Sh.runExact (Sh.basis 2) [Sh.CX 1 0] == Right (Sh.basis 3))
      require "LSB/XOR permutation" (Sh.runExact (Sh.basis 1) [Sh.CX 0 1] == Right (Sh.basis 3))
      let allPairs = pairs ++ ghzPairs
      writeFile (prefix ++ ".reference.tsv") (unlines (map fst allPairs))
      writeFile (prefix ++ ".candidate.tsv") (unlines (map snd allPairs))
      putStrLn "CIRCUIT_ASSERTIONS=120"
      putStrLn ("PAIRS=" ++ show (length allPairs))
    _ -> die "usage: qualify output-prefix exact-sha numeric-sha ghz-sha"
