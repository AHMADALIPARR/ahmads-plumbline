-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Mathlib.Algebra.BigOperators.Group.Finset.Basic
import Mathlib.Data.Fintype.Pi
import Mathlib.Data.Rat.Defs
import Mathlib.Tactic

open scoped BigOperators

namespace NArrayOperatorSystem

structure SystemSignature where
  dimension : ℕ
  max_agents : ℕ := 32
  max_tasks : ℕ := 256
  partition_arity : ℕ := 4

def sovereign_signature : SystemSignature := ⟨2, 32, 256, 4⟩

/-- A Cartesian index has a coordinate for every axis, not one axis/position pair. -/
def MultiIndex (shape : List ℕ) := (i : Fin shape.length) → Fin (shape.get i)

instance (shape : List ℕ) : Fintype (MultiIndex shape) :=
  inferInstanceAs (Fintype ((i : Fin shape.length) → Fin (shape.get i)))

instance (shape : List ℕ) : DecidableEq (MultiIndex shape) :=
  inferInstanceAs (DecidableEq ((i : Fin shape.length) → Fin (shape.get i)))

structure NArray (α : Type*) (shape : List ℕ) where
  data : MultiIndex shape → α

@[ext] theorem NArray.ext_data {α : Type*} {shape : List ℕ}
    {A B : NArray α shape} (h : ∀ i, A.data i = B.data i) : A = B := by
  cases A
  cases B
  congr
  funext i
  exact h i

abbrev OrchestratorArray := NArray ℚ [32, 256]
abbrev AgentLoadArray := NArray ℚ [32]
abbrev TaskComplexityArray := NArray ℚ [256]
abbrev AssignmentMatrix := OrchestratorArray

def n_product {α : Type*} [Mul α] {shape : List ℕ}
    (A B : NArray α shape) : NArray α shape := ⟨fun i => A.data i * B.data i⟩

notation:70 A " ☉ " B => n_product A B

/-- Each Cartesian cell has exactly one owner, even when its value is zero. -/
structure Partition (α : Type*) (shape : List ℕ) (k : ℕ) where
  original : NArray α shape
  owner : MultiIndex shape → Fin k

def n_partition {α : Type*} {shape : List ℕ} {k : ℕ}
    (owner : MultiIndex shape → Fin k) (A : NArray α shape) : Partition α shape k :=
  ⟨A, owner⟩

def Partition.regions {α : Type*} [Zero α] {shape : List ℕ} {k : ℕ}
    (P : Partition α shape k) (r : Fin k) : NArray α shape :=
  ⟨fun i => if P.owner i = r then P.original.data i else 0⟩

notation:60 "⌹[" owner "]" A:61 => n_partition owner A

theorem partition_disjoint {α : Type*} [Zero α] {shape : List ℕ} {k : ℕ}
    (P : Partition α shape k) {r s : Fin k} (h : r ≠ s) (i : MultiIndex shape) :
    (P.regions r).data i = 0 ∨ (P.regions s).data i = 0 := by
  by_cases hr : P.owner i = r
  · right
    simp [Partition.regions, hr, h]
  · left
    simp [Partition.regions, hr]

theorem partition_complete {α : Type*} {shape : List ℕ} {k : ℕ}
    (P : Partition α shape k) (i : MultiIndex shape) :
    ∃! r, P.owner i = r := by
  exact ⟨P.owner i, rfl, fun y hy => hy.symm⟩

def n_closure {α : Type*} [AddCommMonoid α] {shape : List ℕ} {k : ℕ}
    (P : Partition α shape k) : NArray α shape :=
  ⟨fun i => ∑ r : Fin k, (P.regions r).data i⟩

prefix:80 "○ " => n_closure

def n_difference {α : Type*} [Sub α] {shape : List ℕ}
    (A B : NArray α shape) : NArray α shape := ⟨fun i => A.data i - B.data i⟩

notation:65 A " △ " B => n_difference A B

def n_transform {α β : Type*} {shape : List ℕ}
    (f : α → β) (A : NArray α shape) : NArray β shape := ⟨fun i => f (A.data i)⟩

notation:55 "◇[" f "]" A:56 => n_transform f A

def n_composition {α : Type*} [Mul α] [Add α] {shape : List ℕ}
    (A B : NArray α shape) : NArray α shape :=
  ⟨fun i => A.data i * B.data i + A.data i⟩

notation:60 A " ⬡ " B => n_composition A B

def n_invariant {α : Type*} [AddCommMonoid α] {shape : List ℕ}
    (A : NArray α shape) : α := ∑ i : MultiIndex shape, A.data i

