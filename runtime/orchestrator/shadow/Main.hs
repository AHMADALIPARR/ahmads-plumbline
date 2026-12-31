module Main where

import Control.Monad (forM_)
import Data.Either (isLeft)
import Data.List (inits)
import System.Environment (getArgs)
import System.Exit (die, exitFailure)
import Data.Ratio ((%))
import qualified Pueir.ExactAlgebra as E
import Shadow

half :: E.Qsqrt2
half = E.qFromRational (1 % 2)

joint :: Int -> Int -> Bool -> Bool -> State -> Either String E.Qsqrt2
joint first second a b v = do
  (_, projected) <- projectZ first a v
  (p, _) <- projectZ second b projected
  pure p

main :: IO ()
main = do
  args <- getArgs
  path <- case args of
    [p] -> pure p
    _ -> die "usage: shadow-check path/to/shadow_operator.qasm"
  src <- readFile path
  ops <- either die pure (parseQasm src)
  let units = takeWhile isUnitary ops
      isUnitary (Measure _ _) = False
      isUnitary _ = True
      invSqrt2 = E.cFromQsqrt2 E.sqrt2Inv
      finalExpected = [invSqrt2, E.cZero, invSqrt2, E.cZero]
      expectedProbs = [half, E.qZero, half, E.qZero]
      outcomes = [(False,False),(False,True),(True,False),(True,True)]
  bell <- either die pure (runExact (basis 0) (take 2 units))
  final <- either die pure (runExact (basis 0) units)
  probs <- either die pure (probabilities final)
  forward <- either die pure (traverse (\(b1,b0) -> joint 1 0 b1 b0 final) outcomes)
  backward <- either die pure (traverse (\(b1,b0) -> joint 0 1 b0 b1 final) outcomes)
  let replaceLine old new = unlines . map (\l -> if l == old then new else l) . lines
      cases =
        [ ("frozen QASM sequence", ops == expected)
        , ("five unitaries; two measurements", length units == 5 && length ops == 7)
        , ("mirror Bell state", bell == E.bellPlus)
        , ("mirror entanglement determinant", determinant bell == Right (E.cFromRational (1 % 2)))
        , ("mirror normalization", normSq bell == E.qOne)
        , ("shadow product state", final == finalExpected)
        , ("shadow separability determinant zero", determinant final == Right E.cZero)
        , ("final normalization", normSq final == E.qOne)
        , ("exact joint Born probabilities", probs == expectedProbs)
        , ("subject c0 always zero", E.qAdd (probs !! 1) (probs !! 3) == E.qZero)
        , ("twin c1 equally likely", E.qAdd (probs !! 2) (probs !! 3) == half)
        , ("measurement order q1 then q0", forward == expectedProbs)
        , ("reverse order same joint distribution", backward == expectedProbs)
        , ("total measurement probability one", foldr E.qAdd E.qZero probs == E.qOne)
        , ("reject unnormalized measurement", isLeft (probabilities (replicate 4 E.cZero)))
        , ("reject invalid measured index", isLeft (projectZ 2 True final))
        , ("reject invalid unitary index", isLeft (applyExact final (H 2)))
        , ("reject identical control and target", isLeft (applyExact final (CX 0 0)))
        , ("reject measurement as unitary", isLeft (applyExact final (Measure 0 0)))
        , ("reject incorrect state dimension", isLeft (applyExact [] (H 0)))
        , ("reject changed CZ", isLeft (parseQasm (replaceLine "cz q[0], q[1];" "cx q[0], q[1];" src)))
        , ("reject changed register", isLeft (parseQasm (replaceLine "qreg q[2];" "qreg q[3];" src)))
        , ("reject reversed measurement order", isLeft (parseQasm (replaceLine "measure q[1] -> c[1];" "measure q[0] -> c[0];" src)))
        , ("reject unknown appended operation", isLeft (parseQasm (src ++ "\nx q[0];\n")))
        ]
      identityChecks =
        [ ("H0-CZ-H0 equals CX1,0 on basis " ++ show k,
            runExact (basis k) shadow == runExact (basis k) [CX 1 0])
        | k <- indices ] ++
        [ ("shadow involution on basis " ++ show k,
            runExact (basis k) (shadow ++ shadow) == Right (basis k))
        | k <- indices ]
      numericChecks =
        [ ("exact/numeric parity basis " ++ show k ++ " prefix " ++ show (length prefix),
            parity k prefix == Right True)
        | k <- indices, prefix <- inits units ]
      allChecks = cases ++ identityChecks ++ numericChecks
  forM_ allChecks $ \(label, ok) ->
    putStrLn ((if ok then "PASS " else "FAIL ") ++ label)
  putStrLn "BASIS_ORDER=c1c0"
  putStrLn "EXPECTED_DISTRIBUTION=00:1/2,01:0,10:1/2,11:0"
  putStrLn ("OBSERVED_EXACT_PROBABILITIES=" ++ show probs)
  putStrLn ("CHECKS=" ++ show (length (filter snd allChecks)) ++ "/" ++ show (length allChecks))
  if and (map snd allChecks) then pure () else exitFailure
