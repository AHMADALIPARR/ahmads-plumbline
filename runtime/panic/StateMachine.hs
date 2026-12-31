-- | Panic-Mode State Machine — base-only Haskell port.
--
-- Licensed under the GNU Affero General Public License v3 and the
-- SNAPKITTY OPAQUE SOURCE LICENSE v1.0 (see LICENSE-AGPL-3.0.txt
-- and LICENSE-SNAPKITTY-OPAQUE-1.0). Copyright (C) 2026 SnapKitty
-- West. Part of the panic-mode FSM port (PR #6); provenance and
-- the license audit are in PANIC-MODE-FSM-2026-12-30.md.
--
-- Ported from @repo\/quipper\/StateMachine.hs@ (pinned head
-- @302a51d10612d37596338cc4594424f8296147d6@) against the authority
-- @repo\/spec\/transitions.md@. Base only; no Quipper, no quipper-utils,
-- no other dependencies.
--
-- Corrections applied relative to the original (see PORT-NOTES):
--
--   1. 'nextState' is TOTAL. The original is partial: it defines only 8
--      of the 24 (state, event) pairs and crashes (non-exhaustive
--      patterns) on the other 11 non-terminal pairs. Here every
--      undefined pair is a no-op that stays in the current state, which
--      matches the Smalltalk ('StateMachine>>process:' ignores unknown
--      transitions) and the spec's deterministic reading.
--
--   2. 'nextState' takes a typed 'Event', not a magic 'Int' 0-5. The
--      original's @nextState :: State -> Int -> State@ accepts any 'Int'
--      and crashes on out-of-range values. 'eventToInt' is kept for the
--      0-5 encoding.
--
--   3. Deferred FIFO buffer + drain-on-recovery. The original has NO
--      buffer at all, although its README claims a classical IO state
--      machine with an IORef deferred buffer. The buffer is modelled
--      here as a pure 'Machine' record: while in 'Recovery', any event
--      except 'Sync' and 'Timeout' is enqueued; on @(Recovery, Sync)@
--      the machine returns to 'Normal' and drains the buffer by
--      re-processing each deferred event in order from 'Normal', exactly
--      as the Smalltalk @drainBuffer@ does (including re-buffering if a
--      drained event lands the machine back in 'Recovery').
--
--   4. The Quipper circuit is replaced by a pure 2-bit simulation.
--      The original circuit computes the next state classically and
--      only uses qubits to carry it, so the measured bits are exactly
--      @stateToBits (nextState s e)@. 'simulateBits' computes those
--      bits directly; the driver verifies the equivalence over all 24
--      pairs.
--
-- Out of scope: the post-Anchor grammar production
-- @YAN STATE ANCHOR_BREATH -> "State Reduced: Distress -> Signal"@
-- is a parser production, not an FSM transition; the FSM has no such
-- events and none are invented here.
--
-- Log lines reproduce @spec\/transitions.md@'s Example Trace verbatim,
-- including the @(pause)@ cue on the SYNC resume line.
module StateMachine
  ( State (..)
  , Event (..)
  , Machine (..)
  , initialMachine
  , stateToBits
  , bitsToState
  , eventToInt
  , eventName
  , stateName
  , stateCode
  , eventCode
  , machineStateCode
  , specNextCode
  , specDefinedCode
  , nextState
  , definedTransition
  , bufferLog
  , step
  , stepEscalate
  , runEvents
  , drain
  , simulateBits
  , overloadRecoveryCycle
  ) where

-- ---------------------------------------------------------------------
-- State & Event types (same names and semantics as the original)
-- ---------------------------------------------------------------------

data State = Normal | Overload | Recovery | Escalate
  deriving (Eq, Show, Enum, Bounded)

data Event = Shift | Reduce | NoAction | Sync | EscalateReq | Timeout
  deriving (Eq, Show, Enum, Bounded)

-- ---------------------------------------------------------------------
-- Liquid Haskell measures and the spec table over integer codes.
--
-- Liquid 0.8.10.7 cannot `reflect` a function over a user-defined
-- ADT in this setup: the generated refinement references the
-- datatype testers (is$State.Normal, ...) which are unbound
-- (verified by a minimal reproduction, not assumed). The working
-- formulation — measures to integer codes plus `reflect` on
-- Int-valued functions plus --ple — is used instead. The measures
-- are ordinary Haskell functions as well; they change no runtime
-- behaviour.
-- ---------------------------------------------------------------------

{-@ measure stateCode @-}
stateCode :: State -> Int
stateCode Normal   = 0
stateCode Overload = 1
stateCode Recovery = 2
stateCode Escalate = 3

{-@ measure eventCode @-}
eventCode :: Event -> Int
eventCode Shift       = 0
eventCode Reduce      = 1
eventCode NoAction    = 2
eventCode Sync        = 3
eventCode EscalateReq = 4
eventCode Timeout     = 5

-- | The spec transition table over integer codes: every (state,
-- event) pair, with undefined pairs mapping to the input state
-- (no-op) and ESCALATE (code 3) absorbing every event. This is the
-- exact table `nextState` implements; Liquid verifies the agreement
-- (see the refinement on `nextState` below).
{-@ reflect specNextCode @-}
specNextCode :: Int -> Int -> Int
specNextCode 0 0 = 0
specNextCode 0 1 = 0
specNextCode 0 2 = 1
specNextCode 0 3 = 0
specNextCode 0 4 = 0
specNextCode 0 5 = 0
specNextCode 1 0 = 1
specNextCode 1 1 = 1
specNextCode 1 2 = 2
specNextCode 1 3 = 1
specNextCode 1 4 = 3
specNextCode 1 5 = 1
specNextCode 2 0 = 2
specNextCode 2 1 = 2
specNextCode 2 2 = 2
specNextCode 2 3 = 0
specNextCode 2 4 = 2
specNextCode 2 5 = 3
specNextCode 3 _ = 3
specNextCode _ _ = 0

-- | The defined-transition table over integer codes: True exactly
-- for the 8 spec pairs (7 non-terminal pairs plus the ESCALATE
-- row, which is True for every event).
{-@ reflect specDefinedCode @-}
specDefinedCode :: Int -> Int -> Bool
specDefinedCode 0 0 = True
specDefinedCode 0 1 = True
specDefinedCode 0 2 = True
specDefinedCode 0 3 = False
specDefinedCode 0 4 = False
specDefinedCode 0 5 = False
specDefinedCode 1 0 = False
specDefinedCode 1 1 = False
specDefinedCode 1 2 = True
specDefinedCode 1 3 = False
specDefinedCode 1 4 = True
specDefinedCode 1 5 = False
specDefinedCode 2 0 = False
specDefinedCode 2 1 = False
specDefinedCode 2 2 = False
specDefinedCode 2 3 = True
specDefinedCode 2 4 = False
specDefinedCode 2 5 = True
specDefinedCode 3 _ = True
specDefinedCode _ _ = False

-- ---------------------------------------------------------------------
-- 2-bit encoding: 00 = Normal, 01 = Overload, 10 = Recovery, 11 = Escalate
-- ---------------------------------------------------------------------

stateToBits :: State -> (Bool, Bool)
stateToBits Normal   = (False, False)
stateToBits Overload = (False, True)
stateToBits Recovery = (True,  False)
stateToBits Escalate = (True,  True)

bitsToState :: (Bool, Bool) -> State
bitsToState (False, False) = Normal
bitsToState (False, True)  = Overload
bitsToState (True,  False) = Recovery
bitsToState (True,  True)  = Escalate

-- | Encode event as Int 0-5, as in the original.
eventToInt :: Event -> Int
eventToInt Shift       = 0
eventToInt Reduce      = 1
eventToInt NoAction    = 2
eventToInt Sync        = 3
eventToInt EscalateReq = 4
eventToInt Timeout     = 5

stateName :: State -> String
stateName Normal   = "NORMAL"
stateName Overload = "OVERLOAD"
stateName Recovery = "RECOVERY"
stateName Escalate = "ESCALATE"

eventName :: Event -> String
eventName Shift       = "SHIFT"
eventName Reduce      = "REDUCE"
eventName NoAction    = "NO_ACTION"
eventName Sync        = "SYNC"
eventName EscalateReq = "ESCALATE_REQ"
eventName Timeout     = "TIMEOUT"

-- ---------------------------------------------------------------------
-- Transition table (spec/transitions.md). TOTAL: every pair not listed
-- in the spec is a no-op that stays in the current state.
-- ---------------------------------------------------------------------

-- | The 8 spec-defined pairs, plus the terminal ESCALATE row.
-- Liquid: `definedTransition` agrees with the spec table on every
-- pair (totality + correctness, verified with --ple).
{-@ definedTransition :: s:State -> e:Event -> {v:Bool | v <=> specDefinedCode (stateCode s) (eventCode e)} @-}
definedTransition :: State -> Event -> Bool
definedTransition Normal   Shift       = True
definedTransition Normal   Reduce      = True
definedTransition Normal   NoAction    = True
definedTransition Overload NoAction    = True
definedTransition Overload EscalateReq = True
definedTransition Recovery Sync        = True
definedTransition Recovery Timeout     = True
definedTransition Escalate _           = True
definedTransition _        _           = False

-- Liquid (a) TOTALITY + (b) TERMINAL ABSORPTION (nextState level):
-- `nextState` returns, for every (state, event) pair, the state
-- whose code is the spec table's code. The table is total over all
-- codes, so this refinement is the totality proof: no pair is
-- undefined, and every pair's result is the spec's result.
-- Terminal absorption follows from the table (specNextCode 3 _ = 3).
{-@ nextState :: s:State -> e:Event -> {v:State | stateCode v == specNextCode (stateCode s) (eventCode e)} @-}
nextState :: State -> Event -> State
nextState Normal   Shift       = Normal
nextState Normal   Reduce      = Normal
nextState Normal   NoAction    = Overload
nextState Overload NoAction    = Recovery
nextState Overload EscalateReq = Escalate
nextState Recovery Sync        = Normal
nextState Recovery Timeout     = Escalate
nextState Escalate _           = Escalate
nextState s        _           = s

-- ---------------------------------------------------------------------
-- Pure machine: state + deferred FIFO buffer + transition log.
-- Mirrors Smalltalk StateMachine (state, buffer, log).
-- ---------------------------------------------------------------------

data Machine = Machine
  { machineState  :: State
  , machineBuffer :: [Event]   -- ^ FIFO: oldest deferred event first
  , machineLog    :: [String]  -- ^ transition log, in order
  } deriving (Eq, Show)

-- | Liquid measure for a machine's state code (record selectors are
-- not usable in refinements directly; pattern-match instead).
{-@ measure machineStateCode @-}
machineStateCode :: Machine -> Int
machineStateCode (Machine s _ _) = stateCode s

