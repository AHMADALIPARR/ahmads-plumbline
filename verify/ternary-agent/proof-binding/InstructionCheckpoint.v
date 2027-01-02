Require Import ZArith List Lia GuardedMotif.
Import ListNotations.
Open Scope Z_scope.

(* Abstract projection instruction; deliberately not a complete VM ISA. *)
Record State := make_state { pc : nat; results : list Z }.
Definition Instruction := list (nat*Z).
Definition valid_instruction (i : Instruction) := Forall valid_index i.
Definition original_step B a b c d e (s:State) (i:Instruction) :=
  make_state (S (pc s))
    (results s ++ [original_dot B 0 [a;b;c;d;e] i]).
Definition guarded_instruction B a b c d e (s:State) (i:Instruction) :=
  make_state (S (pc s))
    (results s ++ [guarded_fast B a b c d e i]).
Definition run_original B a b c d e s p :=
  fold_left (original_step B a b c d e) p s.
Definition run_guarded B a b c d e s p :=
  fold_left (guarded_instruction B a b c d e) p s.

Theorem instruction_equivalence : forall B a b c d e s i,
  trit a -> trit b -> trit c -> trit d -> trit e ->
  valid_instruction i ->
  guarded_instruction B a b c d e s i = original_step B a b c d e s i.
Proof.
  intros B a b c d e s i Ha Hb Hc Hd He Hi.
  unfold guarded_instruction,original_step.
  rewrite guarded_fast_exact; auto.
Qed.

Theorem program_equivalence : forall p B a b c d e s,
  trit a -> trit b -> trit c -> trit d -> trit e ->
  Forall valid_instruction p ->
  run_guarded B a b c d e s p = run_original B a b c d e s p.
Proof.
  induction p as [|i rest IH]; intros B a b c d e s Ha Hb Hc Hd He Hp.
  - reflexivity.
  - inversion Hp as [|? ? Hi Hrest]; subst.
    change (run_guarded B a b c d e (guarded_instruction B a b c d e s i) rest =
            run_original B a b c d e (original_step B a b c d e s i) rest).
    rewrite instruction_equivalence by auto. apply IH; auto.
Qed.

Theorem checkpoint_continuity : forall pre post B a b c d e s,
  trit a -> trit b -> trit c -> trit d -> trit e ->
  Forall valid_instruction post ->
  run_guarded B a b c d e (run_original B a b c d e s pre) post =
  run_original B a b c d e s (pre ++ post).
Proof.
  intros pre post B a b c d e s Ha Hb Hc Hd He Hp.
  rewrite program_equivalence by auto.
  unfold run_original. rewrite fold_left_app. reflexivity.
Qed.

Theorem checkpoint_guarded_continuity : forall pre post B a b c d e s,
  run_guarded B a b c d e (run_guarded B a b c d e s pre) post =
  run_guarded B a b c d e s (pre ++ post).
Proof. intros; unfold run_guarded; rewrite fold_left_app; reflexivity. Qed.
