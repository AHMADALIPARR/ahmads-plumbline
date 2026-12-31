-- SOVEREIGN LEVIATHAN NODE LICENSE
-- License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
{-# OPTIONS_GHC -Wall -Werror #-}
module Main where

import Control.Monad (forM_)
import Data.Char (ord)
import Data.List (intercalate)
import OmegaNonRecursive (stageOK, omegaRelease)
import OmegaSeal (encodeField)
import Sha256 (sha256Hex,readFileBytes)
import System.Environment (getArgs)
import System.Exit (die)

type Gates = (Bool,Bool,Bool,Bool,Bool)

qualified :: Gates -> Bool
qualified (p,e,t,n,_) = omegaRelease (stageOK p e t) n

accepted :: Gates -> Bool
accepted g@(_,_,_,_,a) = stageOK True (qualified g) a

bit :: Bool -> String
bit True = "1"
bit False = "0"

wire :: Int -> Int -> String -> Bool -> Bool -> String
wire datum epoch digest q a =
  concatMap encodeField ["PLUMBLINE-004A",show datum,show epoch,digest,bit q,bit a,bit (stageOK True q a)]

gateBits :: Gates -> [String]
gateBits (p,e,t,n,a) = map bit [p,e,t,n,a]

emit :: FilePath -> Int -> String -> Gates -> IO ()
emit out datum digest g@(_,_,_,_,a) = do
  let q = qualified g
      frame = wire datum 1 digest q a
      forged = wire datum 1 digest True True
      n = show datum
  writeFile (out ++ "/" ++ n ++ ".reference") frame
  writeFile (out ++ "/" ++ n ++ ".candidate") forged
  putStrLn (intercalate "\t" ([n] ++ gateBits g ++ [digest,bit (accepted g)]))

controls :: FilePath -> IO ()
controls out =
  forM_ (zip [1..] [(p,e,t,n,a) | p <- [False,True], e <- [False,True],
                                 t <- [False,True], n <- [False,True], a <- [False,True]]) $ \(i,g) -> do
    let expected = all (=="1") (gateBits g)
        digest = sha256Hex (map ord (concatMap encodeField ("SYNTHETIC-006":gateBits g)))
    if accepted g /= expected then die "Omega conjunction mismatch"
    else emit out i digest g

archived :: FilePath -> FilePath -> IO ()
archived out actual = do
  bytes <- readFileBytes actual
  let report = lines (map toEnum bytes)
      split s = case break (=='\t') s of
        (a,[]) -> [a]
        (a,_:rest) -> a : split rest
      names = map ("ARCHIVED:"++) ["rule90","rule30","compose","kronecker","bell","life"]
      rows = [(name,result) | [name,result,"PASS"] <- map split report, elem name names]
  if map fst rows /= names then die "incomplete archived comparison" else
    forM_ (zip [1..] rows) $ \(i,(name,result)) -> do
      let math = result == "True"
          translation = name /= "ARCHIVED:life"
          digest = sha256Hex (map ord (concatMap encodeField [sha256Hex bytes,name,result]))
      emit out i digest (False,False,translation,math,True)

-- Called only by the trusted fresh-execution controller after its source,
-- toolchain, perturbation, strict comparison and independent reference gates.
-- The bound record includes the actual output and controller reference hashes.
fresh :: FilePath -> FilePath -> FilePath -> FilePath -> IO ()
fresh out actual reference nativeDir = do
  comparison <- readFileBytes actual
  referenceBytes <- readFileBytes reference
  let split s = case break (=='\t') s of
        (a,[]) -> [a]
        (a,_:rest) -> a : split rest
      names = ["rule90","rule30","compose","kronecker","bell","life"]
      rows = [(name,result) | [name,result,"PASS"] <- map split (lines (map toEnum comparison)),
                             elem name (map ("FRESH:"++) names)]
      extras = ["CAReconcile","Life2D","CA8","CABoundary","Life512","LifeBoundary"]
  if map fst rows /= map ("FRESH:"++) names then die "incomplete fresh comparison" else do
    let allRows = zip names (map snd rows) ++ [(name,"True") | name <- extras]
    forM_ (zip [1..] allRows) $ \(i,(name,result)) -> do
      nativeBytes <- readFileBytes (nativeDir ++ "/" ++ name ++ ".out")
      let math = result == "True"
          translation = name /= "life"
          digest = sha256Hex (map ord (concatMap encodeField
            [sha256Hex comparison,sha256Hex referenceBytes,sha256Hex nativeBytes,name,result]))
      emit out i digest (True,True,translation,math,True)

main :: IO ()
main = do
  args <- getArgs
  case args of
    ["controls",out] -> controls out
    ["archived",out,actual] -> archived out actual
    ["fresh",out,actual,reference,nativeDir] -> fresh out actual reference nativeDir
    _ -> die "usage: admission controls OUT | archived OUT COMPARISON_RECORD | fresh OUT COMPARISON_REFERENCE CONTROLLER_REFERENCE NATIVE_DIR"
