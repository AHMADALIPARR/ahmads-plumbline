-- DemonHole recursion through the native Circ algebra
-- (PUEIR-002 section 7, corrected in PUEIR-005 section 2).
-- Haskell base only.
--
-- Binds the existing DemonHole recursive construction
-- (src/AhmadsPlumbline/DemonHole.hs) to the native Circ algebra.
-- Gate ordering, register subdivision, base-case behavior, coupling
-- coefficients and recursive depth follow the source exactly.
--
-- UNSCRAMBLE SEMANTICS (two versions, both preserved):
--   HISTORICAL (demonholeCirc, demonholeGates): the source calls
--   reverse_geometry, which does not exist in Quipper 0.9.0.0; the
--   closest documented operation (reverse_generic) reverses order AND
--   inverts each gate. The historical implementation re-emits the
--   scramble gates in REVERSE ORDER only (the semantics executed in
--   Phase 14). It is preserved as a reference and is NOT reported
--   as quantum inversion.
--   CORRECTED (demonholeCircCorrected, demonholeGatesCorrected):
--   PUEIR-005 closes the T-dagger gap (TDagger is now a native
--   GateType), so the unscramble is the section-4 inverse: reverse
--   order AND invert each gate (T -> TDagger). The corrected
--   version is verified by state-vector fixtures (scramble followed
--   by its inverse restores the input state). The historical gate
--   counts are NOT modified: inversion is 1:1 in gate count, so
--   the corrected circuit has the same counts as the historical one
--   (see the recurrence below); only the lowered primitive counts
--   differ (each TDagger lowers to 7 T gates).
module DemonHoleCirc where

import Data.Word (Word32)
import Circ (Circ (..), CircError (..), CircState (..), buildCircuit,
             captureCirc, cnotGate, emitComment, emitGate, emptyCircState,
             freshWire, gateH, gateRZ, gateT, runCirc, swapGate,
             validateRegisters)
import Inverse (invertGate)
import Quipper.Circuit (Circuit)
import Quipper.Gates (Gate (..), WireType (..))

-- | Elementary 2-qubit GJW entangler: CNOT, RZ theta, CNOT.
-- Source: gjw_entangler theta qD qSH.
gjwCirc :: Rational -> Word32 -> Word32 -> Circ ()
gjwCirc theta qD qSH = do
  cnotGate qD qSH
  gateRZ (fromRational theta) qSH
  cnotGate qD qSH

-- | Recursive SYK fast-scrambler. Source: scramble_register.
--   scramble [] = []; scramble [_] = []
--   scramble (q1:q2:qs) = H q1; CNOT q1 q2; T q2;
--                          scramble (q2:qs); scramble (q1:qs)
scrambleCirc :: [Word32] -> Circ ()
scrambleCirc [] = return ()
scrambleCirc [_] = return ()
scrambleCirc (q1 : q2 : qs) = do
  gateH q1
  cnotGate q1 q2
  gateT q2
  scrambleCirc (q2 : qs)
  scrambleCirc (q1 : qs)

-- | Recursive Wormhole Entropy Channel. Source: invoke_demon_hole_rec.
-- Base N=1: gjw (g*beta) then SWAP. Recursive: split, scramble both,
-- recurse into sub-throats, cross-couple with g/n per pair, unscramble.
-- The Bool selects the unscramble: False = historical plain reversal
-- (preserved reference), True = corrected section-4 inverse.
demonholeRec :: Bool -> Rational -> Rational -> [Word32] -> [Word32] -> Circ ()
demonholeRec _ _ _ [] [] = return ()
demonholeRec _ g beta [qD] [qSH] = do
  gjwCirc (g * beta) qD qSH
  swapGate qD qSH
