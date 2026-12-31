-- | PUEIR-003 T-dagger algebra.
-- Base only. No Quipper import.
--
-- CONVENTION, NOT RECOVERED ORIGINAL FUNCTIONALITY: the repository
-- defines no T-gate matrix anywhere. Gates.hs and Turing.go define
-- only the gate *names* and codes (T = 5, TGate = 7). The matrix
-- convention used here is the standard one, explicitly identified
-- as an adopted convention:
--   T = diag(1, exp(i*pi/4)),  S = diag(1, i),  Z = diag(1, -1)
--   T-dagger = diag(1, exp(-i*pi/4))
-- Phases are carried exactly as integer exponents k mod 8 of
-- exp(i*k*pi/4); no floating point is used in any identity check.
-- S and SGate, T and TGate are distinct constructors in the source;
-- no matrix in the repo distinguishes them, so both map to the same
-- phase here, recorded as a convention.
--
-- reverse_geometry: no definition exists in the repository (only a
-- Quipper import in DemonHole.hs). The semantics used here are the
-- standard circuit-reversal laws, verified algebraically on the
-- supported gate set below; they are not claimed to be Quipper's
-- source definition.
module Pueir3.Phase
  ( Phase (..)
  , phaseAdd
  , phaseNeg
  , phasePow
  , Diag2 (..)
  , diagIdentity
  , diagMul
  , diagPow
  , diagInv
  , tDiag
  , sDiag
  , zDiag
  , gatePhaseDiag
  , invertGate
  , invertCircuit
  , gateKey
  ) where

import Data.Word (Word32)

import Pueir.Types

-- | exp(i*k*pi/4), k normalised to 0..7.
newtype Phase = Phase { phaseOf :: Int } deriving (Eq, Show)

mkPhase :: Int -> Phase
mkPhase k = Phase (k `mod` 8)

phaseAdd :: Phase -> Phase -> Phase
phaseAdd (Phase a) (Phase b) = mkPhase (a + b)

phaseNeg :: Phase -> Phase
phaseNeg (Phase a) = mkPhase (-a)

phasePow :: Phase -> Int -> Phase
phasePow (Phase a) n = mkPhase (a * n)

-- | A 2x2 diagonal unitary, diag(phase k0, phase k1).
data Diag2 = Diag2 Phase Phase deriving (Eq, Show)

diagIdentity :: Diag2
diagIdentity = Diag2 (mkPhase 0) (mkPhase 0)

diagMul :: Diag2 -> Diag2 -> Diag2
diagMul (Diag2 a0 a1) (Diag2 b0 b1) =
  Diag2 (phaseAdd a0 b0) (phaseAdd a1 b1)

diagPow :: Diag2 -> Int -> Diag2
diagPow (Diag2 a0 a1) n = Diag2 (phasePow a0 n) (phasePow a1 n)

diagInv :: Diag2 -> Diag2
diagInv (Diag2 a0 a1) = Diag2 (phaseNeg a0) (phaseNeg a1)

-- | T = diag(1, exp(i*pi/4)); S = diag(1, i); Z = diag(1, -1).
tDiag, sDiag, zDiag :: Diag2
tDiag = Diag2 (mkPhase 0) (mkPhase 1)
sDiag = Diag2 (mkPhase 0) (mkPhase 2)
zDiag = Diag2 (mkPhase 0) (mkPhase 4)

-- | Diagonal phase of a phase gate, if it is one. Rz/Rx/Ry are
-- parameterised rotations, not fixed phases, so they are Nothing
-- here; their inverses are handled by parameter negation in
-- invertGate, not by phase arithmetic.
gatePhaseDiag :: GateType -> Maybe Diag2
gatePhaseDiag T = Just tDiag
gatePhaseDiag TGate = Just tDiag
gatePhaseDiag S = Just sDiag
gatePhaseDiag SGate = Just sDiag
gatePhaseDiag PauliZ = Just zDiag
gatePhaseDiag PauliX = Nothing
gatePhaseDiag PauliY = Nothing
gatePhaseDiag _ = Nothing

-- | The inverse of a single gate, as a gate (possibly flagged
-- inverse). Left means the gate has no defined inverse in the
-- supported set: measurement and reset are irreversible, and
-- ControlledU / QFT / QFTInverse have no parameter semantics
-- recorded in the repo to invert.
invertGate :: Gate -> Either String Gate
invertGate g
  | gateInverse g = Right g { gateInverse = False }
  | otherwise =
      case gateType g of
        Hadamard -> Right g
        PauliX -> Right g
        PauliY -> Right g
        PauliZ -> Right g
        CNOT -> Right g
        CZ -> Right g
        SWAP -> Right g
        Toffoli -> Right g
        T -> Right g { gateInverse = True }
        TGate -> Right g { gateInverse = True }
        S -> Right g { gateInverse = True }
        SGate -> Right g { gateInverse = True }
        Rz -> Right g { parameter = fmap negate (parameter g) }
        Rx -> Right g { parameter = fmap negate (parameter g) }
        Ry -> Right g { parameter = fmap negate (parameter g) }
        ControlledRz -> Right g { parameter = fmap negate (parameter g) }
        Measure -> Left "invertGate: Measure is irreversible"
        ControlledU -> Left "invertGate: ControlledU has no recorded parameter semantics"
        QFT -> Left "invertGate: QFT inverse is QFTInverse, not a single-gate flag"
        QFTInverse -> Left "invertGate: QFTInverse inverse is QFT, not a single-gate flag"

-- | reverse_geometry on a gate list: reverse order, invert each
-- gate. Gate ids are preserved here; the caller reassigns them.
invertCircuit :: [Gate] -> Either String [Gate]
invertCircuit gs = fmap reverse (mapM invertGate gs)

-- | A gate's identity for law checking, ignoring its id.
gateKey :: Gate -> (GateType, [Word32], [Word32], Maybe Rational, Bool)
gateKey g =
  (gateType g, controlQubits g, targetQubits g, parameter g, gateInverse g)
