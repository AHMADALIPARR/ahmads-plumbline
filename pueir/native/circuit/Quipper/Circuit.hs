-- ========================================================================
-- ; SOVEREIGN LEVIATHAN NODE LICENSE
-- ; License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
-- ; SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- ; Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
-- ; ========================================================================
-- ;
-- ; This file is a covered work under the GNU Affero General Public License,
-- ; version 3, together with the Sovereign Leviathan additional terms.
-- ;
-- ; Hark, though this node be but a spark,
-- ; Its covenant endureth through the dark.
-- ;
-- ; Ignorantia juris non excusat.
-- ; ========================================================================

{-# LANGUAGE DeriveGeneric #-}
module Quipper.Circuit where

import Data.Word (Word16, Word32)
import GHC.Generics (Generic)
import Quipper.Gates (Gate(..), WireType(..), validateGate, GateError, wireTypeCode)

-- | A wire declaration matching the Go WireDeclaration.
data Wire = Wire
  { wireId   :: Word32
  , wireType :: Word16   -- encoded WireType
  , bitWidth :: Word16
  , isInput  :: Bool
  , isOutput :: Bool
  } deriving (Eq, Show, Generic)

-- | A typed circuit. Depth is computed, not stored.
data Circuit = Circuit
  { circuitId :: Word32
  , gates     :: [Gate]
  , wires     :: [Wire]
  } deriving (Eq, Show, Generic)

-- | Circuit construction errors.
-- PUEIR-002 section 5 (canonical contract, isolated copy only):
-- InvalidWireId and InvalidCircuitId are new; the original had no
-- id-zero rule for wires or circuits.
data CircuitError
  = GateValidationFailed GateError
  | EmptyCircuit
  | DuplicateWireId Word32
  | QubitCountMismatch Word32 Word32
  | InvalidWireId Word32
  | InvalidCircuitId Word32
  | InvalidWire Word32
  deriving (Eq, Show)

-- | Compute circuit depth as the length of the longest dependency chain.
-- Simplified: depth equals the number of gates that touch the most-used qubit.
circuitDepth :: Circuit -> Word32
circuitDepth c =
  let counts = foldl countQubit [] (gates c)
      maxCount = if null counts then 0 else maximum (map snd counts)
  in fromIntegral (maxCount :: Integer)
  where
    countQubit acc g =
      let qs = controlQubits g ++ targetQubits g
      in foldl (\a q -> increment a q) acc qs
    increment [] q = [(q, 1)]
    increment ((q', n):rest) q
      | q' == q = (q', n + 1) : rest
      | otherwise = (q', n) : increment rest q

-- | Count qubits (wires with bitWidth == 1).
qubitCount :: Circuit -> Word32
qubitCount c = fromIntegral (length (filter (\w -> bitWidth w == 1) (wires c)))

-- | Count classical bits.
classicalBitCount :: Circuit -> Word32
classicalBitCount c = fromIntegral (length (filter (\w -> bitWidth w > 1) (wires c)))

-- | Validate one wire declaration (canonical contract, PUEIR-002 §5).
-- InvalidWire covers bad type / bitwidth; id 0 has its own error.
validateWire :: Wire -> Either CircuitError ()
validateWire w
  | wireId w == 0 = Left (InvalidWireId 0)
  | wireType w > 2 = Left (InvalidWire (wireId w))
  | bitWidth w == 0 = Left (InvalidWire (wireId w))
  | wireType w == wireTypeCode Qubit && bitWidth w /= 1 = Left (InvalidWire (wireId w))
  | otherwise = Right ()

-- | Validate every gate and basic structural invariants.
-- PUEIR-002 section 5 (canonical contract, isolated copy only):
-- circuit id 0 and wire id 0 are invalid (the Go format treats id 0
-- as unset for every identifier; the original Haskell side had no
-- such rule for circuits or wires).
validateCircuit :: Circuit -> Either CircuitError ()
validateCircuit c = do
  if circuitId c == 0 then Left (InvalidCircuitId 0) else Right ()
  if null (gates c) then Left EmptyCircuit else Right ()
  mapM_ (\g -> case validateGate g of
                 Left e  -> Left (GateValidationFailed e)
                 Right _ -> Right ()) (gates c)
  mapM_ validateWire (wires c)
  case findDuplicate (map wireId (wires c)) of
    Just d  -> Left (DuplicateWireId d)
    Nothing -> Right ()
  where
    -- Total duplicate detection: the first id occurring twice, in
    -- wire order. Replaces the partial `head (ids \\ nub ids)`,
    -- which crashed (Prelude.head: empty list) because the local
    -- (\\) had its operands swapped relative to Data.List (\\).
    -- PUEIR-002 section 1 repair (isolated copy only).
    findDuplicate :: Eq a => [a] -> Maybe a
    findDuplicate [] = Nothing
    findDuplicate (x:xs)
      | x `elem` xs = Just x
      | otherwise   = findDuplicate xs

-- | Append a gate if it validates.
addGate :: Circuit -> Gate -> Either CircuitError Circuit
addGate c g =
  case validateGate g of
    Left e  -> Left (GateValidationFailed e)
    Right _ -> Right c { gates = gates c ++ [g] }

-- | Identity transformation: return the circuit unchanged after validation.
identity :: Circuit -> Either CircuitError Circuit
identity c = validateCircuit c >> Right c

-- | Reverse the gate list (naive inverse for Clifford circuits).
reverseCircuit :: Circuit -> Circuit
reverseCircuit c = c { gates = reverse (gates c) }