demonholeRec corrected g beta qD qSH = do
  let n = length qD
      half = n `div` 2
      (dL, dR) = splitAt half qD
      (sL, sR) = splitAt half qSH
  scrambleCirc qD
  scrambleCirc qSH
  demonholeRec corrected g beta dL sL
  demonholeRec corrected g beta dR sR
  mapM_ (\(qd, qsh) -> gjwCirc (g / fromIntegral n) qd qsh) (zip qD qSH)
  -- Unscramble: reverse-order re-emission of the scramble gates.
  -- Historical: plain reversal (reemit). Corrected: section-4
  -- inverse (invert each gate, T -> TDagger) via emitInverted.
  (_, scD) <- captureCirc (scrambleCirc qD)
  (_, scS) <- captureCirc (scrambleCirc qSH)
  if corrected
    then mapM_ emitInverted (reverse scD ++ reverse scS)
    else mapM_ reemit (reverse scD ++ reverse scS)
  where
    reemit gt = emitGate (gateType gt) (controlQubits gt) (targetQubits gt) (parameter gt)
    emitInverted gt = case invertGate gt of
      Left e -> Circ (\_ -> Left e)
      Right g' -> emitGate (gateType g') (controlQubits g') (targetQubits g') (parameter g')

-- | The DemonHole program: allocate D then SH, validate, comment,
-- recurse, comment. Shared by demonholeCirc (validated) and
-- demonholeGates (unvalidated gate list). The Bool selects the
-- unscramble: False = historical plain reversal, True = corrected
-- section-4 inverse.
demonholeProgram :: Bool -> Rational -> Rational -> Int -> Circ ()
demonholeProgram corrected g beta n = do
  dRegs <- mapM (const (freshWire Qubit 1)) [1 .. n]
  sRegs <- mapM (const (freshWire Qubit 1)) [1 .. n]
  validateRegisters dRegs sRegs
  emitComment "--- BEGIN AHMADS PLUMBLINE: DEMON HOLE U_DH ---"
  demonholeRec corrected g beta dRegs sRegs
  emitComment "--- END AHMADS PLUMBLINE: STATE TRANSFERRED TO SHADOW HORIZON ---"

-- | Main entry point (HISTORICAL reference). Source:
-- ahmad_plumbline_udh. Allocates the boundary register D and the
-- shadow-horizon register SH (fresh wires, D first, then SH),
-- validates the registers, emits the BEGIN/END comments, runs the
-- recursion with the HISTORICAL plain-reversal unscramble, and
-- returns the validated circuit with its comments. Unequal registers
-- fail with a typed error (the source crashes with Haskell `error`).
-- Wire ids start at 1 (canonical contract); gate qubit indices are
-- the wire ids, so D = [1..n], SH = [n+1..2n].
demonholeCirc :: Rational -> Rational -> Int -> Either CircError (Circuit, [(Word32, String)])
demonholeCirc g beta n
  | n < 0 = Left (CircUnsupported "negative register size")
  | otherwise = buildCircuit 1 (demonholeProgram False g beta n)

-- | Corrected entry point (PUEIR-005 section 2). Identical to
-- demonholeCirc except the unscramble is the section-4 inverse
-- (reverse order AND invert each gate, T -> TDagger). The
-- historical gate counts are unchanged (inversion is 1:1); only
-- the lowered primitive counts differ.
demonholeCircCorrected :: Rational -> Rational -> Int -> Either CircError (Circuit, [(Word32, String)])
demonholeCircCorrected g beta n
  | n < 0 = Left (CircUnsupported "negative register size")
  | otherwise = buildCircuit 1 (demonholeProgram True g beta n)

-- | Run the program without final validation and return the emitted
-- gates. Used to verify the N=0 fixture (0 gates): the validated
-- finalization rejects an empty circuit as EmptyCircuit, which is
-- the original validateCircuit rule, not a DemonHole defect.
demonholeGates :: Rational -> Rational -> Int -> Either CircError [Gate]
demonholeGates g beta n
  | n < 0 = Left (CircUnsupported "negative register size")
  | otherwise = case runCirc (demonholeProgram False g beta n) emptyCircState of
      Left e -> Left e
      Right (_, s) -> Right (csGates s)

-- | Unvalidated gate list for the CORRECTED circuit.
demonholeGatesCorrected :: Rational -> Rational -> Int -> Either CircError [Gate]
demonholeGatesCorrected g beta n
  | n < 0 = Left (CircUnsupported "negative register size")
  | otherwise = case runCirc (demonholeProgram True g beta n) emptyCircState of
      Left e -> Left e
      Right (_, s) -> Right (csGates s)

-- | Gate-count recurrence, derived from the implementation (not fitted):
--   S(0) = S(1) = 0; S(n) = 3 + 2*S(n-1) for n >= 2
--     (scramble emits 3 gates then recurses on two (n-1)-lists)
--   G(0) = 0; G(1) = 4 (gjw 3 + SWAP 1)
--   G(n) = 4*S(n) + G(floor(n/2)) + G(ceil(n/2)) + 3*n for n >= 2
--     (scramble D + scramble SH + recurse left + recurse right +
--      cross-couple n pairs x 3 gates + unscramble D + unscramble SH)
-- Values: S = 0,0,3,9,21,45,...; G = 0,4,26,75,148,296,...
scrambleCount :: Int -> Int
scrambleCount 0 = 0
scrambleCount 1 = 0
scrambleCount n = 3 + 2 * scrambleCount (n - 1)

demonholeCount :: Int -> Int
demonholeCount 0 = 0
demonholeCount 1 = 4
demonholeCount n =
  4 * scrambleCount n
    + demonholeCount (n `div` 2)
    + demonholeCount (n - n `div` 2)
    + 3 * n
