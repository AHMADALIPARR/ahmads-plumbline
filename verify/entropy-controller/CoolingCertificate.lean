-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
import Mathlib.Data.Complex.ExponentialBounds
import Mathlib.Analysis.SpecialFunctions.Log.Basic
import Mathlib.Tactic

namespace CoolingCertificate
open Real

def scale : ℕ := 1000000
def loStep (x : ℕ) : ℕ := x*135335/scale
def hiStep (x : ℕ) : ℕ := (x*135336+scale-1)/scale

def loPow : ℕ → ℕ
  | 0 => scale
  | n+1 => loStep (loPow n)

def hiPow : ℕ → ℕ
  | 0 => scale
  | n+1 => hiStep (hiPow n)

def loTemp (F : ℕ) : ℕ := 100000 + 9*loPow F/10
def hiTemp (F : ℕ) : ℕ := 100000 + (9*hiPow F+9)/10

noncomputable def temperature (F : ℕ) : ℝ :=
  max 0.1 (0.1 + 0.9 * Real.exp (-2*(F:ℝ)))

noncomputable def binaryDecisionEntropy (x : ℝ) : ℝ :=
  Real.log (Real.exp x + 1) - Real.exp x * Real.log (Real.exp x)/(Real.exp x+1)

theorem exp_neg_two_interval :
    (135335:ℝ)/1000000 ≤ Real.exp (-2) ∧ Real.exp (-2) ≤ (135336:ℝ)/1000000 := by
  have hl : (2.7182818283:ℝ) < Real.exp 1 := Real.exp_one_gt_d9
  have hu : Real.exp 1 < (2.7182818286:ℝ) := Real.exp_one_lt_d9
  have hl2 : (2.7182818283:ℝ)^2 < (Real.exp 1)^2 := by gcongr
  have hu2 : (Real.exp 1)^2 < (2.7182818286:ℝ)^2 := by gcongr
  have he : Real.exp (2:ℝ) = (Real.exp 1)^2 := by
    rw [show (2:ℝ) = (2:ℕ)*(1:ℝ) by norm_num,Real.exp_nat_mul]
  rw [← he] at hl2 hu2
  rw [Real.exp_neg,← one_div]
  constructor
  · apply (le_div_iff₀ (Real.exp_pos 2)).2
    nlinarith
  · apply (div_le_iff₀ (Real.exp_pos 2)).2
    nlinarith

theorem floor_step_sound (n : ℕ) (p r : ℝ)
    (hp : (n:ℝ)/1000000 ≤ p) (hr : (135335:ℝ)/1000000 ≤ r) :
    (loStep n : ℝ)/1000000 ≤ p*r := by
  have hn : (loStep n)*1000000 ≤ n*135335 := by
    exact Nat.div_mul_le_self _ _
  have hc : (loStep n : ℝ)*1000000 ≤ (n:ℝ)*135335 := by exact_mod_cast hn
  have hpn : 0 ≤ p := le_trans (by positivity) hp
  have hrn : 0 ≤ r := le_trans (by norm_num) hr
  have hm := mul_le_mul hp hr (by norm_num : (0:ℝ)≤135335/1000000) hpn
  nlinarith

theorem ceil_step_sound (n : ℕ) (p r : ℝ)
    (hp : p ≤ (n:ℝ)/1000000) (_hp0 : 0 ≤ p)
    (hr : r ≤ (135336:ℝ)/1000000) (hr0 : 0 ≤ r) :
    p*r ≤ (hiStep n:ℝ)/1000000 := by
  have hn : n*135336 ≤ hiStep n*1000000 := by
    unfold hiStep scale
    omega
  have hc : (n:ℝ)*135336 ≤ (hiStep n:ℝ)*1000000 := by exact_mod_cast hn
  have hm := mul_le_mul hp hr hr0 (by positivity : 0 ≤ (n:ℝ)/1000000)
  nlinarith

theorem power_interval (F : ℕ) :
    (loPow F:ℝ)/1000000 ≤ Real.exp (-2*(F:ℝ)) ∧
      Real.exp (-2*(F:ℝ)) ≤ (hiPow F:ℝ)/1000000 := by
  induction F with
  | zero => norm_num [loPow,hiPow,scale]
  | succ n ih =>
    rw [Nat.cast_succ,show (-2:ℝ)*((n:ℝ)+1)=-2*(n:ℝ)+(-2) by ring,Real.exp_add]
    exact ⟨floor_step_sound _ _ _ ih.1 exp_neg_two_interval.1,
      ceil_step_sound _ _ _ ih.2 (Real.exp_pos _).le exp_neg_two_interval.2 (Real.exp_pos _).le⟩

