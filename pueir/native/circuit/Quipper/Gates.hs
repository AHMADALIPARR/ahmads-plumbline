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
module Quipper.Gates where

import Data.Word (Word16, Word32)
import GHC.Generics (Generic)

-- | Gate type enumeration matching Turing.go GateType constants.
-- PUEIR-005: TDagger (code 20) and ControlledPhase (code 21) are
-- native additions, appended after QFTInverse so all existing codes
-- are unchanged. TDagger is the adjoint of T (T-dagger = T^7,
-- verified by state-vector fixtures in the PUEIR-005 driver).
-- ControlledPhase is the recovered consumed controlled_phase
-- convention (diag(1,1,1,e^{i theta}), control first, target
-- second, angle first in the source call); it is NOT ControlledRz
-- (see Semantics.hs for the explicit non-equivalence check).
-- The Go codes live in go/gates_ext.go (local extension, not a
-- repo code); Turing.go itself is untouched.
data GateType
  = Hadamard
  | PauliX
  | PauliY
  | PauliZ
  | S
  | T
  | SGate
  | TGate
  | Rx
  | Ry
  | Rz
  | CNOT
  | CZ
  | SWAP
  | Toffoli
  | Measure
  | ControlledU
  | ControlledRz
  | QFT
  | QFTInverse
  | TDagger
  | ControlledPhase
  deriving (Eq, Show, Enum, Bounded, Generic)

-- | Numeric code matching the Go iota values.
gateTypeCode :: GateType -> Word16
gateTypeCode = fromIntegral . fromEnum

-- | Inverse mapping. Returns Nothing for unknown codes.
fromGateTypeCode :: Word16 -> Maybe GateType
fromGateTypeCode n
  | n <= fromIntegral (fromEnum (maxBound :: GateType)) = Just (toEnum (fromIntegral n))
  | otherwise = Nothing

-- | Wire type matching Turing.go WireType.
data WireType = Qubit | Classical | Mixed
  deriving (Eq, Show, Enum, Bounded, Generic)

wireTypeCode :: WireType -> Word16
wireTypeCode = fromIntegral . fromEnum

fromWireTypeCode :: Word16 -> Maybe WireType
fromWireTypeCode n
  | n <= fromIntegral (fromEnum (maxBound :: WireType)) = Just (toEnum (fromIntegral n))
  | otherwise = Nothing

-- | Error codes for gate construction and validation.
-- PUEIR-002 section 5 (canonical contract, isolated copy only):
-- InvalidGateId is new; the original had no gate-id rule.
data GateError
  = UnknownGateCode Word16
  | InvalidControlCount Word16
  | InvalidTargetCount Word16
  | MissingParameter GateType
  | UnexpectedParameter GateType
  | InvalidGateId Word32
  deriving (Eq, Show)

-- | A typed quantum gate. Control and target lists are explicit.
data Gate = Gate
  { gateId       :: Word32
  , gateType     :: GateType
  , controlQubits :: [Word32]
  , targetQubits  :: [Word32]
  , parameter    :: Maybe Double
  } deriving (Eq, Show, Generic)

-- | Validate a gate against the type rules.
-- PUEIR-002 section 5 (canonical contract, isolated copy only):
-- gate id 0 is invalid, and parameters are allowed ONLY on Rx, Ry, Rz,
-- ControlledRz, ControlledPhase and ControlledU (required on Rx, Ry, Rz,
-- ControlledRz and ControlledPhase).
-- PUEIR-005: ControlledPhase takes one control, one target and a
-- required parameter (the recovered controlled_phase convention);
-- TDagger takes one target and no parameter.
-- The original accepted a parameter on every type except Hadamard/PauliX
-- and had no gate-id rule.
validateGate :: Gate -> Either GateError ()
validateGate g = do
  checkId
  checkControls
  checkTargets
  checkParameter
  where
    checkId =
      if gateId g == 0 then Left (InvalidGateId 0) else Right ()
    checkControls =
      case gateType g of
        CNOT | length (controlQubits g) /= 1 -> Left (InvalidControlCount 1)
        CZ   | length (controlQubits g) /= 1 -> Left (InvalidControlCount 1)
        Toffoli | length (controlQubits g) /= 2 -> Left (InvalidControlCount 2)
        ControlledU | null (controlQubits g) -> Left (InvalidControlCount 1)
        ControlledRz | null (controlQubits g) -> Left (InvalidControlCount 1)
        ControlledPhase | null (controlQubits g) -> Left (InvalidControlCount 1)
        _ -> Right ()
    checkTargets =
      case gateType g of
        Measure | length (targetQubits g) /= 1 -> Left (InvalidTargetCount 1)
        SWAP | length (targetQubits g) /= 2 -> Left (InvalidTargetCount 2)
        _ | null (targetQubits g) -> Left (InvalidTargetCount 1)
        _ -> Right ()
    checkParameter =
      case (gateType g, parameter g) of
        (Rx, Nothing) -> Left (MissingParameter Rx)
        (Ry, Nothing) -> Left (MissingParameter Ry)
        (Rz, Nothing) -> Left (MissingParameter Rz)
        (ControlledRz, Nothing) -> Left (MissingParameter ControlledRz)
        (ControlledPhase, Nothing) -> Left (MissingParameter ControlledPhase)
        (Rx, Just _) -> Right ()
        (Ry, Just _) -> Right ()
        (Rz, Just _) -> Right ()
        (ControlledRz, Just _) -> Right ()
        (ControlledPhase, Just _) -> Right ()
        (ControlledU, _) -> Right ()
        (_, Just _) -> Left (UnexpectedParameter (gateType g))
        (_, Nothing) -> Right ()
