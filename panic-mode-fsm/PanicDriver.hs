-- | Check driver for the base-only panic-mode FSM port.
-- Exits 0 only if every check passes; prints PASS/FAIL counts.
--
-- Licensed under the GNU Affero General Public License v3 and the
-- SNAPKITTY OPAQUE SOURCE LICENSE v1.0 (see LICENSE-AGPL-3.0.txt
-- and LICENSE-SNAPKITTY-OPAQUE-1.0). Copyright (C) 2026 SnapKitty
-- West. Part of the panic-mode FSM port (PR #6); provenance and
-- the license audit are in PANIC-MODE-FSM-2026-12-30.md.
module Main where

import Data.IORef
import System.Exit (exitFailure, exitSuccess)

import StateMachine

allStates :: [State]
allStates = [minBound .. maxBound]

allEvents :: [Event]
allEvents = [minBound .. maxBound]

-- | The 8 spec-defined (state, event) -> next-state pairs.
specPairs :: [(State, Event, State)]
specPairs =
  [ (Normal,   Shift,       Normal)
  , (Normal,   Reduce,      Normal)
  , (Normal,   NoAction,    Overload)
  , (Overload, NoAction,    Recovery)
  , (Overload, EscalateReq, Escalate)
  , (Recovery, Sync,        Normal)
  , (Recovery, Timeout,     Escalate)
  , (Escalate, Shift,       Escalate) -- terminal row covers all events;
  ]
  -- NOTE: the terminal row (ESCALATE, *) is checked separately over
  -- all 6 events; it is listed once here only so the exhaustive table
  -- below has an entry for (Escalate, Shift).

-- | Expected next state for every pair: the spec pair if defined,
-- otherwise stay in the current state.
expectedNext :: State -> Event -> State
expectedNext s ev =
  case [ s' | (s0, e0, s') <- specPairs, s0 == s, e0 == ev ] of
    (s' : _) -> s'
    []       -> if s == Escalate then Escalate else s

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

  putStrLn "== encoding round-trip =="
  mapM_ (\s -> chk ("stateToBits/bitsToState inverse: " ++ show s)
                   (bitsToState (stateToBits s) == s)) allStates
  mapM_ (\b -> chk ("bitsToState covers bit pair: " ++ show b)
                   (stateToBits (bitsToState b) == b))
        [(False, False), (False, True), (True, False), (True, True)]
  mapM_ (\e -> chk ("eventToInt in 0..5: " ++ show e)
                   (eventToInt e >= 0 && eventToInt e <= 5)) allEvents
  chk "eventToInt is injective (gives 0..5 in order)"
    ([eventToInt e | e <- allEvents] == [0, 1, 2, 3, 4, 5])

  putStrLn "== exhaustive transition table (24 pairs) =="
  mapM_ (\s -> mapM_ (\e ->
    chk ("nextState " ++ stateName s ++ " " ++ eventName e
           ++ " == " ++ stateName (expectedNext s e))
        (nextState s e == expectedNext s e)) allEvents) allStates

  putStrLn "== buffering in RECOVERY (bare nextState stays; machine enqueues) =="
  let inRecovery = runEvents initialMachine [NoAction, NoAction]
  chk "setup: NORMAL --NoAction--> OVERLOAD --NoAction--> RECOVERY"
    (machineState inRecovery == Recovery && null (machineBuffer inRecovery))
  mapM_ (\e -> do
    let m = step inRecovery e
    chk ("RECOVERY buffers " ++ eventName e ++ " (state stays RECOVERY)")
      (machineState m == Recovery
       && machineBuffer m == [e]
       && last (machineLog m) == bufferLog e))
    [Shift, Reduce, NoAction, EscalateReq]
  mapM_ (\e -> do
    let m = step inRecovery e
    chk ("RECOVERY does not buffer " ++ eventName e)
      (null (machineBuffer m)))
    [Sync, Timeout]

  putStrLn "== example trace (spec/transitions.md) =="
  let trace = runEvents initialMachine [Shift, Shift, NoAction, NoAction, Sync]
  chk "trace SHIFT,SHIFT,NO_ACTION,NO_ACTION,SYNC ends NORMAL"
    (machineState trace == Normal)
  chk "trace log lines are the spec's Example Trace verbatim"
    (machineLog trace ==
      [ "NORMAL  --SHIFT-->     NORMAL"
      , "NORMAL  --SHIFT-->     NORMAL"
      , "NORMAL  --NO_ACTION--> OVERLOAD"
      , "OVERLOAD --NO_ACTION-> RECOVERY"
      , "RECOVERY --SYNC(pause) -> NORMAL"
      ])

  putStrLn "== buffer drain =="
  let drained = runEvents initialMachine
        [NoAction, NoAction, Shift, Reduce, NoAction, Sync]
  chk "drain: buffer empty after SYNC"
    (null (machineBuffer drained))
  chk "drain: deferred tokens re-processed in FIFO order"
    (drop (length (machineLog drained) - 3) (machineLog drained) ==
      [ "NORMAL  --SHIFT-->     NORMAL"
      , "NORMAL  --REDUCE-->    NORMAL"
      , "NORMAL  --NO_ACTION--> OVERLOAD"
      ])
  chk "drain: drained NO_ACTION moves NORMAL -> OVERLOAD (final state OVERLOAD)"
    (machineState drained == Overload)
  let drainedClean = runEvents initialMachine
        [NoAction, NoAction, Shift, Reduce, Sync]
  chk "drain (SHIFT,REDUCE only): SYNC -> NORMAL, buffer drained"
    (machineState drainedClean == Normal && null (machineBuffer drainedClean))
  chk "drain (SHIFT,REDUCE only): log ends with the two drained transitions"
    (drop (length (machineLog drainedClean) - 2) (machineLog drainedClean) ==
      [ "NORMAL  --SHIFT-->     NORMAL"
      , "NORMAL  --REDUCE-->    NORMAL"
      ])

  putStrLn "== escalation paths =="
  chk "OVERLOAD + ESCALATE_REQ -> ESCALATE"
    (machineState (runEvents initialMachine [NoAction, EscalateReq]) == Escalate)
  chk "RECOVERY + TIMEOUT -> ESCALATE"
    (machineState (runEvents initialMachine [NoAction, NoAction, Timeout]) == Escalate)

  putStrLn "== ESCALATE terminal =="
  mapM_ (\e -> chk ("ESCALATE + " ++ eventName e ++ " stays ESCALATE")
                   (nextState Escalate e == Escalate)) allEvents

  putStrLn "== measurement equivalence (24 pairs) =="
  mapM_ (\s -> mapM_ (\e ->
    chk ("measured bits == nextState bits: " ++ stateName s
           ++ " " ++ eventName e)
        (simulateBits s e == stateToBits (nextState s e))) allEvents) allStates

  putStrLn "== overload-recovery cycle =="
  chk "cycle states+bits: OVERLOAD (0,1), RECOVERY (1,0), NORMAL (0,0)"
    (overloadRecoveryCycle ==
      [ (Overload, (False, True))
      , (Recovery, (True,  False))
      , (Normal,   (False, False))
      ])

  passes <- readIORef passRef
  failures <- readIORef failRef
  putStrLn ("TOTAL: PASS " ++ show passes ++ ", FAIL " ++ show failures)
  if failures == 0 then exitSuccess else exitFailure