prefix:80 "Ω " => n_invariant

theorem product_closure {α : Type*} [Mul α] {shape : List ℕ}
    (A B : NArray α shape) : ∃ C : NArray α shape, C = A ☉ B := ⟨_, rfl⟩

theorem closure_identity {α : Type*} [AddCommMonoid α] {shape : List ℕ} {k : ℕ}
    (P : Partition α shape k) : ○ P = P.original := by
  ext i
  change (∑ r : Fin k, if P.owner i = r then P.original.data i else 0) = _
  simp [eq_comm]

theorem partition_reconstruction {α : Type*} [AddCommMonoid α] {shape : List ℕ} {k : ℕ}
    (owner : MultiIndex shape → Fin k) (A : NArray α shape) :
    ○ (⌹[owner] A) = A := closure_identity _

theorem difference_correctness {α : Type*} [Sub α] {shape : List ℕ}
    (A B : NArray α shape) (i : MultiIndex shape) :
    (A △ B).data i = A.data i - B.data i := rfl

theorem transform_preservation {α β : Type*} [AddCommMonoid α] [AddCommMonoid β]
    {shape : List ℕ} (f : α →+ β) (A : NArray α shape) :
    Ω (◇[f] A) = f (Ω A) := by
  simp [n_invariant, n_transform, map_sum]

/-- Pointwise bound implies a global compositional bound. -/
theorem composition_preservation {shape : List ℕ} (A B : NArray ℚ shape)
    (bound : ℚ) (hA : ∀ i, 0 ≤ A.data i) (hB : ∀ i, B.data i ≤ bound) :
    Ω (A ⬡ B) ≤ (bound + 1) * Ω A := by
  unfold n_invariant n_composition
  rw [Finset.mul_sum]
  apply Finset.sum_le_sum
  intro i _
  have h := mul_le_mul_of_nonneg_left (hB i) (hA i)
  change A.data i * B.data i + A.data i ≤ (bound+1)*A.data i
  nlinarith

def load_partition (M : AssignmentMatrix) (priority : Fin 256 → Fin 4) :
    Partition ℚ [32, 256] 4 :=
  ⌹[fun (i : MultiIndex [32,256]) => priority (i ⟨1, by decide⟩)] M

theorem load_reconstruction (M : AssignmentMatrix) (priority : Fin 256 → Fin 4) :
    ○ (load_partition M priority) = M := closure_identity _

structure PipelineState (α : Type*) (shape : List ℕ) where
  s0 : NArray α shape
  s1 : Partition α shape 4
  s2 : NArray α shape
  s3 : NArray α shape
  s4 : NArray α shape
  s5 : NArray α shape
  s6 : NArray α shape
  s7 : α

def execute_pipeline {α : Type*} [Mul α] [AddCommMonoid α] [Sub α]
    {shape : List ℕ} (owner : MultiIndex shape → Fin 4) (A : NArray α shape) :
    PipelineState α shape :=
  let P := n_partition owner A
  let R := n_closure P
  ⟨A, P, n_product A A, n_difference A A, n_transform id A, n_composition A A, R, n_invariant R⟩

/-- A proof-carrying algebra seal, not a fabricated bit or cryptographic signature. -/
structure WORMSeal (α : Type*) [AddCommMonoid α] (shape : List ℕ) where
  trace : PipelineState α shape
  reconstruction : trace.s6 = trace.s0
  invariant_preserved : trace.s7 = Ω trace.s0

def attempt_seal {α : Type*} [Mul α] [AddCommMonoid α] [Sub α] {shape : List ℕ}
    (owner : MultiIndex shape → Fin 4) (A : NArray α shape) : WORMSeal α shape := by
  refine ⟨execute_pipeline owner A, ?_, ?_⟩
  · exact partition_reconstruction owner A
  · change Ω (○ (⌹[owner] A)) = Ω A
    rw [partition_reconstruction]

theorem seal_correctness {α : Type*} [Mul α] [AddCommMonoid α] [Sub α]
    {shape : List ℕ} (owner : MultiIndex shape → Fin 4) (A : NArray α shape) :
    (attempt_seal owner A).trace.s7 = Ω A :=
  (attempt_seal owner A).invariant_preserved

/-- Exhaustive search of the supplied finite scalar domain, not all values of α. -/
def search_associativity_counterexample {α : Type*} [Mul α] [DecidableEq α]
    (xs : List α) : Option (α × α × α) :=
  (xs.flatMap fun a => xs.flatMap fun b => xs.map fun c => (a,b,c)).find?
    (fun (a,b,c) => decide ((a*b)*c ≠ a*(b*c)))

