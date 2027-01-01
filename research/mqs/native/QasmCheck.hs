-- SPDX-License-Identifier: MPL-2.0
-- Adapter to existing PUEIR QASM emitter, not a new QASM compiler.
module Main where
import System.Environment(getArgs)
import System.Exit(exitFailure)
import System.IO(hPutStrLn,stderr)
import Pueir.SExpr
import Pueir.Circuit
import Pueir.Types
import Data.Word(Word32)
gate :: Word32 -> SExpr -> Either String Gate
gate i (SList [SSym "h",SInt q])|q>=0&&q<=1=Right(mkGate i Hadamard [] [fromInteger q] Nothing)
gate i (SList [SSym "x",SInt q])|q>=0&&q<=1=Right(mkGate i PauliX [] [fromInteger q] Nothing)
gate i (SList [SSym "cnot",SInt 0,SInt 1])=Right(mkGate i CNOT [0] [1] Nothing)
gate i (SList [SSym "cz",SInt 0,SInt 1])=Right(mkGate i CZ [0] [1] Nothing)
gate _ _=Left "unsupported two-qubit QASM prefix"
render :: String -> Either String String
render s=do
 e<-parseSExpr s
 case e of
  SList[SSym "circuit",SList[SSym "name",SSym "mqs-guppy"],SList[SSym "qubits",SInt 2],SList(SSym "gates":ops)]->do
   gs<-sequence(zipWith gate [1..] ops)
   let c=Circuit 1 gs [mkWire 1 0 1 True True,mkWire 2 0 1 True True]
   case validateCircuit c of
    Left err->Left(show err)
    Right()->toQASM "mqs-guppy-prefix" c
  _->Left "unsupported circuit"
main::IO ()
main=do
 xs<-getArgs
 case xs of
  [p]->do s<-readFile p;case render s of
               Left e->hPutStrLn stderr e>>exitFailure
               Right q->putStr q
  _->exitFailure
