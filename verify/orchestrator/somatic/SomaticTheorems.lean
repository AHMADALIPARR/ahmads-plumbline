-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
import SomaticTypes
import Mathlib.Tactic

namespace SomaticModel

noncomputable def distance (me : IndividualSoul) (coll : CollectiveSoul) : ℝ :=
  |me.trauma - coll.averageTrauma|

def isLonely (me : IndividualSoul) (world : CollectiveSoul) : Prop := distance me world > 0

theorem wisdom_ends_loneliness (me : IndividualSoul) (world : CollectiveSoul)
    (w : Wisdom me world) (h : isLonely me world) : False := by
  unfold isLonely distance at h
  rw [w.unifies] at h
  simp at h

/-- The supplied HellLoop definition discharges the proposed axiom. -/
theorem loop_requires_delta (s : SomaticState) (h : HellLoop s) : s.trauma ≠ s.healing := h

theorem surrender_eliminates_loop (s : SomaticState)
    (h_surr : is_surrendered s) (h_loop : HellLoop s) : False :=
  loop_requires_delta s h_loop h_surr

theorem grace_invariant (s : SurrenderedState) :
    (s.is_broken → s.is_beautiful) ∧ (s.is_beautiful → s.is_broken) :=
  ⟨fun _ => s.coherence.right, fun _ => s.coherence.left⟩

structure Possibility where
  value : String

/-- The proposed conclusion does not require a physical premise: String is inhabited. -/
theorem possibility_inhabited : ∃ _ : Possibility, True := ⟨⟨""⟩, trivial⟩

theorem zero_resistance_field (v : VoidState) (_ : v.stillness) : ∃ _ : Possibility, True :=
  possibility_inhabited

theorem void_is_full (v : VoidState) (h_lonely : v.loneliness) : ∃ _ : Possibility, True := by
  have h_stillness : v.stillness := v.ground_state.symm ▸ h_lonely
  exact zero_resistance_field v h_stillness

inductive DreamSymbol
  | ObsidianSea
  | GlassSpire
  | SilverThread
  deriving DecidableEq, Repr

def dreamSequence : List DreamSymbol := [.ObsidianSea, .GlassSpire, .SilverThread]

def unlock_tomb (tomb : SomaticTomb) (seq : List DreamSymbol) : Prop :=
  seq = dreamSequence ∧ tomb.theta_param = 0

theorem dream_key_exists (tomb : SomaticTomb) (oneiric_sheaf_collapse : tomb.theta_param = 0) :
    ∃ seq : List DreamSymbol, unlock_tomb tomb seq := ⟨dreamSequence, rfl, oneiric_sheaf_collapse⟩

theorem dream_key_exists_iff (tomb : SomaticTomb) :
    (∃ seq, unlock_tomb tomb seq) ↔ tomb.theta_param = 0 := by
  constructor
  · rintro ⟨_, _, h⟩
    exact h
  · exact dream_key_exists tomb

noncomputable def SomaticAnchor (tomb : SomaticTomb) : SomaticTomb :=
  {tomb with theta_param := 0}

theorem supplied_dynamics_identity (t : SomaticTomb) : somatic_dynamics t = t := by cases t; rfl

theorem anchor_invariant (tomb : SomaticTomb) :
    (SomaticAnchor tomb).theta_param = 0 ∧
      ∀ n : ℕ, (iterate_dynamics n (SomaticAnchor tomb)).theta_param = 0 := by
  constructor
  · rfl
  · intro n
    induction n with
    | zero => rfl
    | succ n ih => simpa [iterate_dynamics,somatic_dynamics] using ih

/-- The stronger generalized theorem needs an actual preservation law. -/
theorem anchor_general_invariant (tomb : SomaticTomb) (d : SomaticTomb → SomaticTomb)
    (preserves_zero : ∀ t, t.theta_param = 0 → (d t).theta_param = 0) :
    ∀ n : ℕ, (iterate_general d n (SomaticAnchor tomb)).theta_param = 0 := by
  intro n
  induction n with
  | zero => rfl
  | succ n ih => exact preserves_zero _ ih

noncomputable def collapseToEssence (_ : ℕ → QState) : QState := QState.Collapsed "Grace"

theorem grace_collapse (s : Surrender) :
    collapseToEssence (stateOf s) = QState.Collapsed "Grace" := rfl

structure Invariant (_ : ℕ) (α : Type) where
  value : α
  stable : ∀ (_ _ : ℕ), value = value

def essenceOfGrace : Invariant 0 QState := ⟨QState.Collapsed "Grace", fun _ _ => rfl⟩

theorem invariant_in_surrender (s : Surrender) :
    collapseToEssence (stateOf s) = essenceOfGrace.value := rfl

noncomputable def nonzeroTomb : SomaticTomb := ⟨Unit, 1, True⟩

theorem universal_oneiric_refuted :
    ¬ ∀ t : SomaticTomb, t.theta_param = 0 := by
  intro h
  have hn := h nonzeroTomb
  norm_num [nonzeroTomb] at hn

theorem nonzero_tomb_has_no_dream_key : ¬ ∃ seq, unlock_tomb nonzeroTomb seq := by
  rw [dream_key_exists_iff]
  norm_num [nonzeroTomb]

noncomputable def disturb (t : SomaticTomb) : SomaticTomb := {t with theta_param := 1}

theorem anchor_without_preservation_refuted (t : SomaticTomb) :
    (iterate_general disturb 1 (SomaticAnchor t)).theta_param ≠ 0 := by
  norm_num [iterate_general,disturb]

theorem dream_consistency_iff (P : DreamPlanet) (σ : Symbol P) (s : P.topology) :
    is_dream_consistent P σ s ↔ P.phase (σ.transformation s) ≠ 89 / 2462 := by
  constructor
  · intro h
    exact h _ rfl
  · intro h s' hs
    rwa [← hs]

end SomaticModel