theorem temperature_interval (F : ℕ) :
    (loTemp F:ℝ)/1000000 ≤ temperature F ∧ temperature F ≤ (hiTemp F:ℝ)/1000000 := by
  have h := power_interval F
  have hl : (9*loPow F/10)*10 ≤ 9*loPow F := Nat.div_mul_le_self _ _
  have hu : 9*hiPow F ≤ ((9*hiPow F+9)/10)*10 := by omega
  have hl' : ((9*loPow F/10:ℕ):ℝ)*10 ≤ 9*(loPow F:ℝ) := by exact_mod_cast hl
  have hu' : 9*(hiPow F:ℝ) ≤ (((9*hiPow F+9)/10:ℕ):ℝ)*10 := by exact_mod_cast hu
  unfold temperature
  have he := Real.exp_pos (-2*(F:ℝ))
  rw [max_eq_right (by linarith : (0.1:ℝ)≤0.1+0.9*Real.exp (-2*(F:ℝ)))]
  simp only [loTemp,hiTemp,Nat.cast_add,Nat.cast_ofNat]
  constructor <;> linarith

theorem binary_entropy_identity (x : ℝ) :
    binaryDecisionEntropy x = Real.log (1+Real.exp (-x)) + x/(Real.exp x+1) := by
  unfold binaryDecisionEntropy
  have he := Real.exp_pos x
  have h : Real.exp x+1 = Real.exp x*(1+Real.exp (-x)) := by
    rw [Real.exp_neg]; field_simp [he.ne']
  rw [Real.log_exp]
  conv_lhs => rw [h,Real.log_mul (Real.exp_ne_zero _) (by positivity),Real.log_exp]
  -- Use the same factorization to cancel denominators algebraically.
  rw [← h]
  field_simp
  ring

theorem binary_entropy_upper (x : ℝ) (hx : 4 ≤ x) :
    binaryDecisionEntropy x ≤ (1/10:ℝ) := by
  rw [binary_entropy_identity]
  have he := Real.exp_pos x
  have hl := Real.log_le_sub_one_of_pos (by positivity : 0 < 1+Real.exp (-x))
  have hdiv : x/(Real.exp x+1) ≤ x/Real.exp x :=
    div_le_div_of_nonneg_left (by linarith) he (by linarith)
  have hdiv2 : x/(Real.exp x+1) ≤ x*Real.exp (-x) := by
    simpa [Real.exp_neg,div_eq_mul_inv] using hdiv
  have he4 : (50:ℝ) < Real.exp 4 := by
    have h1 : (2.7:ℝ) < Real.exp 1 := lt_trans (by norm_num) Real.exp_one_gt_d9
    have hpow : (2.7:ℝ)^4 < (Real.exp 1)^4 := by gcongr
    rw [show (4:ℝ) = (4:ℕ)*(1:ℝ) by norm_num,Real.exp_nat_mul]
    linarith
  have hfac : 1+x ≤ 5*Real.exp (x-4) := by
    have hh := Real.add_one_le_exp (x-4)
    linarith
  have hf := mul_le_mul_of_nonneg_right hfac (Real.exp_pos (-x)).le
  calc
    _ ≤ (1+x)*Real.exp (-x) := by linarith
    _ ≤ 5*Real.exp (-4) := by
      convert hf using 1
      rw [mul_assoc,← Real.exp_add]
      ring_nf
    _ ≤ 1/10 := by
      rw [Real.exp_neg,← one_div]
      have hd : (1:ℝ)/Real.exp 4 ≤ 1/50 := by
        exact (div_le_div_iff_of_pos_left (by norm_num) (Real.exp_pos 4) (by norm_num)).2 he4.le
      linarith

theorem admitted_decision_entropy (F margin : ℕ) (h : 4*hiTemp F ≤ margin) :
    binaryDecisionEntropy (((margin:ℝ)/1000000)/temperature F) ≤ (1/10:ℝ) := by
  have ht : 0 < temperature F := by
    unfold temperature
    exact lt_of_lt_of_le (by norm_num : (0:ℝ)<0.1) (le_max_left _ _)
  have hi := (temperature_interval F).2
  have hc : 4*(hiTemp F:ℝ) ≤ (margin:ℝ) := by exact_mod_cast h
  apply binary_entropy_upper
  apply (le_div_iff₀ ht).2
  linarith


theorem fixed_point_stable : loStep 0 = 0 ∧ hiStep 1 = 1 := by decide

theorem loStep_le_self (x : ℕ) : loStep x ≤ x := by
  unfold loStep scale
  omega

theorem hiStep_le_self (x : ℕ) : hiStep x ≤ x := by
  unfold hiStep scale
  omega

theorem hiPow_bounded (F : ℕ) : hiPow F ≤ scale := by
  induction F with
  | zero => rfl
  | succ F ih => exact (hiStep_le_self _).trans ih

theorem loPow_bounded (F : ℕ) : loPow F ≤ scale := by
  induction F with
  | zero => rfl
  | succ F ih => exact (loStep_le_self _).trans ih

theorem hiPow_active (F : ℕ) : hiPow (F+1) ≤ 135336 := by
  induction F with
  | zero => decide
  | succ F ih => exact (hiStep_le_self _).trans ih

theorem active_fixed_temperature (F : ℕ) : hiTemp (F+1) ≤ 221803 := by
  have h := hiPow_active F
  unfold hiTemp
  omega

/-- The finite C implementation's active default margin satisfies admission. -/
theorem default_margin_admits (F : ℕ) : 4*hiTemp (F+1) ≤ 1000000 := by
  have h := active_fixed_temperature F
  omega

def spin (b : Bool) : ℤ := if b then 1 else -1
def frustration (e : Bool × Bool) : ℤ := if e.1=e.2 then 1 else 0
def positiveEnergy (e : Bool × Bool) : ℤ := spin e.1 * spin e.2

theorem edge_energy_identity (a b : Bool) :
    positiveEnergy (a,b) = 2*frustration (a,b)-1 := by
  cases a <;> cases b <;> decide

theorem antiferromagnetic_sign (es : List (Bool × Bool)) :
    (es.map positiveEnergy).sum = 2*(es.map frustration).sum - (es.length:ℤ) := by
  induction es with
  | nil => simp
  | cons e es ih =>
    simp [List.map_cons,List.sum_cons,ih]
    have h := edge_energy_identity e.1 e.2
    cases e; simp at *
    omega

theorem original_negative_sign (es : List (Bool × Bool)) :
    -(es.map positiveEnergy).sum = (es.length:ℤ) - 2*(es.map frustration).sum := by
  rw [antiferromagnetic_sign]
  ring


theorem entropy_nonnegative (x : ℝ) (hx : 0 ≤ x) :
    0 ≤ binaryDecisionEntropy x := by
  rw [binary_entropy_identity]
  exact add_nonneg (Real.log_nonneg (by linarith [Real.exp_pos (-x)]))
    (div_nonneg hx (by positivity))

/-- Abstract generation commit contract: admission and exact reference equality
    are necessary, neither an entropy estimate nor a hash alone suffices. -/
noncomputable def commitGeneration {n : ℕ} (admitted : Bool)
    (candidate reference : Fin n → Bool) : Option (Fin n → Bool) := by
  classical
  exact if admitted = true ∧ candidate = reference then some candidate else none

theorem committed_generation_exact {n : ℕ} (admitted : Bool)
    (candidate reference output : Fin n → Bool)
    (h : commitGeneration admitted candidate reference = some output) :
    admitted = true ∧ output = reference := by
  classical
  unfold commitGeneration at h
  split at h
  · rename_i hp
    exact ⟨hp.1,(Option.some.inj h).symm.trans hp.2⟩
  · simp at h

theorem decision_abstention {n : ℕ} (candidate reference : Fin n → Bool) :
    commitGeneration false candidate reference = none := by
  simp [commitGeneration]

theorem reference_abstention {n : ℕ} (admitted : Bool)
    (candidate reference : Fin n → Bool) (h : candidate ≠ reference) :
    commitGeneration admitted candidate reference = none := by
  simp [commitGeneration,h]

/-- A partition of an immutable snapshot preserves any supplied local rule.
    This is a generic contract, not a second cellular rule implementation. -/
theorem partitioned_snapshot_correct {n k : ℕ} (snapshot : Fin n → Bool)
    (ruleStep : (Fin n → Bool) → Fin n → Bool)
    (owner : Fin n → Fin k) (block : Fin k → Fin n → Bool)
    (h : ∀ i, block (owner i) i = ruleStep snapshot i) :
    (fun i => block (owner i) i) = ruleStep snapshot := funext h

#eval do
  for F in List.range 14 do
    IO.println s!"COOLING_LEAN_{F}={loTemp F},{hiTemp F}"

end CoolingCertificate
