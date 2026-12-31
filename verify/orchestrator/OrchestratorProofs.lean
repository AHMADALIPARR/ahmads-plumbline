-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
import Mathlib.Data.Complex.ExponentialBounds
import Mathlib.Analysis.SpecialFunctions.Log.Basic
import Mathlib.Tactic

open scoped BigOperators

namespace SovereignOrchestrator

def MaxAgents : ℕ := 32
def MaxTasks : ℕ := 256
def MaxIterations : ℕ := 10000
def ArenaSize : ℕ := 16777216
def LogMax : ℕ := 65536
def EntropyBound : ℕ := 200000

structure BoundedState where
  agentCount : Fin (MaxAgents + 1)
  taskCount : Fin (MaxTasks + 1)
  iteration : Fin (MaxIterations + 1)
  arenaUsed : Fin (ArenaSize + 1)
  auditUsed : Fin (LogMax + 1)

theorem agent_count_bounded (s : BoundedState) : s.agentCount.val ≤ MaxAgents := by
  exact Nat.lt_succ_iff.mp s.agentCount.isLt

theorem task_count_bounded (s : BoundedState) : s.taskCount.val ≤ MaxTasks := by
  exact Nat.lt_succ_iff.mp s.taskCount.isLt

theorem audit_count_bounded (s : BoundedState) : s.auditUsed.val ≤ LogMax := by
  exact Nat.lt_succ_iff.mp s.auditUsed.isLt

def remaining (s : BoundedState) : ℕ := MaxIterations - s.iteration.val

theorem tick_strict_descent (s t : BoundedState)
    (h : t.iteration.val = s.iteration.val + 1) :
    remaining t < remaining s := by
  have ht := t.iteration.isLt
  unfold remaining
  omega

/-- Actual recursive bounded clock, not merely existence of an arbitrary final state. -/
def runClock (limit : ℕ) (blocked : ℕ → Bool) : ℕ :=
  match limit with
  | 0 => 0
  | n+1 => if blocked 0 then 0 else 1 + runClock n (fun i => blocked (i+1))

theorem runClock_bounded (n : ℕ) (blocked : ℕ → Bool) :
    runClock n blocked ≤ n := by
  induction n generalizing blocked with
  | zero => simp [runClock]
  | succ n ih =>
    simp only [runClock]
    split
    · omega
    · have := ih (fun i => blocked (i+1)); omega

theorem orchestrator_terminates (blocked : ℕ → Bool) :
    runClock MaxIterations blocked ≤ MaxIterations := runClock_bounded _ _

theorem arena_reservation_bounded (used aligned : ℕ)
    (hu : used ≤ ArenaSize) (hr : aligned ≤ ArenaSize - used) :
    used + aligned ≤ ArenaSize := by omega

theorem audit_reservation_bounded (used events : ℕ)
    (hu : used ≤ LogMax) (hr : events ≤ LogMax - used) :
    used + events ≤ LogMax := by omega

def upper (n : ℕ) : ℕ := 50000 + (3000000+n-1)/n

theorem integer_entropy_bound (n : ℕ) (h₁ : 20 ≤ n) (h₂ : n ≤ 32) :
    upper n ≤ EntropyBound := by
  interval_cases n <;> decide

noncomputable def binaryEntropy (n : ℝ) : ℝ :=
  -(1/n) * Real.log (1/n) - ((n-1)/n) * Real.log ((n-1)/n)

theorem log_twenty_lt_three : Real.log 20 < 3 := by
  apply (Real.log_lt_iff_lt_exp (by norm_num : (0:ℝ) < 20)).2
  have h : (2.718:ℝ) < Real.exp 1 := lt_trans (by norm_num) Real.exp_one_gt_d9
  have hp : (2.718:ℝ)^3 < (Real.exp 1)^3 := by gcongr
  rw [show (3:ℝ) = (3:ℕ) * (1:ℝ) by norm_num, Real.exp_nat_mul]
  linarith

