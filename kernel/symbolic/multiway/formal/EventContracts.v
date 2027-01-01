(* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 *)
(* Copyright (C) 2026 AHMADALIPARR *)
(* Abstract token footprints for the bounded multiway runtime.
   No claim of extraction or full hypergraph-runtime correspondence. *)
From Coq Require Import Bool.Bool.

Definition tokens := nat -> bool.
Record event := Event {
  reads : tokens;
  consumes : tokens;
  produces : tokens
}.
Definition writes (e : event) (t : nat) : bool :=
  consumes e t || produces e t.
Definition accesses (e : event) (t : nat) : bool :=
  reads e t || writes e t.
Definition step (e : event) (s : tokens) : tokens :=
  fun t => if produces e t then true
           else if consumes e t then false else s t.

Definition enabled (e : event) (s : tokens) : Prop :=
  (forall t, reads e t || consumes e t = true -> s t = true) /\
  (forall t, produces e t = true -> s t = false).

Definition noninterference (e f : event) : Prop :=
  forall t, writes e t = true -> accesses f t = false.

Definition independent (e f : event) : Prop :=
  noninterference e f /\ noninterference f e.

Lemma unchanged_outside_write : forall e s t,
  writes e t = false -> step e s t = s t.
Proof.
  intros e s t H. unfold writes in H. apply orb_false_iff in H.
  destruct H as [HC HP]. unfold step. rewrite HC, HP. reflexivity.
Qed.

Lemma write_value_independent : forall e s q t,
  writes e t = true -> step e s t = step e q t.
Proof.
  intros e s q t H. unfold writes in H. apply orb_true_iff in H.
  destruct H as [HC|HP]; unfold step.
  - rewrite HC. destruct (produces e t); reflexivity.
  - rewrite HP. reflexivity.
Qed.

Lemma access_implies_no_other_write : forall e f t,
  noninterference e f -> accesses f t = true -> writes e t = false.
Proof.
  intros e f t H A. destruct (writes e t) eqn:E; try reflexivity.
  specialize (H t E). congruence.
Qed.

Lemma write_implies_access : forall e t,
  writes e t = true -> accesses e t = true.
Proof. intros e t H. unfold accesses. rewrite H, orb_true_r. reflexivity. Qed.

Theorem independent_disjoint_writes : forall e f t,
  independent e f -> writes e t = true -> writes f t = false.
Proof.
  intros e f t [H _] E. specialize (H t E).
  unfold accesses in H. apply orb_false_iff in H. tauto.
Qed.

Theorem independent_preserves_enabled : forall e f s,
  noninterference e f -> enabled f s -> enabled f (step e s).
Proof.
  intros e f s H [HR HP]. split.
  - intros t R. assert (A : accesses f t = true).
    { unfold accesses, writes.
      apply orb_true_iff in R. destruct R as [R|R]; rewrite R; simpl; rewrite ?orb_true_r; reflexivity. }
    rewrite unchanged_outside_write.
    + apply HR. exact R.
    + eapply access_implies_no_other_write; eassumption.
  - intros t P. assert (A : accesses f t = true).
    { unfold accesses, writes. rewrite P, !orb_true_r. reflexivity. }
    rewrite unchanged_outside_write.
    + apply HP. exact P.
    + eapply access_implies_no_other_write; eassumption.
Qed.

Theorem independent_steps_commute_pointwise : forall e f s t,
  independent e f -> step f (step e s) t = step e (step f s) t.
Proof.
  intros e f s t H. destruct (writes e t) eqn:E.
  - pose proof (independent_disjoint_writes e f t H E) as F.
    rewrite (unchanged_outside_write f (step e s) t F).
    apply write_value_independent. exact E.
  - destruct (writes f t) eqn:F.
    + rewrite (unchanged_outside_write e (step f s) t E).
      apply write_value_independent. exact F.
    + rewrite (unchanged_outside_write f (step e s) t F).
      rewrite (unchanged_outside_write e (step f s) t E).
      rewrite (unchanged_outside_write e s t E).
      rewrite (unchanged_outside_write f s t F). reflexivity.
Qed.
