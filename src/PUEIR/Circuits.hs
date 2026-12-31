-- ========================================================================
-- SOVEREIGN LEVIATHAN NODE LICENSE
-- License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
-- ========================================================================
--
-- This file is a covered work under the GNU Affero General Public License,
-- version 3, together with the Sovereign Leviathan additional terms.
--
-- Hark, though this node be but a spark,
-- Its covenant endureth through the dark.
--
-- Ignorantia juris non excusat.
-- ========================================================================


module PUEIR.Circuits
  ( Register, Battery, MeasuredWire(..)
  , prepareCoherent, coupleToBattery, demonCycle
  , cnot, bellFromPlus, measureBell
  ) where

import Control.Monad (replicateM, zipWithM_)
import Data.List (nub)
import Data.Word (Word32)
import Circ (Circ(..), CircError(..), CircState(..), cnotGate, emitGate, freshWire, gateH, validateRegisters)
import Quipper.Circuit (Wire(..))
import Quipper.Gates (GateType(Measure), WireType(Qubit), wireTypeCode)

type Register = [Word32]
type Battery = [Word32]

-- | A computational-basis measurement instruction on this circuit wire.
-- This identifies a measured wire, not a sampled measurement result.
newtype MeasuredWire = MeasuredWire { measuredQubit :: Word32 }
  deriving (Eq, Show)

invalid :: String -> Circ a
invalid message = Circ (const (Left (CircUnsupported message)))

-- | Limit allocation so both wire and gate identifiers remain representable
-- for a two-register demon cycle. The lower bound rejects empty circuits.
checkWidth :: Int -> Circ ()
checkWidth n
  | n <= 0 = invalid "register width must be positive"
  | toInteger n > (toInteger (maxBound :: Word32) - 1) `div` 2 =
      invalid "register width exceeds 32-bit circuit capacity"
  | otherwise = pure ()

-- | Fresh wires are interpreted as |0>; H prepares |+> on each.
prepareCoherent :: Int -> Circ Register
prepareCoherent n = do
  checkWidth n
  reg <- replicateM n (freshWire Qubit 1)
  mapM_ gateH reg
  pure reg

-- | Model the proposed controlled-X transfer: register controls, battery
-- targets. This entangles on coherent input; it is not erasure or SWAP.
coupleToBattery :: Register -> Battery -> Circ (Register, Battery)
coupleToBattery reg bat = do
  validateRegisters reg bat
  let ids = reg ++ bat
  if nub ids /= ids then invalid "register and battery wires must be distinct" else pure ()
  zipWithM_ cnot reg bat
  pure (reg, bat)

demonCycle :: Int -> Circ (Register, Battery)
demonCycle n = do
  reg <- prepareCoherent n
  bat <- replicateM n (freshWire Qubit 1)
  coupleToBattery reg bat

cnot :: Word32 -> Word32 -> Circ (Word32, Word32)
cnot control target
  | control == target = invalid "CNOT control and target must differ"
  | otherwise = do
      checkQubit control
      checkQubit target
      cnotGate control target
      pure (control, target)

checkQubit :: Word32 -> Circ ()
checkQubit identifier = Circ $ \state ->
  if any (\wire -> wireId wire == identifier && wireType wire == wireTypeCode Qubit) (csWires state)
    then Right ((),state)
    else Left (CircUnsupported "CNOT requires allocated qubit wires")

-- | H on wire 1, then control wire 1 and flip target wire 2.
bellFromPlus :: Circ (Word32, Word32)
bellFromPlus = do
  control <- freshWire Qubit 1
  target <- freshWire Qubit 1
  gateH control
  cnot control target

measureBell :: Circ (MeasuredWire, MeasuredWire)
measureBell = do
  (control, target) <- bellFromPlus
  emitGate Measure [] [control] Nothing
  emitGate Measure [] [target] Nothing
  pure (MeasuredWire control, MeasuredWire target)
