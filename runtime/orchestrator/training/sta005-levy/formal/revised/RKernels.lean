/- SPDX-License-Identifier: AGPL-3.0-only -/

/-
  R-style diagnostic kernels for Lévy characterization checks
  Pure Lean 4 (no Mathlib). Mirrors the statistics computed by
  scripts/levy_diagnostics.R so they can be matched recursively
  against the R outputs on the same CSV records.

  Revised derivative of the frozen Ahmad Ali Parr source; see README.md.
  All real arithmetic is performed through the existing RealField
  interface from BrayAliModel.
-/

import LevyCharacterization.BrayAliModel

namespace RKernels

open BrayAli

/-- A finite list of reals (one path or one statistic across paths). -/
abbrev Vec (F : RealField) := List F.R

/-- Matrix as list of rows (paths × time steps). -/
abbrev Mat (F : RealField) := List (Vec F)

section VectorKernels

variable (F : RealField)
variable [DecidableEq F.R] [DecidableRel F.le]

/-- Sum of a vector. -/
def vecSum : Vec F → F.R
  | []      => F.zero
  | x :: xs => F.add x (vecSum xs)

/-- Length as a natural (for z-score denominator). -/
def vecLen : Vec F → Nat
  | []      => 0
  | _ :: xs => vecLen xs + 1

/-- Elementwise square. -/
def vecSquare : Vec F → Vec F
  | []      => []
  | x :: xs => F.mul x x :: vecSquare xs

/-- Elementwise product of two vectors (assumes equal length). -/
def vecHadamard : Vec F → Vec F → Vec F
  | [], _          => []
  | _, []          => []
  | x :: xs, y :: ys => F.mul x y :: vecHadamard xs ys

/-- Cumulative sum (left endpoint style: cumsum minus current). -/
def vecCumsum : Vec F → Vec F
  | []      => []
  | x :: xs =>
    let rest := vecCumsum xs
    match rest with
    | []      => [x]
    | y :: _  => x :: (List.map (F.add x) rest)

/-- Left-endpoint pre-values: cumsum shifted so Wpre_k = sum of increments before step k. -/
def vecWpre (dW : Vec F) : Vec F :=
  match dW with
  | [] => []
  | _ :: xs => F.zero :: (vecCumsum F dW).take xs.length

/-- Natural embedding by repeated addition in the existing field interface. -/
def ofNat : Nat → F.R
  | 0 => F.zero
  | n + 1 => F.add (ofNat n) F.one

/-- Mean of a non-empty vector (returns zero on empty). -/
def vecMean (v : Vec F) : F.R :=
  let n := vecLen F v
  if n = 0 then F.zero
  else F.div (vecSum F v) (ofNat F n)