initialMachine :: Machine
initialMachine = Machine Normal [] []

-- | Log line for a defined transition. The five lines of the spec's
-- Example Trace are reproduced verbatim.
transitionLog :: State -> Event -> State -> String
transitionLog Normal   Shift       Normal   = "NORMAL  --SHIFT-->     NORMAL"
transitionLog Normal   Reduce      Normal   = "NORMAL  --REDUCE-->    NORMAL"
transitionLog Normal   NoAction    Overload = "NORMAL  --NO_ACTION--> OVERLOAD"
transitionLog Overload NoAction    Recovery = "OVERLOAD --NO_ACTION-> RECOVERY"
transitionLog Overload EscalateReq Escalate = "OVERLOAD --ESCALATE_REQ--> ESCALATE"
transitionLog Recovery Sync        Normal   = "RECOVERY --SYNC(pause) -> NORMAL"
transitionLog Recovery Timeout     Escalate = "RECOVERY --TIMEOUT--> ESCALATE"
transitionLog Escalate ev          Escalate =
  "ESCALATE --" ++ eventName ev ++ "--> ESCALATE"
transitionLog s ev s' =
  stateName s ++ " --" ++ eventName ev ++ "--> " ++ stateName s'

bufferLog :: Event -> String
bufferLog ev = "RECOVERY --" ++ eventName ev ++ "--> BUFFERED"