theorem binary_entropy_rational_bound (n : ℝ) (hn : 20 ≤ n) :
    binaryEntropy n ≤ 1/20 + 3/n := by
  have hn0 : 0 < n := by linarith
  have hn1 : 0 < n-1 := by linarith
  have hq : 0 < (n-1)/n := div_pos hn1 hn0
  have hl := Real.log_le_sub_one_of_pos (div_pos hn0 (by norm_num : (0:ℝ)<20))
  rw [Real.log_div hn0.ne' (by norm_num : (20:ℝ)≠0)] at hl
  have hlog : Real.log n ≤ n/20+2 := by linarith [log_twenty_lt_three]
  have hfirst : -(1/n) * Real.log (1/n) ≤ (n/20+2)/n := by
    rw [Real.log_div one_ne_zero hn0.ne', Real.log_one, zero_sub]
    have h := mul_le_mul_of_nonneg_left hlog (by positivity : 0 ≤ 1/n)
    simpa [div_eq_mul_inv, mul_comm, mul_left_comm, mul_assoc] using h
  have hlq := Real.log_le_sub_one_of_pos (inv_pos.mpr hq)
  rw [Real.log_inv] at hlq
  have hm := mul_le_mul_of_nonneg_left hlq hq.le
  have hsecond : -((n-1)/n) * Real.log ((n-1)/n) ≤ 1/n := by
    calc
      _ = ((n-1)/n) * (-Real.log ((n-1)/n)) := by ring
      _ ≤ ((n-1)/n) * (((n-1)/n)⁻¹ - 1) := hm
      _ = 1/n := by field_simp [hn0.ne', hn1.ne']; ring
  unfold binaryEntropy
  calc
    _ ≤ (n/20+2)/n + 1/n := by linarith
    _ = 1/20+3/n := by field_simp [hn0.ne']; ring

theorem entropy_bounded (n : ℝ) (hn : 20 ≤ n) :
    binaryEntropy n ≤ 1/5 := by
  apply (binary_entropy_rational_bound n hn).trans
  have hn0 : 0 < n := by linarith
  have h : 3/n ≤ (3:ℝ)/20 := by
    apply (div_le_iff₀ hn0).2
    linarith
  linarith

/-- Uniform occupancy has zero Shannon entropy; zero-probability terms use log 0 = 0. -/
noncomputable def histogramEntropy (p : Fin 7 → ℝ) : ℝ := ∑ i, -p i * Real.log (p i)

theorem uniform_entropy (s : Fin 7) :
    histogramEntropy (fun i => if i=s then 1 else 0) = 0 := by
  unfold histogramEntropy
  apply Finset.sum_eq_zero
  intro i _
  by_cases hi : i=s <;> simp [hi,Real.log_one]

theorem two_state_entropy (n : ℝ) (s t : Fin 7) (hst : s ≠ t) :
    histogramEntropy (fun i => if i=s then (n-1)/n else if i=t then 1/n else 0)
      = binaryEntropy n := by
  unfold histogramEntropy binaryEntropy
  have pointwise : ∀ i : Fin 7,
      -(if i=s then (n-1)/n else if i=t then 1/n else 0) *
        Real.log (if i=s then (n-1)/n else if i=t then 1/n else 0) =
      (if i=s then -((n-1)/n)*Real.log ((n-1)/n) else 0) +
        (if i=t then -(1/n)*Real.log (1/n) else 0) := by
    intro i
    by_cases hs : i=s
    · subst i
      simp [hst]
    · by_cases ht : i=t
      · subst i
        simp [Ne.symm hst]
      · simp [hs,ht]
  simp_rw [pointwise]
  rw [Finset.sum_add_distrib]
  simp
  ring

theorem one_outlier_entropy_bounded (n : ℝ) (hn : 20 ≤ n)
    (s t : Fin 7) (hst : s ≠ t) :
    histogramEntropy (fun i => if i=s then (n-1)/n else if i=t then 1/n else 0) ≤ 1/5 := by
  rw [two_state_entropy n s t hst]
  exact entropy_bounded n hn

theorem emitted_certificate_upper (n : ℕ) (h₁ : 20 ≤ n) (h₂ : n ≤ 32) :
    (1:ℝ)/20 + 3/(n:ℝ) ≤ (upper n : ℝ)/1000000 := by
  interval_cases n <;> norm_num [upper]

theorem emitted_certificate_sound (n : ℕ) (h₁ : 20 ≤ n) (h₂ : n ≤ 32) :
    binaryEntropy n ≤ (upper n : ℝ)/1000000 := by
  exact (binary_entropy_rational_bound n (by exact_mod_cast h₁)).trans
    (emitted_certificate_upper n h₁ h₂)

/-- Exact TRS pair norm with original common denominator five. -/
theorem trs_norm_exact : (-(872:ℚ)^2 + 872*534 + 534^2)/25 = -1916/5 := by norm_num
theorem golden_pair_mul (a b c d φ : ℝ) (h : φ^2 = φ+1) :
    (a*φ+b)*(c*φ+d) = (a*c+a*d+b*c)*φ+(a*c+b*d) := by
  calc
    _ = a*c*(φ^2)+(a*d+b*c)*φ+b*d := by ring
    _ = _ := by rw [h]; ring


noncomputable def entropyTerm (x : ℝ) : ℝ := if x>0 then -x * Real.log x else 0

theorem entropy_term_nonnegative (x : ℝ) (h₁ : 0 ≤ x) (h₂ : x ≤ 1) :
    0 ≤ entropyTerm x := by
  unfold entropyTerm
  split
  · exact mul_nonneg_of_nonpos_of_nonpos (by linarith) (Real.log_nonpos h₁ h₂)
  · rfl

theorem original_entropy_sign_counterexample : 0 < entropyTerm (1/2) := by
  have h := Real.log_neg (by norm_num : (0:ℝ)<1/2) (by norm_num : (1/2:ℝ)<1)
  unfold entropyTerm
  split
  · nlinarith
  · norm_num at *

theorem entropy_not_linear :
    ¬ ∀ x y : ℝ, 0 < x → 0 < y → entropyTerm (x+y) = entropyTerm x + entropyTerm y := by
  intro h
  have he := h 1 1 (by norm_num) (by norm_num)
  norm_num [entropyTerm,Real.log_one] at he

theorem sum_erase_count (c : Fin 7 → ℕ) (s : Fin 7) :
    (∑ i ∈ Finset.univ.erase s, c i) + c s = ∑ i, c i :=
  Finset.sum_erase_add Finset.univ c (Finset.mem_univ s)

theorem singleton_outlier_shape (c : Fin 7 → ℕ) (s : Fin 7)
    (n : ℕ) (hn : 20 ≤ n) (hsum : ∑ i, c i = n) (hmax : c s = n-1) :
    ∃ t : Fin 7, t ≠ s ∧ c t = 1 ∧ ∀ i, i ≠ s → i ≠ t → c i = 0 := by
  have hsum1 : ∑ i ∈ Finset.univ.erase s, c i = 1 := by
    have h := sum_erase_count c s
    omega
  have hex : ∃ t ∈ Finset.univ.erase s, c t ≠ 0 := by
    by_contra! h
    have hzero : ∑ i ∈ Finset.univ.erase s, c i = 0 := Finset.sum_eq_zero h
    omega
  obtain ⟨t, ht, htnz⟩ := hex
  have htl : c t ≤ ∑ i ∈ Finset.univ.erase s, c i :=
    Finset.single_le_sum (fun _ _ => Nat.zero_le _) ht
  have ht1 : c t = 1 := by omega
  refine ⟨t, (Finset.mem_erase.mp ht).1, ht1, ?_⟩
  intro i his hit
  have hzero : ∑ j ∈ (Finset.univ.erase s).erase t, c j = 0 := by
    have he := Finset.sum_erase_add (Finset.univ.erase s) c ht
    omega
  have hi : i ∈ (Finset.univ.erase s).erase t :=
    Finset.mem_erase.mpr ⟨hit, Finset.mem_erase.mpr ⟨his, Finset.mem_univ _⟩⟩
  have hle : c i ≤ ∑ j ∈ (Finset.univ.erase s).erase t, c j :=
    Finset.single_le_sum (fun _ _ => Nat.zero_le _) hi
  omega

theorem count_histogram_admitted (c : Fin 7 → ℕ) (s : Fin 7)
    (n : ℕ) (hn : 20 ≤ n) (hn32 : n ≤ 32)
    (hsum : ∑ i, c i = n) (hmax : c s = n-1) :
    histogramEntropy (fun i => (c i : ℝ)/(n:ℝ)) ≤ (upper n : ℝ)/1000000 := by
  obtain ⟨t, hts, ht1, hz⟩ := singleton_outlier_shape c s n hn hsum hmax
  have hcast : (↑(n-1) : ℝ) = (n:ℝ)-1 := by
    rw [Nat.cast_sub (by omega : 1 ≤ n),Nat.cast_one]
  have hp : (fun i => (c i : ℝ)/(n:ℝ)) =
      (fun i => if i=s then ((n:ℝ)-1)/(n:ℝ) else if i=t then 1/(n:ℝ) else 0) := by
    funext i
    by_cases hs : i=s
    · subst i
      simp [hmax,hcast]
    · by_cases ht : i=t
      · subst i
        simp [ht1,hts]
      · simp [hs,ht,hz i hs ht]
  rw [hp,two_state_entropy (n:ℝ) s t (Ne.symm hts)]
  exact emitted_certificate_sound n hn hn32


theorem uniform_count_histogram (c : Fin 7 → ℕ) (s : Fin 7) (n : ℕ)
    (hsum : ∑ i, c i = n) (hmax : c s = n) :
    histogramEntropy (fun i => (c i : ℝ)/(n:ℝ)) = 0 := by
  have hzero : ∑ i ∈ Finset.univ.erase s, c i = 0 := by
    have h := sum_erase_count c s
    omega
  have hz : ∀ i, i ≠ s → c i = 0 := by
    intro i hi
    have hm : i ∈ Finset.univ.erase s := Finset.mem_erase.mpr ⟨hi, Finset.mem_univ _⟩
    have hle : c i ≤ ∑ j ∈ Finset.univ.erase s, c j :=
      Finset.single_le_sum (fun _ _ => Nat.zero_le _) hm
    omega
  by_cases hn : n=0
  · simp [hn,histogramEntropy]
  · have hc : (n:ℝ) ≠ 0 := by exact_mod_cast hn
    have hp : (fun i => (c i : ℝ)/(n:ℝ)) = (fun i => if i=s then 1 else 0) := by
      funext i
      by_cases hi : i=s
      · subst i
        simp [hmax,hc]
      · simp [hz i hi,hi]
    rw [hp,uniform_entropy]

#eval do
  for n in List.range 13 do
    IO.println s!"REPLAY_ENTROPY_{n+20}={upper (n+20)}"

end SovereignOrchestrator
