-- | PUEIR-003 inverse-gate lowering.
-- Base only. The PUEIR-001 kernel (parser, evaluator, circuit
-- infrastructure) is preserved untouched; this module only adds
-- a lowering on top of its typed circuits.
--
-- Two representations, explicitly versioned:
--   v1 (pueir-003-v1): inverse gates carried as Gate.gateInverse,
--       the PUEIR-001 representation. Valid in the typed kernel,
--       NOT Go-serializable.
--   v2 (pueir-003-v2): lowered primitive gates only. Every gate is
--       a supported native primitive with no inverse flag.
--
-- Lowering is exact matrix equality, not up-to-global-phase:
--   T-dagger = T^7, so one T-dagger gate becomes seven T gates.
--   S-dagger = S^3, so one S-dagger gate becomes three S gates.
--   Rz(-theta) is the exact inverse of Rz(theta): one gate, with
--       the parameter negated.
--   H, CNOT, CZ, SWAP, Toffoli, Pauli X/Y/Z are self-inverse.
-- The Rz alternative (T-dagger as Rz(-pi/4)) is NOT used here:
-- T = exp(i*pi/8) * Rz(pi/4), so that lowering is only valid up
-- to a global phase exp(-i*pi/8), and it is recorded as such, not
-- silently substituted.
-- Logical gate count and logical depth are preserved separately
-- from lowered gate count and lowered primitive depth; neither is
-- silently altered.
module Pueir3.Lowering
  ( Representation (..)
  , LoweredCircuit (..)
  , lowerGate
  , lowerCircuit
  ) where

import Data.Word (Word32)

import Pueir.Circuit (circuitDepth)
import Pueir.Types

data Representation = RepV1Inverse | RepV2Lowered deriving (Eq, Show)

data LoweredCircuit = LoweredCircuit
  { loweredCircuit :: Circuit
  , representationVersion :: String
  , logicalGateCount :: Int
  , loweredGateCount :: Int
  , logicalDepth :: Word32
  , loweredDepth :: Word32
  } deriving (Eq, Show)

-- | Lower one gate to primitive gates. The gate id is preserved on
-- the first emitted gate; the caller reassigns all ids.
lowerGate :: Gate -> Either String [Gate]
lowerGate g
  | not (gateInverse g) = Right [g]
  | otherwise =
      case gateType g of
        T -> Right (replicate 7 (g { gateInverse = False }))
        TGate -> Right (replicate 7 (g { gateInverse = False }))
        S -> Right (replicate 3 (g { gateInverse = False }))
        SGate -> Right (replicate 3 (g { gateInverse = False }))
        Rz -> Right [g { gateInverse = False, parameter = fmap negate (parameter g) }]
        Rx -> Right [g { gateInverse = False, parameter = fmap negate (parameter g) }]
        Ry -> Right [g { gateInverse = False, parameter = fmap negate (parameter g) }]
        ControlledRz -> Right [g { gateInverse = False, parameter = fmap negate (parameter g) }]
        -- Self-inverse gates should never arrive flagged, but if
        -- one does, its inverse is itself.
        Hadamard -> Right [g { gateInverse = False }]
        PauliX -> Right [g { gateInverse = False }]
        PauliY -> Right [g { gateInverse = False }]
        PauliZ -> Right [g { gateInverse = False }]
        CNOT -> Right [g { gateInverse = False }]
        CZ -> Right [g { gateInverse = False }]
        SWAP -> Right [g { gateInverse = False }]
        Toffoli -> Right [g { gateInverse = False }]
        Measure -> Left "lowerGate: Measure has no inverse"
        ControlledU -> Left "lowerGate: ControlledU has no recorded inverse"
        QFT -> Left "lowerGate: QFT has no single-gate inverse"
        QFTInverse -> Left "lowerGate: QFTInverse has no single-gate inverse"

-- | Lower a whole circuit. Fresh sequential gate ids from 1.
-- The logical circuit is returned unchanged in spirit: only ids
-- are reassigned, and the inverse flag is expanded.
lowerCircuit :: Circuit -> Either String LoweredCircuit
lowerCircuit c = do
  lowered <- concat <$> mapM lowerGate (gates c)
  let reassigned =
        zipWith (\g i -> g { gateId = fromIntegral i }) lowered [1 :: Int ..]
      loweredC = c { gates = reassigned }
  Right
    LoweredCircuit
      { loweredCircuit = loweredC
      , representationVersion = "pueir-003-v2"
      , logicalGateCount = length (gates c)
      , loweredGateCount = length reassigned
      , logicalDepth = circuitDepth c
      , loweredDepth = circuitDepth loweredC
      }