def search_commutativity_counterexample {α : Type*} [Mul α] [DecidableEq α]
    (xs : List α) : Option (α × α) :=
  (xs.flatMap fun a => xs.map fun b => (a,b)).find?
    (fun (a,b) => decide (a*b ≠ b*a))

example : Fintype.card (MultiIndex [32,256]) = 8192 := by
  simp [MultiIndex, Fintype.card_pi, Fin.prod_univ_succ]
example : search_associativity_counterexample ([0,1,2] : List ℕ) = none := by decide
example : search_commutativity_counterexample ([0,1,2] : List ℕ) = none := by decide


/-- Original copied metadata cannot identify a unique region. -/
theorem copied_priority_counterexample (label : ℕ) :
    ¬ ∃! _r : Fin 4, label = label := by
  intro h
  obtain ⟨r, _, hu⟩ := h
  have h0 := hu (0 : Fin 4) rfl
  have h1 := hu (1 : Fin 4) rfl
  exact (by decide : (0 : Fin 4) ≠ 1) (h0.trans h1.symm)

/-- The old nonzero-coverage requirement fails for a partition of zero. -/
theorem zero_coverage_counterexample :
    ¬ ∃ _r : Fin 4, (0 : ℚ) ≠ 0 := by simp

def l1 {shape : List ℕ} (A : NArray ℚ shape) : ℚ :=
  ∑ i : MultiIndex shape, |A.data i|

theorem signed_composition_bound {shape : List ℕ} (A B : NArray ℚ shape) :
    |Ω (A ⬡ B)| ≤ l1 A * l1 B + l1 A := by
  unfold n_invariant n_composition l1
  change |∑ i : MultiIndex shape, (A.data i * B.data i + A.data i)| ≤ _
  calc
    _ ≤ ∑ i : MultiIndex shape, |A.data i * B.data i + A.data i| :=
      Finset.abs_sum_le_sum_abs _ _
    _ ≤ ∑ i : MultiIndex shape, (|A.data i| * (∑ j : MultiIndex shape, |B.data j|) + |A.data i|) := by
      apply Finset.sum_le_sum
      intro i _
      have hb : |B.data i| ≤ ∑ j : MultiIndex shape, |B.data j| :=
        Finset.single_le_sum (fun j _ => abs_nonneg (B.data j)) (Finset.mem_univ i)
      calc
        _ ≤ |A.data i * B.data i| + |A.data i| := abs_add_le _ _
        _ = |A.data i| * |B.data i| + |A.data i| := by rw [abs_mul]
        _ ≤ _ := add_le_add_right (mul_le_mul_of_nonneg_left hb (abs_nonneg _)) _
    _ = _ := by rw [Finset.sum_add_distrib, Finset.sum_mul]

/-- A concrete two-cell cancellation witness to the original |Ω| bound. -/
theorem signed_cancellation_counterexample :
    let A : Fin 2 → ℚ := fun i => if i=0 then 1 else -1
    let B := A
    |∑ i, (A i * B i + A i)| >
      2 * |∑ i, A i| * |∑ i, B i| + |∑ i, A i| := by
  norm_num [Fin.sum_univ_two]

theorem composition_nonassociative :
    ((2:ℚ)*2+2)*2+(2*2+2) ≠ 2*(2*2+2)+2 := by norm_num

theorem pipeline_difference_zero {shape : List ℕ}
    (owner : MultiIndex shape → Fin 4) (A : NArray ℚ shape) (i : MultiIndex shape) :
    (execute_pipeline owner A).s3.data i = 0 := by
  simp [execute_pipeline,n_difference]

private def replayArray : NArray ℚ [1,2] :=
  ⟨fun i => if (i ⟨1, by decide⟩).val=0 then 1 else -1⟩

private def replayOwner (i : MultiIndex [1,2]) : Fin 4 :=
  if (i ⟨1, by decide⟩).val=0 then 0 else 3

#eval do
  IO.println s!"REPLAY_ARRAY_OMEGA={(n_invariant replayArray).num}"
  IO.println s!"REPLAY_ARRAY_PRODUCT={(n_invariant (n_product replayArray replayArray)).num}"
  IO.println s!"REPLAY_ARRAY_DIFFERENCE={(n_invariant (n_difference replayArray replayArray)).num}"
  IO.println s!"REPLAY_ARRAY_COMPOSITION={(n_invariant (n_composition replayArray replayArray)).num}"
  IO.println s!"REPLAY_ARRAY_CLOSURE={(n_invariant (n_closure (n_partition replayOwner replayArray))).num}"

end NArrayOperatorSystem
