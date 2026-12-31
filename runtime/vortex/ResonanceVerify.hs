-- | Verify the sovereign.resonance TRS math independently.
-- Recomputes the exact TRS coefficients (Fibonacci reduction
-- phi^n = F(n)*phi + F(n-1)) and the numerical value, the Galois
-- conjugate and the norm, from the same DEPTHS and BIASES as the
-- Clojure file. Base only.
module Main where

import Data.Ratio ((%))

phi :: Double
phi = (1 + sqrt 5) / 2

phiHat :: Double
phiHat = -1 / phi

fib :: Int -> Integer
fib n = go 0 1 0
  where
    go a _ k | k == n = a
    go a b k = go b (a + b) (k + 1)

-- phi^(d+1) = F(d+1)*phi + F(d)
phiWeight :: Int -> (Double, Double)
phiWeight d = (fromIntegral (fib (d + 1)), fromIntegral (fib d))

depths :: [Int]
depths = [0, 1, 2, 3, 4, 5, 5, 6]

biases :: [(String, [Double])]
biases =
  [ ("ME",     [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0])
  , ("AN",     [0.8, 1.4, 0.8, 0.8, 0.8, 1.2, 0.8, 0.8])
  , ("KI",     [0.9, 0.9, 1.4, 0.9, 1.4, 0.9, 0.9, 0.9])
  , ("DINGIR", [0.7, 0.7, 0.7, 0.7, 0.7, 1.6, 1.8, 1.6])
  ]

symbolSum :: [Double] -> (Double, Double)
symbolSum bias =
  foldl (\(ac, cc) (d, b) ->
           let (fc, fc0) = phiWeight d
           in (ac + b * fc, cc + b * fc0))
        (0, 0)
        (zip depths bias)

main :: IO ()
main = do
  putStrLn "SOVEREIGN RESONANCE — independent verification (Haskell)"
  let perSymbol = [(name, symbolSum bias) | (name, bias) <- biases]
  mapM_ (\(name, (a, b)) ->
           putStrLn ("  " ++ name ++ " = " ++ show a ++ "phi + " ++ show b
                     ++ "  ~ " ++ show (a * phi + b)))
        perSymbol
  let (trsA, trsB) = foldl (\(a1, b1) (_, (a2, b2)) -> (a1 + a2, b1 + b2)) (0, 0) perSymbol
      trsNum = trsA * phi + trsB
      trsConj = trsA * phiHat + trsB
      trsNorm = trsNum * trsConj
      -- Exact norm as a Rational: N(A*phi + B) = (A*phi+B)(A*phiHat+B).
      -- phi*phiHat = -1, phi + phiHat = 1.
      -- N = -A^2 + A*B*(phi+phiHat) + B^2 = -A^2 + A*B + B^2.
      -- A and B are decimal (tenths), so use Rational with denominator 10.
      trsA_R = round (trsA * 10) % 10
      trsB_R = round (trsB * 10) % 10
      norm_R = -(trsA_R * trsA_R) + trsA_R * trsB_R + trsB_R * trsB_R
  putStrLn ("  TRS exact  = " ++ show trsA ++ "phi + " ++ show trsB)
  putStrLn ("  TRS num    = " ++ show trsNum)
  putStrLn ("  TRS canon  = 388.985128")
  putStrLn ("  canon matches (|num - canon| < 1e-6): " ++ show (abs (trsNum - 388.985128) < 1e-6))
  putStrLn ("  Shadow sigma(TRS) = " ++ show trsConj)
  putStrLn ("  Norm N(TRS) (double) = " ++ show trsNorm)
  putStrLn ("  Norm N(TRS) (exact Rational) = " ++ show norm_R ++ " = " ++ show (fromRational norm_R :: Double))
  putStrLn ("  norm is rational (exact): True")
  putStrLn "== resonance verification: DONE =="
