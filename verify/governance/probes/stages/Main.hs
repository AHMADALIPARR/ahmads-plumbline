-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where
import qualified OmegaField as F
import qualified OmegaPoly as P
import qualified OmegaResonance as R
import qualified OmegaPrimeMask as M
import qualified OmegaBoundary as L
import qualified OmegaPirtm as T
import qualified OmegaQuantum as Q
import qualified OmegaPaper as A

out :: Show a => String -> a -> IO ()
out key value = putStrLn (key ++ "\t" ++ show value)
main :: IO ()
main = do
  out "S1.D1.fieldElem(p)" (F.unFieldElem (F.fieldElem F.fieldModulus))
  out "S1.D1.FieldElem(p)" (F.unFieldElem (F.FieldElem F.fieldModulus))
  out "S1.D1.fieldNeg(FieldElem(p+1))" (F.fieldNeg (F.FieldElem (F.fieldModulus+1)))
  out "S1.D3.pow(2,-1)" (F.fieldPow (F.fieldElem 2) (-1))
  out "S1.D3.pow(0,-1)" (F.fieldPow F.fieldZero (-1))
  let raw = P.polyFromCoeffs [F.fieldOne,F.fieldZero]
  out "S2.DP1.degree([1,0])" (P.polyDegree raw)
  out "S2.DP1.degree(zero)" (P.polyDegree P.polyZero)
  out "S2.DP2.cancel" (P.polyToCoeffs (P.polyAdd (P.polyFromCoeffs [F.fieldOne,F.fieldOne]) (P.polyFromCoeffs [F.fieldNeg F.fieldOne,F.fieldNeg F.fieldOne])))
  out "S2.DP3.mul([],[])" (P.polyToCoeffs (P.polyMul P.polyZero P.polyZero))
  out "S2.DP3.mul([],[1,1])" (P.polyToCoeffs (P.polyMul P.polyZero (P.polyFromCoeffs [F.fieldOne,F.fieldOne])))
  out "S3.D1.fromLattice(48,0)" (R.fromLattice 48 0)
  out "S3.D2.wordToField(p)" (R.wordToField (R.ResonanceWord R.goldilocksPrime))
  out "S3.D2.wordFromField(127)" (R.wordFromField 127)
  out "S3.D2.wordToField(127)" (R.wordToField (R.ResonanceWord 127))
  out "S3.D2.wordClass(127)" (R.wordClass (R.ResonanceWord 127))
  out "S3.D3.pack(96,0)" (R.packWord 96 0)
  out "S4.CPM1.set64" (M.setPrime 64 M.emptyMask)
  out "S4.CPM1.clear64" (M.clearPrime 64 M.fullMask)
  out "S4.CPM2.prime64" (M.primeValue 64)
  out "S4.CPM3.full_product" (M.maskProduct M.fullMask)
  out "S4.CPM3.full_product_mod_128" (M.maskProduct M.fullMask `mod` (2^(128::Int)))
  out "S4.CPM0.stage_mask" (M.maskBits M.stageMask)
  out "S4.CPM0.mask(3)" (M.maskValue M.stageMask 3)
  out "S5.DBL1.from_index12288" (L.latticeFromIndex 12288)
  out "S5.DBL1.mk(48,0)" (L.mkLatticeElement 48 0)
  out "S5.DBL2.apply_invalid" (L.urefApply (L.LatticeElement 48 0) 0)
  out "S5.DBL3.certificate" L.latticeCertificate
  out "S5.DBL5.apply_mask2048" (L.urefApply (L.LatticeElement 0 0) 2048)
  out "S6.D1.perm_transposition" (T.lowerTensorOp 3 (T.Permute 0 1 [1,0,2]))
  out "S6.D1.perm_cycle" (T.lowerTensorOp 3 (T.Permute 0 1 [2,0,1]))
  out "S6.D2.perm_other_input_out" (T.lowerTensorOp 3 (T.Permute 2 0 [2,0,1]))
  out "S6.D3.scalar_zero" (T.lowerTensorOp 3 (T.ScalarMul 0 1 0))
  out "S6.D3.scalar_collision" (T.lowerTensorOp 3 (T.ScalarMul 0 2 3))
  out "S6.D4.contract" (T.lowerTensorOp 3 (T.Contract 0 1 2 1))
  out "S6.D6.bad_index" (T.lowerTensorOp 3 (T.MatMul 9 1 2))
  out "S6.D7.clamp_axis" (T.lowerTensorOp 3 (T.Contract 0 1 2 100))
  out "S6.D9.reshape_program" (T.lowerProgram (T.PirtnProgram 3 [T.Reshape 0 [1]]) >>= T.requireNonEmpty)
  out "S6.D10.mul" (T.lowerTensorOp 3 (T.MatMul 0 1 2))
  out "S6.D10.add" (T.lowerTensorOp 3 (T.Add 0 1 2))
  out "S8.DQFT1.qft2" (Q.qftGates 2 0)
  out "S8.DQPE1.qpe2" (Q.qpeGates 2 2)
  out "S8.DGROVER1.grover2" (Q.groverGates 2 1)
  out "S8.DSHOR1.shor4_equals_qpe2" (Q.shorGates 4 == Q.qpeGates 2 2)
  out "S8.DCORE2.rotation_collision" (map Q.goldilocksValue [Q.QRotation 0 0.0011,Q.QRotation 0 0.0019])
  out "S8.DCORE2.rotation_overflow" (Q.goldilocksValue (Q.QRotation 0 1e30))
  out "S12.D3.export" (A.exportCircuitTheorem "DUMMY" 2 2)
