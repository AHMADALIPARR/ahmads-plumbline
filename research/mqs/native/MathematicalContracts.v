(* SPDX-License-Identifier: MPL-2.0 *)
(* Separate corrected mathematical contracts, not changes to the original Coq source. *)
Require Import Reals Lra Psatz.
Open Scope R_scope.

Definition modeled_fidelity (radius size : R) : R :=
  1 - exp (-size / radius).

Theorem strict_fidelity_counterexample : forall r L : R,
  ~ (modeled_fidelity r L > 1 - exp (-L / r)).
Proof. intros; unfold modeled_fidelity; lra. Qed.

Theorem fidelity_definition_equality : forall r L : R,
  modeled_fidelity r L = 1 - exp (-L / r).
Proof. reflexivity. Qed.

Theorem modeled_fidelity_limit : forall r : R, r > 0 ->
  forall eps : R, eps > 0 ->
    exists threshold : R, forall L : R, L > threshold ->
      1 - modeled_fidelity r L < eps.
Proof.
  intros r Hr eps He.
  exists (-r * ln eps).
  intros L HL.
  unfold modeled_fidelity.
  replace (1 - (1 - exp (- L / r))) with (exp (-L/r)) by ring.
  replace eps with (exp (ln eps)) by (apply exp_ln; lra).
  apply exp_increasing.
  apply (Rmult_lt_reg_r r); [exact Hr|].
  replace (-L / r * r) with (-L) by (field; lra).
  nra.
Qed.

(* One fixed throat area cannot satisfy the historical forall-G condition
   for a positive entropy. This is a counterexample to the record contract,
   not a physical theorem. *)
Theorem universal_area_obstruction : forall area entropy : R,
 entropy > 0 -> ~ (forall g : R, g > 0 -> area=4*g*entropy).
Proof.
 intros area entropy Hs H.
 pose proof (H 1 ltac:(lra)) as H1.
 pose proof (H 2 ltac:(lra)) as H2.
 nra.
Qed.

Theorem fixed_parameter_area : forall g entropy : R,
 exists area : R, area = 4*g*entropy.
Proof. intros; exists (4*g*entropy); reflexivity. Qed.

(* The original Lean formula adds unrestricted signed noise terms. Negative
   terms disprove its purported unrestricted lower bound. *)
Theorem negative_noise_counterexample : forall base : R,
 ~ (base + (-1) + 0 >= base).
Proof. intros; lra. Qed.

Theorem nonnegative_noise_additivity : forall base eps delta : R,
 eps >= 0 -> delta >= 0 -> base+eps+delta>=base.
Proof. intros; lra. Qed.

Print Assumptions strict_fidelity_counterexample.
Print Assumptions fidelity_definition_equality.
Print Assumptions modeled_fidelity_limit.
Print Assumptions universal_area_obstruction.
Print Assumptions fixed_parameter_area.
Print Assumptions negative_noise_counterexample.
Print Assumptions nonnegative_noise_additivity.
