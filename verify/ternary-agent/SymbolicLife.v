(* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 *)
From Coq Require Import Bool List ZArith Lia.
Import ListNotations.
Inductive trit := D | N | A.
Definition selectT (s a b : trit) : trit :=
  match s with
  | D => a | A => b
  | N => match a,b with D,D => D | A,A => A | _,_ => N end
  end.
Definition inv t := match t with D=>A | A=>D | N=>N end.
Definition enc (b:bool) := if b then A else D.
Definition zval (t:trit) : Z := match t with D => -1 | N => 0 | A => 1 end%Z.
Theorem selector_consensus : forall s a, selectT s a a = a.
Proof. intros [] []; reflexivity. Qed.
Theorem selector_inversion : forall s a b,
  inv (selectT s a b) = selectT (inv s) (inv b) (inv a).
Proof. intros [] [] []; reflexivity. Qed.
Theorem selector_boolean : forall s a b,
  selectT (enc s) (enc a) (enc b) = enc (if s then b else a).
Proof. intros [] [] []; reflexivity. Qed.
Fixpoint count (xs:list bool) : nat :=
  match xs with []=>0 | x::rest=>(if x then 1 else 0)+count rest end.
Fixpoint exactT (xs:list bool) (k:nat) : trit :=
  match xs with
  | [] => if Nat.eqb k 0 then A else D
  | x::rest => selectT (enc x) (exactT rest k)
       (match k with 0=>D | S p=>exactT rest p end)
  end.
Definition classical (c:bool) xs :=
  enc (orb (Nat.eqb (count xs) 3) (andb c (Nat.eqb (count xs) 2))).
Definition grammar (c:bool) xs :=
  selectT (enc c) (exactT xs 3) (selectT (exactT xs 2) (exactT xs 3) A).
Definition raw (c:bool) xs : Z :=
  (2-(2*Z.of_nat (count xs)-6+(if c then 1 else 0))^2)%Z.
Definition normalized (r:Z) : Z := if Z.ltb 0 r then 1%Z else (-1)%Z.
Definition signT (r:Z) : trit := if Z.ltb 0 r then A else D.
Definition energy (bias:Z) t:Z := (-4*bias*zval t)%Z.
Theorem classical_grammar_512 : forall c a b d e f g h i,
  grammar c [a;b;d;e;f;g;h;i] = classical c [a;b;d;e;f;g;h;i].
Proof. intros [] [] [] [] [] [] [] [] []; reflexivity. Qed.
Theorem raw_sign_512 : forall c a b d e f g h i,
  (raw c [a;b;d;e;f;g;h;i] <> 0)%Z /\
  signT (raw c [a;b;d;e;f;g;h;i]) = classical c [a;b;d;e;f;g;h;i].
Proof.
  intros [] [] [] [] [] [] [] [] []; split; first [discriminate|reflexivity].
Qed.
Theorem normalized_bound : forall r, (normalized r = -1 \/ normalized r = 1)%Z.
Proof. intros r; unfold normalized; destruct (Z.ltb 0 r); auto. Qed.
Theorem raw_unique_minimum : forall r t,
  (r <> 0)%Z -> t <> signT r -> (energy r (signT r) < energy r t)%Z.
Proof.
  intros r t H Hneq. unfold signT in *; destruct (Z.ltb 0 r) eqn:E;
  [apply Z.ltb_lt in E | apply Z.ltb_ge in E]; destruct t; simpl in *;
  try (exfalso; apply Hneq; reflexivity); unfold energy,zval; lia.
Qed.
Theorem normalized_unique_minimum : forall r t,
  t <> signT r -> (energy (normalized r) (signT r) < energy (normalized r) t)%Z.
Proof.
  intros r t H. unfold signT,normalized in *; destruct (Z.ltb 0 r);
  destruct t; simpl in *; try (exfalso; apply H; reflexivity); reflexivity.
Qed.
Print Assumptions selector_consensus.
Print Assumptions selector_inversion.
Print Assumptions selector_boolean.
Print Assumptions classical_grammar_512.
Print Assumptions raw_sign_512.
Print Assumptions normalized_bound.
Print Assumptions raw_unique_minimum.
Print Assumptions normalized_unique_minimum.
