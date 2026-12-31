-- | PUEIR-003 canonical validation contract.
-- Base only. The existing Pueir.Circuit validator is preserved
-- untouched; this module adds the canonical contract on top of it.
--
-- Demonstrated disagreement (PUEIR-001 Phase 14, executed):
--   * Go WireDeclaration.Validate rejects wire id 0; the Haskell
--     kernel accepted it.
--   * Go QuipperGate.Validate rejects a parameter on CNOT; the
--     Haskell kernel accepted it.
-- Canonical contract (PUEIR-002 section 5): adopt the stricter Go
-- rules, because Go Turing is the binary serialization authority:
-- a record Go rejects cannot round-trip. This is a documented
-- choice, not "whichever implementation is easier": the Go rules
-- are the ones the binary format enforces, and the Haskell kernel
-- rules are preserved unchanged underneath.
module Pueir3.Canonical
  ( CanonicalError (..)
  , validateGateCanonical
  , validateCircuitCanonical
  , goSerializableGate
  , firstDuplicate
  ) where

import Data.Word (Word32)

import Pueir.Circuit (CircuitError, GateError, validateCircuit, validateGate)
import Pueir.Types

data CanonicalError
  = KernelValidationFailed CircuitError
  | KernelGateValidationFailed GateError
  | ZeroGateId
  | ZeroWireId Word32
  | ParameterNotAllowed GateType
  | EmptyCircuitCanonical
  | DuplicateWireIdCanonical Word32
  deriving (Eq, Show)

-- | Gates that may carry a parameter, per Go Turing.go Validate:
-- Rx, Ry, Rz, ControlledRz, ControlledU only.
parameterAllowed :: GateType -> Bool
parameterAllowed Rx = True
parameterAllowed Ry = True
parameterAllowed Rz = True
parameterAllowed ControlledRz = True
parameterAllowed ControlledU = True
parameterAllowed _ = False

-- | First duplicated wire id, total (no partial head on an empty
-- list). This is the total replacement for the original Circuit.hs
-- duplicate check, which crashed with Prelude.head on an empty list
-- (demonstrated in Phase 14, 40/41 driver).
firstDuplicate :: [Word32] -> Maybe Word32
firstDuplicate ids = go ids []
  where
    go [] _ = Nothing
    go (x : xs) seen
      | x `elem` seen = Just x
      | otherwise = go xs (x : seen)

validateGateCanonical :: Gate -> Either CanonicalError ()
validateGateCanonical g
  | gateId g == 0 = Left ZeroGateId
  | parameter g /= Nothing && not (parameterAllowed (gateType g)) =
      Left (ParameterNotAllowed (gateType g))
  | otherwise =
      case validateGate g of
        Left e -> Left (KernelGateValidationFailed e)
        Right () -> Right ()

validateCircuitCanonical :: Circuit -> Either CanonicalError ()
validateCircuitCanonical c
  | null (gates c) = Left EmptyCircuitCanonical
  | otherwise = do
      case firstDuplicate (map wireId (wires c)) of
        Just w -> Left (DuplicateWireIdCanonical w)
        Nothing -> Right ()
      case filter ((== 0) . wireId) (wires c) of
        (w : _) -> Left (ZeroWireId (wireId w))
        [] -> Right ()
      mapM_ validateGateCanonical (gates c)
      case validateCircuit c of
        Left e -> Left (KernelValidationFailed e)
        Right () -> Right ()

-- | A gate that the Go binary format can carry: no inverse flag
-- (no Go GateType code exists for an inverse gate), and its type
-- code is in range. Canonical validation is separate from this:
-- a v1 inverse gate is canonically valid, but not Go-serializable.
goSerializableGate :: Gate -> Bool
goSerializableGate g = not (gateInverse g)
