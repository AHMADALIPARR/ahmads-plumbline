(* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 *)
From Coq Require Import List Bool Arith Lia.
Require Import ReverseSemantics.
Import ListNotations.

Definition trit_eq_dec (x y:trit) : {x=y}+{x<>y}.
Proof. decide equality. Defined.
Definition expr_eq_dec (x y:expr) : {x=y}+{x<>y}.
Proof. decide equality; [apply trit_eq_dec | apply Nat.eq_dec]. Defined.
Definition mux (i:nat) (a b:expr) : expr :=
 if expr_eq_dec a b then a else App (Var i) a b.
Lemma mux_correct : forall rho i a b,
 eval rho (mux i a b) = selectT (rho i) (eval rho a) (eval rho b).
Proof.
 intros; unfold mux; destruct (expr_eq_dec a b); subst; simpl; auto.
 destruct (rho i), (eval rho b); reflexivity.
Qed.

Fixpoint compile (n i:nat)(f:list bool->bool) : expr :=
 match n with
 | 0=>Lit (enc (f []))
 | S k=>mux i (compile k (S i) (fun bs=>f(false::bs)))
              (compile k (S i) (fun bs=>f(true::bs)))
 end.
Fixpoint readbits (n i:nat)(b:nat->bool) : list bool :=
 match n with 0=>[]|S k=>b i::readbits k (S i) b end.
Theorem compiler_correct : forall n i f b,
 eval (fun j=>enc(b j)) (compile n i f) = enc (f (readbits n i b)).
Proof.
 induction n; intros; simpl; [reflexivity|].
 rewrite mux_correct, !IHn. destruct (b i); reflexivity.
Qed.

Definition below (a b:trit) : Prop := a=N \/ a=b.
Theorem selector_monotone : forall s a b s' a' b',
 below s s' -> below a a' -> below b b' ->
 below (selectT s a b) (selectT s' a' b').
Proof. intros [] [] [] [] [] []; unfold below; simpl; intuition congruence. Qed.
Theorem expression_monotone : forall e rho sigma,
 (forall i,below (rho i) (sigma i)) -> below (eval rho e) (eval sigma e).
Proof.
 induction e; intros; simpl.
 - right; reflexivity.
 - apply H.
 - apply selector_monotone; auto.
Qed.
Definition zeroDetect t := match t with N=>A|_=>D end.
Theorem zero_detector_impossible :
 ~ exists e, forall t, eval (fun _=>t) e=zeroDetect t.
Proof.
 intros [e H].
 pose proof (expression_monotone e (fun _=>N) (fun _=>D)) as K.
 assert (P:forall i:nat,below N D) by (intro;left;reflexivity).
 specialize (K P). rewrite !H in K. simpl in K. unfold below in K.
 destruct K; discriminate.
Qed.

Definition legal (hi lo:bool) := negb (hi && lo).
Definition railsCode (hi lo:bool) := (if hi then 2 else 0)+(if lo then 1 else 0).
Theorem legal_encoding : forall hi lo, legal hi lo=true <-> railsCode hi lo<3.
Proof. intros [] []; unfold legal, railsCode; cbn; split; intro H; try reflexivity; try discriminate; lia. Qed.
Theorem encoded_compiler : forall (valid hi lo:list bool->bool) n i b,
 eval (fun j=>enc(b j)) (compile n i valid)=enc(valid(readbits n i b)) /\
 eval (fun j=>enc(b j)) (compile n i hi)=enc(hi(readbits n i b)) /\
 eval (fun j=>enc(b j)) (compile n i lo)=enc(lo(readbits n i b)).
Proof. intros; repeat split; apply compiler_correct. Qed.

Definition sub3 (a b:trit) : trit :=
 let code t:=match t with D=>0|N=>1|A=>2 end in
 match (code a+3-code b) mod 3 with 0=>D|1=>N|_=>A end.
Theorem paired_inverse : forall v p, sub3 v (sub3 v p)=p.
Proof. intros [] []; reflexivity. Qed.
Definition forward {X:Type}(F:X->X->X) (p c:X) := (c,F c p).
Definition inverse {X:Type}(F:X->X->X) (c n:X) := (F c n,c).
Theorem paired_lift : forall (X:Type)(F:X->X->X),
 (forall c p,F c (F c p)=p) -> forall p c,
 let '(x,y):=forward F p c in inverse F x y=(p,c).
Proof. intros X F H p c; unfold forward, inverse; rewrite H; reflexivity. Qed.

Print Assumptions mux_correct.
Print Assumptions compiler_correct.
Print Assumptions selector_monotone.
Print Assumptions expression_monotone.
Print Assumptions zero_detector_impossible.
Print Assumptions legal_encoding.
Print Assumptions encoded_compiler.
Print Assumptions paired_inverse.
Print Assumptions paired_lift.