/-- Sample standard deviation (Bessel's correction). -/
def vecStd (v : Vec F) : F.R :=
  let n := vecLen F v
  if n ≤ 1 then F.zero
  else
    let μ := vecMean F v
    let sq := vecSquare F (List.map (fun x => F.sub x μ) v)
    F.sqrt (F.div (vecSum F sq) (ofNat F (n - 1)))

/-- z-score of a sample mean against a hypothesized mean μ₀. -/
def zScore (v : Vec F) (μ₀ : F.R) : F.R :=
  let n := vecLen F v
  if n = 0 then F.zero
  else
    let se := F.div (vecStd F v) (F.sqrt (ofNat F n))
    if se = F.zero then F.zero
    else F.div (F.sub (vecMean F v) μ₀) se

end VectorKernels

section MatrixKernels

variable (F : RealField)
variable [DecidableEq F.R] [DecidableRel F.le]

/-- Row-wise sums. -/
def rowSums (M : Mat F) : Vec F :=
  M.map (vecSum F)

/-- Elementwise square of a matrix. -/
def matSquare (M : Mat F) : Mat F :=
  M.map (vecSquare F)

/-- Elementwise (Hadamard) product of two matrices. -/
def matHadamard (A B : Mat F) : Mat F :=
  List.zipWith (vecHadamard F) A B

/-- Quadratic variation per path: sum of squared increments. -/
def quadraticVariation (dW : Mat F) : Vec F :=
  rowSums F (matSquare F dW)

/-- Martingale transform S = sum (L ⊙ dW) per path. -/
def martingaleTransform (L dW : Mat F) : Vec F :=
  rowSums F (matHadamard F L dW)

/-- W_T per path. -/
def terminalValue (dW : Mat F) : Vec F :=
  rowSums F dW

/-- Left-endpoint integral int W dW per path. -/
def wSquaredMartingale (dW : Mat F) : Vec F :=
  dW.map fun row =>
    vecSum F (vecHadamard F (vecWpre F row) row)

end MatrixKernels

section DiagnosticKernels

variable (F : RealField)
variable [DecidableEq F.R] [DecidableRel F.le]

/-- The five core statistics computed by the R `check` function. -/
structure DiagStats where
  qvMean          : F.R
  zMeanW          : F.R
  zVarW           : F.R
  zTransform      : F.R
  zWsqMartingale  : F.R
  kurtosis        : F.R

/-- Kurtosis of the normalized increments (Gaussian = 3). -/
def incrementKurtosis (dW : Mat F) (dt : F.R) : F.R :=
  let flat := dW.flatten
  if flat.isEmpty then F.zero
  else
    let x := List.map (fun dw => F.div dw (F.sqrt dt)) flat
    let m2 := vecMean F (vecSquare F x)
    let m4 := vecMean F (vecSquare F (vecSquare F x))
    if m2 = F.zero then F.zero else F.div m4 (F.mul m2 m2)

/-- Full diagnostic kernel matching the R script. -/
def levyDiagnostics
    (dW L : Mat F) (T_end dt : F.R) : DiagStats F :=
  let W    := terminalValue F dW
  let QV   := quadraticVariation F dW
  let S    := martingaleTransform F L dW
  let S2   := wSquaredMartingale F dW
  let W2   := vecSquare F W
  { qvMean         := vecMean F QV
    zMeanW         := zScore F W F.zero
    zVarW          := zScore F W2 T_end
    zTransform     := zScore F S F.zero
    zWsqMartingale := zScore F S2 F.zero
    kurtosis       := incrementKurtosis F dW dt }

/-- Absolute value via the ordered field. -/
def abs (x : F.R) : F.R :=
  if F.le F.zero x then x else F.neg x

/-- Recursive matching predicate: two diagnostic results agree up to a tolerance. -/
def diagnosticsMatch (a b : DiagStats F) (ε : F.R) : Prop :=
  F.le (abs F (F.sub a.qvMean b.qvMean)) ε ∧
  F.le (abs F (F.sub a.zMeanW b.zMeanW)) ε ∧
  F.le (abs F (F.sub a.zVarW b.zVarW)) ε ∧
  F.le (abs F (F.sub a.zTransform b.zTransform)) ε ∧
  F.le (abs F (F.sub a.zWsqMartingale b.zWsqMartingale)) ε ∧
  F.le (abs F (F.sub a.kurtosis b.kurtosis)) ε

end DiagnosticKernels

section RecursiveMatching

variable (F : RealField)
variable [DecidableEq F.R] [DecidableRel F.le]


/-- Recursive equality check on lists of diagnostics (for multiple tags). -/
def allMatch (rs : List (DiagStats F)) (targets : List (DiagStats F)) (ε : F.R) : Prop :=
  match rs, targets with
  | [], [] => True
  | r :: rs, t :: ts => diagnosticsMatch F r t ε ∧ allMatch rs ts ε
  | _, _ => False

/-- Kernel that processes a list of (dW, L) pairs (e.g. "good" and "bad"). -/
def batchDiagnostics
    (pairs : List (Mat F × Mat F)) (T_end dt : F.R) : List (DiagStats F) :=
  pairs.map fun (dW, L) => levyDiagnostics F dW L T_end dt

/-- Statement that the Lean kernels reproduce the R results on the same data. -/
def rKernelMatch
    (pairs : List (Mat F × Mat F))
    (rResults : List (DiagStats F))
    (T_end dt ε : F.R) : Prop :=
  allMatch F (batchDiagnostics F pairs T_end dt) rResults ε

end RecursiveMatching

-- ==========================================================================
-- Supporting lemmas (pure, no Mathlib)
-- ==========================================================================

section KernelLemmas

variable (F : RealField)
variable [DecidableEq F.R] [DecidableRel F.le]

theorem vecWpre_two (a b : F.R) : vecWpre F [a,b] = [F.zero,a] := rfl

theorem vecSum_nil : vecSum F [] = F.zero := rfl

theorem vecSum_cons (x : F.R) (xs : Vec F) :
    vecSum F (x :: xs) = F.add x (vecSum F xs) := rfl

theorem quadraticVariation_empty : quadraticVariation F [] = [] := rfl

theorem matched_filter_implies_zero_drift_kernel
    (gamma L dt dW : F.R) :
    innovation_step F gamma gamma L L dt dW = dW :=
  matched_filter_zero_drift F gamma L dt dW

/-- The diagnostic kernel is deterministic: same inputs give same outputs. -/
theorem levyDiagnostics_deterministic
    (dW L : Mat F) (T_end dt : F.R) :
    levyDiagnostics F dW L T_end dt = levyDiagnostics F dW L T_end dt := rfl

end KernelLemmas


-- ==========================================================================
-- Extended kernels: path-wise operations, windowed statistics, and
-- recursive verification against the R reference implementation
-- ==========================================================================

namespace Extended

variable (F : RealField)
variable [DecidableEq F.R] [DecidableRel F.le]

/-- Non-overlapping window sums, including a final short window.
    Width zero is outside the window domain and returns the empty list. -/
def windowedQV (dW : Vec F) (win : Nat) : Vec F :=
  let rec go : Nat → Vec F → Vec F
    | 0, _ => []
    | _ + 1, [] => []
    | fuel + 1, rest =>
      vecSum F (vecSquare F (rest.take win)) :: go fuel (rest.drop win)
  if win = 0 then [] else go dW.length dW

theorem windowedQV_zero (row : Vec F) : windowedQV F row 0 = [] := rfl

/-- Recursive computation of the fourth moment used by kurtosis. -/
def fourthMoment (v : Vec F) : F.R :=
  vecMean F (vecSquare F (vecSquare F v))

/-- Recursive second moment. -/
def secondMoment (v : Vec F) : F.R :=
  vecMean F (vecSquare F v)

/-- Excess kurtosis (Gaussian = 0). -/
def excessKurtosis (dW : Mat F) (dt : F.R) : F.R :=
  F.sub (incrementKurtosis F dW dt) (F.add F.two F.one)

/-- Two-sided empirical CDF distance for sorted observations and a supplied
    theoretical CDF. No normal CDF, p-value or Brownianity claim is inferred.
    The empty-input convention is zero. -/
def ksSup (sorted : Vec F) (cdf : F.R → F.R) : F.R :=
  let n := vecLen F sorted
  if n = 0 then F.zero
  else
    let denom := ofNat F n
    let step (acc : Nat × F.R) (x : F.R) : Nat × F.R :=
      let (i, mx) := acc
      let lo := F.div (ofNat F i) denom
      let hi := F.div (ofNat F (i + 1)) denom
      let a := abs F (F.sub lo (cdf x))
      let b := abs F (F.sub hi (cdf x))
      let ab := if F.le a b then b else a
      (i + 1, if F.le mx ab then ab else mx)
    (sorted.foldl step (0, F.zero)).2

/-- Path-wise innovation residual: predicted increment is already scaled by dt. -/
def innovationResidual (dY pred : Vec F) : Vec F :=
  List.zipWith F.sub dY pred

theorem innovationResidual_singleton (y p : F.R) :
    innovationResidual F [y] [p] = [F.sub y p] := rfl

/-- Recursive batch matching with accumulating error report. -/
structure MatchReport where
  nMatched : Nat
  maxAbsErr : F.R
  allWithin : Bool

def recursiveMatch
    (observed : List (DiagStats F))
    (rref : List (DiagStats F))
    (ε : F.R) : MatchReport F :=
  let rec go (ls rs : List (DiagStats F)) (n : Nat) (mx : F.R) (ok : Bool) : MatchReport F :=
    match ls, rs with
    | [], [] => { nMatched := n, maxAbsErr := mx, allWithin := ok }
    | l :: ls, r :: rs =>
      let e1 := abs F (F.sub l.qvMean r.qvMean)
      let e2 := abs F (F.sub l.zMeanW r.zMeanW)
      let e3 := abs F (F.sub l.zVarW r.zVarW)
      let e4 := abs F (F.sub l.zTransform r.zTransform)
      let e5 := abs F (F.sub l.zWsqMartingale r.zWsqMartingale)
      let e6 := abs F (F.sub l.kurtosis r.kurtosis)
      let localMax := List.foldl (fun a b => if F.le a b then b else a) F.zero [e1,e2,e3,e4,e5,e6]
      let newMax := if F.le mx localMax then localMax else mx
      let stillOk := ok && decide (F.le localMax ε)
      go ls rs (n + 1) newMax stillOk
    | _, _ => { nMatched := n, maxAbsErr := mx, allWithin := false }
  go observed rref 0 F.zero true

/-- Kernel that extracts the exact quantities printed by the R script. -/
def rScriptQuantities
    (dW L : Mat F) (T_end dt : F.R) : List F.R :=
  let d := levyDiagnostics F dW L T_end dt
  [d.qvMean, d.zMeanW, d.zVarW, d.zTransform, d.zWsqMartingale, d.kurtosis]

/-- Proof that the empty batch matches the empty reference. -/
theorem empty_match (ε : F.R) :
    rKernelMatch F [] [] F.zero F.zero ε := by
  unfold rKernelMatch batchDiagnostics allMatch
  exact True.intro

/-- The quadratic variation kernel is the sum of squares (definitional). -/
theorem qv_is_sum_of_squares (row : Vec F) :
    quadraticVariation F [row] = [vecSum F (vecSquare F row)] := rfl

end Extended

-- ==========================================================================
-- Additional pure kernels for the filtering / innovation layer
-- ==========================================================================

namespace FilterKernels

variable (F : RealField)
variable [DecidableEq F.R] [DecidableRel F.le]

/-- Predicted drift for a homodyne record: 2 * sqrt(ηκ) * <A>. -/
def predictedDrift (sqrtEtaKappa trA : F.R) : F.R :=
  F.mul (F.mul F.two sqrtEtaKappa) trA

/-- Innovation increment given observed dY and predicted drift. -/
def innovationInc (dY pred dt : F.R) : F.R :=
  F.sub dY (F.mul pred dt)

/-- Matched-filter residual (should be pure noise when rates agree). -/
def matchedResidual (dY gamma L dt dW : F.R) : F.R :=
  innovation_step F gamma gamma L L dt dW

theorem matchedResidual_eq_dW (dY gamma L dt dW : F.R) :
    matchedResidual F dY gamma L dt dW = dW := by
  -- The modeled residual uses the record constructed by innovation_step.
  exact matched_filter_zero_drift F gamma L dt dW

/-- For an actual observation, equality requires the stated matched-record
    hypothesis; the historical modeled residual alone does not inspect dY. -/
theorem observedResidual_eq_dW (dY pred dt dW : F.R)
    (h : dY = F.add (F.mul pred dt) dW) :
    innovationInc F dY pred dt = dW := by
  unfold innovationInc
  rw [h, F.add_comm (F.mul pred dt) dW, F.sub_def, F.add_assoc,
    F.add_neg, BrayAli.add_zero]

end FilterKernels


-- ==========================================================================
-- Path ensemble kernels and Monte-Carlo aggregation
-- ==========================================================================

namespace Ensemble

variable (F : RealField)
variable [DecidableEq F.R] [DecidableRel F.le]

/-- Aggregate statistics across an ensemble of paths. -/
structure EnsembleStats where
  nPaths : Nat
  meanQV : F.R
  meanW : F.R
  meanS : F.R
  meanS2 : F.R

def ensembleStats (dW L : Mat F) : EnsembleStats F :=
  { nPaths := dW.length
    meanQV  := vecMean F (quadraticVariation F dW)
    meanW   := vecMean F (terminalValue F dW)
    meanS   := vecMean F (martingaleTransform F L dW)
    meanS2  := vecMean F (wSquaredMartingale F dW) }

/-- Recursive reduction of a list of path statistics. -/
def reducePaths (paths : List (Vec F)) (f : Vec F → F.R) : Vec F :=
  paths.map f

/-- Standard error of the mean for a vector of path-wise values. -/
def seMean (v : Vec F) : F.R :=
  let n := vecLen F v
  if n = 0 then F.zero
  else F.div (vecStd F v) (F.sqrt (ofNat F n))

/-- z-score kernel used by the R script (mean - mu) / se. -/
def rZ (v : Vec F) (mu : F.R) : F.R :=
  zScore F v mu

theorem rZ_eq_zScore (v : Vec F) (mu : F.R) : rZ F v mu = zScore F v mu := rfl

end Ensemble

-- ==========================================================================
-- CSV-shaped record interface (abstract; real loading is external)
-- ==========================================================================

namespace CSVInterface

variable (F : RealField)
variable [DecidableEq F.R] [DecidableRel F.le]

/-- Abstract record that would be populated from the R CSV outputs. -/
structure RRecord where
  tag : String
  T_end : F.R
  dt : F.R
  dW : Mat F
  L : Mat F

/-- Run the Lean kernel on an abstract R record. -/
def runOnRecord (rec : RRecord F) : DiagStats F :=
  levyDiagnostics F rec.dW rec.L rec.T_end rec.dt

/-- Compare a Lean run against a pre-computed R result. -/
def compareToR (rec : RRecord F) (rOut : DiagStats F) (ε : F.R) : Prop :=
  diagnosticsMatch F (runOnRecord F rec) rOut ε

end CSVInterface

-- ==========================================================================
-- Additional algebraic kernels used by the diagnostics
-- ==========================================================================

namespace AlgebraKernels

variable (F : RealField)
variable [DecidableEq F.R] [DecidableRel F.le]

def safeDiv (a b : F.R) : F.R :=
  if b = F.zero then F.zero else F.div a b

def clamp (x lo hi : F.R) : F.R :=
  if F.le x lo then lo
  else if F.le hi x then hi
  else x

/-- Recursive factorial for small n (used in some moment expansions). -/
def fact : Nat → F.R
  | 0 => F.one
  | n + 1 => F.mul (ofNat F (n + 1)) (fact n)

/-- Power via repeated multiplication. -/
def pow (x : F.R) : Nat → F.R
  | 0 => F.one
  | n + 1 => F.mul x (pow x n)

theorem pow_zero (x : F.R) : pow F x 0 = F.one := rfl
theorem pow_succ (x : F.R) (n : Nat) : pow F x (n + 1) = F.mul x (pow F x n) := rfl

end AlgebraKernels

-- ==========================================================================
-- Final matching entry point
-- ==========================================================================

/-- Top-level kernel: given the same matrices the R script reads,
    produce the six numbers the R script prints. -/
def rCompatibleReport
    (F : RealField) [DecidableEq F.R] (dW L : Mat F) (T_end dt : F.R) : List F.R :=
  Extended.rScriptQuantities F dW L T_end dt


-- ==========================================================================
-- Detailed recursive path processors (matching R rowSums / apply style)
-- ==========================================================================

namespace PathProcessors

variable (F : RealField)
variable [DecidableEq F.R] [DecidableRel F.le]

/-- Process each path independently and collect a scalar. -/
def mapPaths (M : Mat F) (f : Vec F → F.R) : Vec F :=
  M.map f

/-- Recursive left fold over a path. -/
def foldPath (v : Vec F) (init : F.R) (op : F.R → F.R → F.R) : F.R :=
  v.foldl op init

/-- Running sum (used to build Wpre). -/
def runningSum (v : Vec F) : Vec F :=
  let rec go (acc : F.R) (rest : Vec F) (out : Vec F) : Vec F :=
    match rest with
    | [] => out.reverse
    | x :: xs =>
      let acc' := F.add acc x
      go acc' xs (acc' :: out)
  go F.zero v []