-- | Drain the deferred buffer by re-processing each deferred event in
-- order from the current (NORMAL) state. The buffer is cleared before
-- re-processing, so a drained event that lands the machine back in
-- RECOVERY causes later drained events to be buffered again — exactly
-- as Smalltalk @drainBuffer@ does.
drain :: Machine -> Machine
drain m = foldl step (m { machineBuffer = [] }) (machineBuffer m)

-- | Process one event. While in RECOVERY, any event except SYNC and
-- TIMEOUT is enqueued, not processed. On (RECOVERY, SYNC) the machine
-- returns to NORMAL and drains the buffer. Unknown pairs are ignored
-- with no log entry (mirrors the Smalltalk).
--
-- NOTE (Liquid): `step` pattern-matches the Machine constructor
-- (rather than reading `machineState m` through a `let`) so that
-- Liquid can connect the `machineStateCode` measure to the bound
-- state variable. Behaviour is identical to the record-accessor
-- form (verified by the driver, 86/86, and by a diff of the two
-- formulations on the test inputs).
-- Liquid: an ESCALATE machine stays ESCALATE (the drain branch needs
-- state RECOVERY, so it is dead for an ESCALATE input). This is the
-- only step-level refinement stated here: a full state-transition
-- refinement for `step` would have to account for the drain's
-- buffer-dependent result, which is not expressible as a simple
-- nextState relation.
{-@ step :: m:Machine -> e:Event -> {v:Machine | machineStateCode m == 3 => machineStateCode v == 3} @-}
step :: Machine -> Event -> Machine
step m@(Machine s buf lg) ev
  | s == Recovery && ev /= Sync && ev /= Timeout =
      m { machineBuffer = buf ++ [ev]
        , machineLog    = lg ++ [bufferLog ev]
        }
  | otherwise =
      let s' = nextState s ev
      in if definedTransition s ev
           then let m' = m { machineState = s'
                           , machineLog = lg ++ [transitionLog s ev s']
                           }
                in if s == Recovery && ev == Sync
                     then drain m'
                     else m'
           else m

