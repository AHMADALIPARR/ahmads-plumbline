-- | Panic-Mode State Machine — base-only Haskell port.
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
  , nextState
  , definedTransition
  , bufferLog
  , step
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
step :: Machine -> Event -> Machine
step m ev
  | machineState m == Recovery && ev /= Sync && ev /= Timeout =
      m { machineBuffer = machineBuffer m ++ [ev]
        , machineLog    = machineLog m ++ [bufferLog ev]
        }
  | otherwise =
      let s  = machineState m
          s' = nextState s ev
      in if definedTransition s ev
           then let m' = m { machineState = s'
                           , machineLog = machineLog m ++ [transitionLog s ev s']
                           }
                in if s == Recovery && ev == Sync
                     then drain m'
                     else m'
           else m

runEvents :: Machine -> [Event] -> Machine
runEvents = foldl step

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
