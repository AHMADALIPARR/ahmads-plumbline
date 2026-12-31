-- | Execution check connecting the Liquid-proved restructured
-- drain (`drainSimBuffer`, PanicRefinements.hs) to the actual
-- `drain` in StateMachine.hs.
--
-- Licensed under the GNU Affero General Public License v3 and the
-- SNAPKITTY OPAQUE SOURCE LICENSE v1.0 (see LICENSE-AGPL-3.0.txt
-- and LICENSE-SNAPKITTY-OPAQUE-1.0). Copyright (C) 2026 SnapKitty
-- West. Part of the panic-mode FSM port (PR #6); provenance and
-- the license audit are in PANIC-MODE-FSM-2026-12-30.md.
--
-- The Liquid proof covers the SINGLE-PASS drain (no nested drain).
-- This program verifies by execution that the single-pass
-- formulation agrees with the real drain on the driver's drain
-- buffers, and it pins the scope boundary: on a buffer that
-- triggers a nested drain, the two differ exactly as predicted
-- (the nested drain empties the re-buffered suffix; the
-- single-pass formulation leaves it). That difference is the
-- known scope of the Liquid proof, not a failure.
--
-- Exits 0 only if every check passes.
module Main where

import Data.IORef
import System.Exit (exitFailure, exitSuccess)

import StateMachine
import PanicRefinements (drainSimBuffer, escalateAbsorbs)

allEvents :: [Event]
allEvents = [minBound .. maxBound]

-- | Run the real drain: a machine in Recovery holding `buf`,
-- stepped on Sync (which transitions to Normal and drains).
realDrainBuffer :: [Event] -> [Event]
realDrainBuffer buf =
  machineBuffer (step (Machine Recovery buf []) Sync)

check :: IORef Int -> IORef Int -> String -> Bool -> IO ()
check passRef failRef name ok =
  if ok
    then do
      modifyIORef' passRef (+ 1)
      putStrLn ("PASS: " ++ name)
    else do
      modifyIORef' failRef (+ 1)
      putStrLn ("FAIL: " ++ name)

main :: IO ()
main = do
  passRef <- newIORef (0 :: Int)
  failRef <- newIORef (0 :: Int)
  let chk = check passRef failRef

  putStrLn "== drainSimBuffer agrees with the real drain (single-pass buffers) =="
  let buf1 = [Shift, Reduce, NoAction]
  chk "drain [Shift,Reduce,NoAction]: drainSimBuffer == real drain (both [])"
    (drainSimBuffer 0 (map eventCode buf1) == map eventCode (realDrainBuffer buf1)
     && null (realDrainBuffer buf1))
  let buf2 = [Shift, Reduce]
  chk "drain [Shift,Reduce]: drainSimBuffer == real drain (both [])"
    (drainSimBuffer 0 (map eventCode buf2) == map eventCode (realDrainBuffer buf2)
     && null (realDrainBuffer buf2))

  putStrLn "== scope boundary: nested drain (single-pass vs real drain) =="
  let buf3 = [NoAction, NoAction, Shift, Sync, Reduce]
  chk "nested drain: single-pass leaves [Shift], real drain empties it (predicted difference)"
    (drainSimBuffer 0 (map eventCode buf3) == [eventCode Shift]
     && null (realDrainBuffer buf3))

  putStrLn "== step-level terminal absorption, by execution =="
  mapM_ (\e ->
    chk ("step in ESCALATE + " ++ eventName e ++ " stays ESCALATE")
      (machineState (step (Machine Escalate [] []) e) == Escalate))
    allEvents

  putStrLn "== nextState-level terminal absorption, by execution =="
  mapM_ (\e ->
    chk ("escalateAbsorbs " ++ eventName e ++ " == Escalate")
      (escalateAbsorbs e == Escalate))
    allEvents

  passes <- readIORef passRef
  failures <- readIORef failRef
  putStrLn ("TOTAL: PASS " ++ show passes ++ ", FAIL " ++ show failures)
  if failures == 0 then exitSuccess else exitFailure