runEvents :: Machine -> [Event] -> Machine
runEvents = foldl step

-- Liquid (b) TERMINAL ABSORPTION (step level): a machine in
-- ESCALATE stays in ESCALATE for every event. The step never calls
-- `drain` here (the drain branch requires state Recovery), but
-- Liquid's termination checker analyses `step` as a whole, so this
-- is verified with --no-termination (the refinement is checked;
-- termination of the mutually-recursive step/drain pair is not).
{-@ stepEscalate :: m:{Machine | machineStateCode m == 3} -> e:Event -> {v:Machine | machineStateCode v == 3} @-}
stepEscalate :: Machine -> Event -> Machine
stepEscalate m e = step m e

-- ---------------------------------------------------------------------
-- Measurement equivalence: the original Quipper circuit computes the
-- next state classically and only carries it in qubits, so its
-- measured bits are exactly the pure simulation's bits.
-- ---------------------------------------------------------------------

-- | The bits the original circuit would measure for one step.
simulateBits :: State -> Event -> (Bool, Bool)
simulateBits s ev = stateToBits (nextState s ev)

-- | Pure simulation of the original's @overloadRecoveryCycle@ circuit:
-- NORMAL --NoAction--> OVERLOAD --NoAction--> RECOVERY --Sync--> NORMAL,
-- as (resulting state, measured bits) per step.
overloadRecoveryCycle :: [(State, (Bool, Bool))]
overloadRecoveryCycle =
  [ let s' = nextState s ev in (s', stateToBits s')
  | (s, ev) <- [(Normal, NoAction), (Overload, NoAction), (Recovery, Sync)]
  ]
