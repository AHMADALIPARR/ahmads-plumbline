-- SPDX-License-Identifier: AGPL-3.0-only
module Main where
import Pueir.DemonHole
import Pueir.Circuit (toQASM)
import System.Environment (getArgs)
import Control.Monad (unless)
import System.Exit (die)
import Data.Either (isLeft)

main :: IO ()
main = do
  args <- getArgs
  case args of
    [golden,out] -> do
      n1 <- either die pure (buildDemonHole (DemonParams 1 2 0) 1)
      asm <- either die pure (toQASM "demonhole-n1" (demonCircuit n1))
      expected <- readFile golden
      unless (asm == expected) (die "DemonHole n=1 QASM fixture mismatch")
      n2 <- either die pure (buildDemonHole (DemonParams 1 2 0) 2)
      unless (isLeft (toQASM "demonhole-n2" (demonCircuit n2))) (die "unsupported inverse gate emitted")
      writeFile out asm
      putStrLn "QASM_EMISSION_ASSERTIONS=2"
    _ -> die "usage: emission golden.qasm generated.qasm"