theorem runningSum_nil : runningSum F [] = [] := rfl

/-- Element-wise comparison of two diagnostic lists. -/
def pairwiseAbsDiff (a b : List (DiagStats F)) : List F.R :=
  List.zipWith (fun x y =>
    abs F (F.sub x.qvMean y.qvMean)) a b

end PathProcessors

-- ==========================================================================
-- Verification stubs that can be filled once CSV data is loaded
-- ==========================================================================

namespace Verification

variable (F : RealField)
variable [DecidableEq F.R] [DecidableRel F.le]

/-- Placeholder for a concrete "good" tag match. -/
def goodTagMatch (dW L : Mat F) (T_end dt : F.R) (rOut : DiagStats F) (ε : F.R) : Prop :=
  diagnosticsMatch F (levyDiagnostics F dW L T_end dt) rOut ε

/-- Placeholder for a concrete "bad" tag match. -/
def badTagMatch (dW L : Mat F) (T_end dt : F.R) (rOut : DiagStats F) (ε : F.R) : Prop :=
  diagnosticsMatch F (levyDiagnostics F dW L T_end dt) rOut ε

/-- Both tags match simultaneously. -/
def bothTagsMatch
    (good bad : Mat F × Mat F)
    (T_end dt : F.R)
    (rGood rBad : DiagStats F)
    (ε : F.R) : Prop :=
  goodTagMatch F good.1 good.2 T_end dt rGood ε ∧
  badTagMatch F bad.1 bad.2 T_end dt rBad ε

end Verification

-- End of RKernels

end RKernels
