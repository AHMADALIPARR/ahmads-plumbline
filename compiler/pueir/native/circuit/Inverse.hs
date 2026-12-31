-- Native reverse_geometry semantics (PUEIR-002 section 4,
-- corrected in PUEIR-005).
-- Haskell base only.
--
-- RECOVERED MEANING (not inferred from the name). `reverse_geometry`
-- does NOT exist in Quipper 0.9.0.0 (grep over the local Hackage
-- mirror tarballs: quipper-language, quipper-libraries, quipper-utils,
-- quipper-tools, quipper-cabal — zero occurrences) and is an UNBOUND
-- identifier in the repo (used twice in DemonHole.hs, defined nowhere).
-- The closest documented Quipper operation is `reverse_generic`
-- (Quipper/Internal/Generic.hs, quipper-language 0.9.0.0), which
-- reverses a circuit-generating function via:
--   reverse_encapsulated (Monad.hs:1800) = swap input/output bindings
--     and reverse_bcircuit
--   reverse_circuit (Circuit.hs:514) = swap arities and reverse_gatelist
--   reverse_gatelist (Circuit.hs:510) = reverse (map gate_reverse gates)
--   reverse_gatetype (Printing.hs:1267) = the gate's stored inverse;
--     a gate with no inverse ERRORS ("gate <n> is not reversible").
-- So the documented meaning is: REVERSE ORDER + PER-GATE INVERSION,
-- with a typed failure for non-reversible gates. List reversal alone
-- is NOT quantum inversion, and this module does not report it as such.
--
-- CORRECTION (PUEIR-005 section 6): the PUEIR-002 return field
-- NATIVE_REVERSE_GEOMETRY_VERIFIED=YES overstated the domain. The
-- verified domain is the documented reverse_generic semantics on the
-- supported gate set below. reverse_geometry itself is unbound
-- upstream, so no equivalence to it is claimed or can be verified.
-- The supported domain is: self-inverse H/X/Y/Z/CNOT/CZ/SWAP/Toffoli;
-- rotations Rx/Ry/Rz/ControlledRz/ControlledPhase (parameter negated);
-- T <-> TDagger; QFT <-> QFTInverse. S, SGate and TGate remain
-- unrepresentable (no S-dagger GateType); Measure is irreversible;
-- ControlledU has no defined inverse.
--
-- Local per-gate inverses (Quipper stores an inverse name per gate):
--   self-inverse: Hadamard, PauliX, PauliY, PauliZ, CNOT, CZ, SWAP,
--     Toffoli (gate unchanged)
--   rotations: Rx, Ry, Rz, ControlledRz, ControlledPhase
--     (parameter negated)
--   T <-> TDagger (PUEIR-005: T-dagger = T^7, verified by
--     state-vector fixtures; the PUEIR-002 gap is closed)
--   QFT <-> QFTInverse (swapped)
--   unrepresentable: S, SGate, TGate (no S-dagger GateType)
--   irreversible: Measure (rejected)
--   undefined: ControlledU (no local inverse semantics)
module Inverse where

import Circ (CircError (..))
import Quipper.Circuit (Circuit (..))
import Quipper.Gates (Gate (..), GateError (..), GateType (..))

-- | Adjoint of one gate. Fails with a typed error where the local
-- GateType enum cannot represent the inverse.
invertGate :: Gate -> Either CircError Gate
invertGate g = case gateType g of
  Hadamard -> Right g
  PauliX -> Right g
  PauliY -> Right g
  PauliZ -> Right g
  S -> Left (CircUnsupported "S has no inverse GateType (S-dagger is not in the local enum)")
  T -> Right g { gateType = TDagger }
  TDagger -> Right g { gateType = T }
  SGate -> Left (CircUnsupported "SGate has no inverse GateType")
  TGate -> Left (CircUnsupported "TGate has no inverse GateType")
  Rx -> negateParam g
  Ry -> negateParam g
  Rz -> negateParam g
  CNOT -> Right g
  CZ -> Right g
  SWAP -> Right g
  Toffoli -> Right g
  Measure -> Left (CircUnsupported "Measure is irreversible and has no inverse")
  ControlledU -> Left (CircUnsupported "ControlledU has no defined inverse in the local model")
  ControlledRz -> negateParam g
  ControlledPhase -> negateParam g
  QFT -> Right g { gateType = QFTInverse }
  QFTInverse -> Right g { gateType = QFT }
  where
    negateParam g' = case parameter g' of
      Just p -> Right g' { parameter = Just (-p) }
      Nothing -> Left (CircGate (missingParam (gateType g')))
    missingParam Rx = MissingParameter Rx
    missingParam Ry = MissingParameter Ry
    missingParam Rz = MissingParameter Rz
    missingParam ControlledRz = MissingParameter ControlledRz
    missingParam ControlledPhase = MissingParameter ControlledPhase
    missingParam t = UnexpectedParameter t

-- | Lower one gate to supported native primitives (PUEIR-003
-- lowering, reused here for the corrected DemonHole counts and the
-- v2 serialization of inverse gates). TDagger lowers to 7 T gates
-- (T-dagger = T^7, exact matrix equality, not up-to-global-phase);
-- every other gate lowers to itself. The lowered gates keep the
-- original gate's id; lowerCircuit renumbers them sequentially.
-- The Rz(-pi/4) alternative for T-dagger is NOT used: T =
-- exp(i*pi/8) * Rz(pi/4), so that lowering is only valid up to a
-- global phase exp(-i*pi/8).
lowerGate :: Gate -> [Gate]
lowerGate g = case gateType g of
  TDagger -> [g { gateType = T } | _ <- [1 .. 7 :: Int]]
  _ -> [g]

-- | Lower a whole circuit to primitives, renumbering gate ids
-- sequentially from 1 in emission order. Wires and circuit id are
-- unchanged. Logical gate count and lowered primitive gate count
-- are therefore reported separately (see DemonHoleCirc.hs).
lowerCircuit :: Circuit -> Circuit
lowerCircuit c = c { gates = zipWith (\i g -> g { gateId = i }) [1 ..] (concatMap lowerGate (gates c)) }

-- | Inverse of a circuit: reverse the gate order and invert each
-- gate (Quipper's reverse_gatelist). Fails if any gate is not
-- invertible. Wire order and circuit id are unchanged.
inverseCircuit :: Circuit -> Either CircError Circuit
inverseCircuit c = do
  gs <- mapM invertGate (reverse (gates c))
  return c { gates = gs }

-- | Plain list reversal (local reverseCircuit semantics). This is NOT
-- quantum inversion; it is provided only so the DemonHole unscramble
-- (which reverses the scramble gate list) can be named honestly.
-- See DemonHoleCirc.hs for why the unscramble uses this and not
-- inverseCircuit (the scramble contains T gates).
reverseOnlyCircuit :: Circuit -> Circuit
reverseOnlyCircuit c = c { gates = reverse (gates c) }

-- | Circuit composition as gate-list concatenation (in emission order).
composeCircuits :: Circuit -> Circuit -> Circuit
composeCircuits c1 c2 = c1 { gates = gates c1 ++ gates c2 }
