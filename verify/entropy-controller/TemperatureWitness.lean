import Mathlib.Data.Complex.ExponentialBounds
import Mathlib.Analysis.SpecialFunctions.Log.Basic
import Mathlib.Tactic
open Real
theorem temperature_F_one_exceeds_claim :
    (0.1 : ℝ) + 0.9 * Real.exp (-2) > 0.2218 := by
  have h1 : Real.exp 1 < (2.718282 : ℝ) :=
    lt_trans Real.exp_one_lt_d9 (by norm_num)
  have hp : (Real.exp 1)^2 < (2.718282 : ℝ)^2 := by gcongr
  have h2 : Real.exp 2 < (7.3891 : ℝ) := by
    rw [show (2:ℝ) = (2:ℕ)*(1:ℝ) by norm_num, Real.exp_nat_mul]
    linarith
  have h3 : (1218:ℝ)/9000 < (Real.exp 2)⁻¹ := by
    rw [← one_div]
    apply (lt_div_iff₀ (Real.exp_pos 2)).2
    nlinarith
  rw [Real.exp_neg]
  linarith

theorem active_temperature_quarter (F : ℕ) (hF : 1 ≤ F) :
    max (0.1 : ℝ) (0.1 + 0.9 * Real.exp (-2*(F:ℝ))) ≤ 1/4 := by
  have hF' : (1:ℝ) ≤ F := by exact_mod_cast hF
  have h1 : (2.7 : ℝ) < Real.exp 1 := lt_trans (by norm_num) Real.exp_one_gt_d9
  have hp : (2.7:ℝ)^2 < (Real.exp 1)^2 := by gcongr
  have h2 : (7:ℝ) < Real.exp 2 := by
    rw [show (2:ℝ) = (2:ℕ)*(1:ℝ) by norm_num, Real.exp_nat_mul]
    linarith
  have h3 : Real.exp (-2 : ℝ) ≤ 1/7 := by
    rw [Real.exp_neg, ← one_div]
    exact (div_le_div_iff_of_pos_left (by norm_num) (Real.exp_pos 2) (by norm_num)).2 h2.le
  have h4 : Real.exp (-2*(F:ℝ)) ≤ Real.exp (-2) :=
    Real.exp_le_exp.mpr (by linarith)
  exact max_le_iff.mpr ⟨by norm_num, by linarith⟩

#print axioms temperature_F_one_exceeds_claim
#print axioms active_temperature_quarter
