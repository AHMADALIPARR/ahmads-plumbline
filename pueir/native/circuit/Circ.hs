-- Native circuit-construction algebra (PUEIR-002 section 2).
-- Haskell base only. The smallest compatible replacement for the
-- consumed Quipper Circ interface, over the existing local types
-- (Quipper.Gates / Quipper.Circuit / Quipper.Turing). It is a
-- CONSTRUCTION algebra: it builds validated typed Circuit records.
-- It does not execute quantum semantics and does not claim full
-- Quipper compatibility. Compatibility is established only for the
-- interface actually consumed by the SYK and DemonHole sources.
--
-- Consumed interface recovered from the sources (grep-verified):
--   Circ a            (circuit-building computation)
--   Qubit             (here: a Word32 qubit index, not a quantum value)
--   return / >>= / fmap   (pure values, sequential composition, mapping)
--   gate_H, gate_X, gate_Y, gate_Z, gate_T, gate_RZ (gate application)
--   controlled_phase  (two-qubit controlled phase; PUEIR-005: emits
--     the native ControlledPhase gate, diag(1,1,1,e^{i theta}))
--   qmultigate "CNOT" (named multi-qubit gate)
--   swap              (two-qubit swap)
--   reverse_geometry  (see Inverse.hs; NOT part of this module:
--                      it does not exist in Quipper 0.9.0.0)
--   comment           (annotation)
--   error "..."       (unequal registers; here: typed CircError)
--   forM_ / mapM_ / sequence_ (base; already available, not redefined)
module Circ where

import Data.Word (Word32, Word16)
import Quipper.Circuit (Circuit (..), CircuitError (..), Wire (..), validateCircuit)
import Quipper.Gates (Gate (..), GateError, GateType (..), WireType (..), validateGate, wireTypeCode)

-- | Typed failure for circuit construction. Reuses the existing
-- error types; CircUnsupported covers operations the local model
-- cannot represent (see Inverse.hs).
data CircError
  = CircGate GateError
  | CircCircuit CircuitError
  | CircRegisterMismatch Int Int
  | CircUnsupported String
  deriving (Eq, Show)

-- | Explicit construction state. Gate and wire ids are allocated
-- deterministically in emission/allocation order. Comments are
-- metadata: (gate count at emission time, text).
data CircState = CircState
  { csNextGate :: Word32
  , csGates :: [Gate]
  , csWires :: [Wire]
  , csNextWire :: Word32
  , csNotes :: [(Word32, String)]
  } deriving (Eq, Show)

emptyCircState :: CircState
emptyCircState = CircState
  { csNextGate = 1
  , csGates = []
  , csWires = []
  , csNextWire = 1
  , csNotes = []
  }

-- | A circuit-building computation: state in, either a typed failure
-- or a value and the updated state out.
newtype Circ a = Circ { runCirc :: CircState -> Either CircError (a, CircState) }

instance Functor Circ where
  fmap f (Circ g) = Circ $ \s -> case g s of
    Left e -> Left e
    Right (a, s') -> Right (f a, s')

