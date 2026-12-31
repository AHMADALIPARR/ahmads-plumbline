-- SOVEREIGN LEVIATHAN NODE LICENSE
-- License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where
import Data.Char (ord)
import OmegaSeal (encodeField)
import OmegaNonRecursive (stageOK)
import Sha256 (sha256Hex)
import System.Environment (getArgs)
import System.Exit (die)
import Text.Read (readMaybe)

decimal :: String -> Bool
decimal s = case (readMaybe s :: Maybe Integer) of
  Just n -> show n == s && n > 0 && n <= 2147483647
  _ -> False

main :: IO ()
main = do
  args <- getArgs
  case args of
    [d,e,c,o,r,fixture,q,w,out] | decimal d && decimal e && decimal r -> do
      fx <- readFile fixture
      qraw <- readFile q
      vraw <- readFile w
      case (lines qraw, lines vraw) of
        (claim:vb:reason:proof, [epoch,op,ab,result,evidenceEpoch])
          | claim == c && epoch == e && evidenceEpoch == e && op == o
          , (vb == "1" && reason == "PROOF" && not (null proof)) ||
            (vb == "0" && reason `elem` ["CONTRADICTORY","QUARANTINED","NOT_ENTAILED"] && null proof)
          , (ab == "1" && result == "true") || (ab == "0" && result == "false")
          -> do
            let payload = concatMap encodeField ["PLUMBLINE-005-EVIDENCE",d,e,c,o,r,sha256Hex (map ord fx),qraw,vraw]
                digest = sha256Hex (map ord payload)
                accepted = stageOK True (vb == "1") (ab == "1")
                wire = concatMap encodeField ["PLUMBLINE-004A",d,e,digest,vb,ab,if accepted then "1" else "0"]
            writeFile (out ++ "/payload") payload
            writeFile (out ++ "/wire") wire
            putStrLn (unwords [digest,vb,ab,if accepted then "1" else "0"])
        _ -> die "live evidence shape or context mismatch"
    _ -> die "usage: bind DATUM EPOCH CLAIM OP REWARD FIXTURE QA5 VORTEX OUTPUT"
