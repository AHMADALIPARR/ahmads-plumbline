Require Import ZArith List Lia GuardedMotif InstructionCheckpoint FixtureProgram FixtureState.
Import ListNotations.
Open Scope Z_scope.
Definition expected := make_state 3 [2; -7; 5].
(* Fixed, invented fixture only. Intentionally uses a saturating boundary. *)
Definition RequiredClaim : Prop :=
  run_original 12 1 0 0 1 (-1) initial program = expected /\
  run_guarded 12 1 0 0 1 (-1) initial program = expected /\
  forall n, (n <= length program)%nat ->
    run_guarded 12 1 0 0 1 (-1)
      (run_original 12 1 0 0 1 (-1) initial (firstn n program))
      (skipn n program) = expected.
Theorem public_fixture : RequiredClaim.
Proof.
  unfold RequiredClaim.
  split; [vm_compute; reflexivity|].
  split; [vm_compute; reflexivity|].
  intros n H.
  assert (Hn : n=0%nat \/ n=1%nat \/ n=2%nat \/ n=3%nat)
    by (simpl in H; lia).
  destruct Hn as [H0|[H1|[H2|H3]]]; subst n; vm_compute; reflexivity.
Qed.