instance Applicative Circ where
  pure a = Circ $ \s -> Right (a, s)
  (Circ gf) <*> (Circ ga) = Circ $ \s -> case gf s of
    Left e -> Left e
    Right (f, s') -> case ga s' of
      Left e -> Left e
      Right (a, s'') -> Right (f a, s'')

instance Monad Circ where
  return = pure
  (Circ g) >>= f = Circ $ \s -> case g s of
    Left e -> Left e
    Right (a, s') -> runCirc (f a) s'

-- | Fresh wire allocation. Wire ids start at 1 (canonical contract:
-- id 0 is invalid). The wire is recorded in the state; its id is
-- returned for use as a qubit index in gate emission.
freshWire :: WireType -> Word16 -> Circ Word32
freshWire wt bw = Circ $ \s ->
  let wid = csNextWire s
      w = Wire wid (wireTypeCode wt) bw False False
  in Right (wid, s { csWires = csWires s ++ [w], csNextWire = wid + 1 })

-- | Gate emission. The gate is validated before it is recorded;
-- a validation failure propagates as a typed CircGate error and
-- nothing is emitted.
emitGate :: GateType -> [Word32] -> [Word32] -> Maybe Double -> Circ ()
emitGate gt cs ts p = Circ $ \s ->
  let g = Gate (csNextGate s) gt cs ts p
  in case validateGate g of
    Left e -> Left (CircGate e)
    Right _ -> Right ((), s { csGates = csGates s ++ [g], csNextGate = csNextGate s + 1 })

-- | Annotation emission. A comment records its position (the number
-- of gates emitted so far) and its text. It allocates no qubit,
-- emits no gate, and changes no gate ordering.
emitComment :: String -> Circ ()
emitComment txt = Circ $ \s ->
  Right ((), s { csNotes = csNotes s ++ [(fromIntegral (length (csGates s)), txt)] })

-- | Register validation. Unequal register lengths fail with a typed
-- error (the source uses Haskell `error`, which crashes).
validateRegisters :: [Word32] -> [Word32] -> Circ ()
validateRegisters d sh = Circ $ \s ->
  if length d == length sh
    then Right ((), s)
    else Left (CircRegisterMismatch (length d) (length sh))

-- | Run a sub-computation on the current state, return the gates it
-- emitted, and ROLL BACK the state (the caller re-emits them in
-- whatever order it needs). This is how the DemonHole unscramble
-- obtains the scramble's gates without executing them twice.
captureCirc :: Circ a -> Circ (a, [Gate])
captureCirc (Circ g) = Circ $ \s -> case g s of
  Left e -> Left e
  Right (a, s') ->
    let emitted = drop (length (csGates s)) (csGates s')
    in Right ((a, emitted), s)

-- | Consumed gate applications (the Quipper names the sources use,
-- mapped onto the local GateType enum).
gateH, gateX, gateY, gateZ, gateT :: Word32 -> Circ ()
gateH q = emitGate Hadamard [] [q] Nothing
gateX q = emitGate PauliX [] [q] Nothing
gateY q = emitGate PauliY [] [q] Nothing
gateZ q = emitGate PauliZ [] [q] Nothing
gateT q = emitGate T [] [q] Nothing

gateRZ :: Double -> Word32 -> Circ ()
gateRZ theta q = emitGate Rz [] [q] (Just theta)

-- | The consumed controlled_phase (PUEIR-005 section 1, recovered
-- convention). Emits the native ControlledPhase gate
-- (diag(1,1,1,e^{i theta}) on control, target), NOT ControlledRz.
-- The PUEIR-002 adapter mapped controlled_phase to ControlledRz;
-- that mapping is SUPERSEDED: ControlledRz(theta) multiplies |10>
-- by e^{-i theta/2} and |11> by e^{i theta/2}, while
-- ControlledPhase(theta) leaves |10> unchanged and multiplies |11>
-- by e^{i theta}, and no parameter rescaling makes them equal
-- (see Semantics.applyControlledPhase and the non-equivalence
-- check in the PUEIR-005 driver). The source call order is
-- (angle, control, target): TFD calls controlled_phase (beta/2)
-- qL qR, WormholeCoupling calls controlled_phase mu qL qR.
controlledPhase :: Double -> Word32 -> Word32 -> Circ ()
controlledPhase theta qc qt = emitGate ControlledPhase [qc] [qt] (Just theta)

cnotGate :: Word32 -> Word32 -> Circ ()
cnotGate qc qt = emitGate CNOT [qc] [qt] Nothing

swapGate :: Word32 -> Word32 -> Circ ()
swapGate q1 q2 = emitGate SWAP [] [q1, q2] Nothing

-- | Finalize: build the Circuit record from the construction state
-- and validate it. Returns the value, the circuit, and the comments.
execCirc :: Word32 -> Circ a -> Either CircError (a, Circuit, [(Word32, String)])
execCirc cid (Circ g) = case g emptyCircState of
  Left e -> Left e
  Right (a, s) ->
    let c = Circuit cid (csGates s) (csWires s)
    in case validateCircuit c of
      Left e -> Left (CircCircuit e)
      Right _ -> Right (a, c, csNotes s)

-- | Build a circuit from a computation, discarding the value.
buildCircuit :: Word32 -> Circ () -> Either CircError (Circuit, [(Word32, String)])
buildCircuit cid c = case execCirc cid c of
  Left e -> Left e
  Right (_, circ, notes) -> Right (circ, notes)
