(* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 *)
From Coq Require Import List Bool Arith.
Import ListNotations.
Inductive trit := D | N | A.
Definition selectT s a b :=
  match s with D=>a | A=>b | N=>match a,b with D,D=>D|A,A=>A|_,_=>N end end.
Definition trits := [D;N;A].
Definition triples : list (trit*trit*trit) :=
  flat_map (fun s => flat_map (fun a => map (fun b => (s,a,b)) trits) trits) trits.
Definition reverseT (Y:trit->bool) :=
  filter (fun '(s,a,b)=>Y(selectT s a b)) triples.
Lemma all_triples : forall s a b, In (s,a,b) triples.
Proof. intros [] [] []; simpl; tauto. Qed.
Theorem reverseT_exact : forall Y s a b,
  In (s,a,b) (reverseT Y) <-> Y (selectT s a b)=true.
Proof. intros. unfold reverseT. rewrite filter_In. simpl. split.
  - tauto.
  - intro H. split; [apply all_triples|exact H].
Qed.
Definition preimage {X Y:Type} (f:X->Y) (P:Y->Prop) : X->Prop := fun x=>P(f x).
Theorem reverse_composition : forall (X Y Z:Type) (f:X->Y) (g:Y->Z) (P:Z->Prop) x,
  preimage (fun z=>g(f z)) P x <-> preimage f (preimage g P) x.
Proof. reflexivity. Qed.

Inductive expr := Lit (t:trit) | Var (i:nat) | App (s a b:expr).
Definition env := nat->trit.
Fixpoint eval (rho:env) (e:expr) : trit :=
  match e with Lit t=>t|Var i=>rho i|App s a b=>selectT (eval rho s)(eval rho a)(eval rho b) end.
(* Every child is evaluated under the SAME binding environment. *)
Inductive backward (rho:env) : expr->trit->Prop :=
 | B_Lit : forall t, backward rho (Lit t) t
 | B_Var : forall i, backward rho (Var i) (rho i)
 | B_App : forall s a b sv av bv,
    backward rho s sv -> backward rho a av -> backward rho b bv ->
    backward rho (App s a b) (selectT sv av bv).
Theorem backward_sound : forall rho e t, backward rho e t -> eval rho e=t.
Proof. intros rho e t H; induction H; simpl; congruence. Qed.
Theorem backward_complete : forall rho e t, eval rho e=t -> backward rho e t.
Proof.
 intros rho e; induction e as [q|i|s IHs a IHa b IHb]; intros t H; subst t; simpl.
 - constructor.
 - constructor.
 - apply B_App; [apply IHs|apply IHa|apply IHb]; reflexivity.
Qed.
Theorem shared_binding_consistency : forall rho i,
  ~(backward rho (Var i) D /\ backward rho (Var i) A).
Proof. intros rho i [H K]. apply backward_sound in H, K. simpl in H,K. congruence. Qed.
Theorem consensus_rewrite : forall rho s a, eval rho (App s a a) = eval rho a.
Proof. intros; simpl. destruct (eval rho s), (eval rho a); reflexivity. Qed.

Inductive context :=
 | Hole | SelCtx (c:context) (a b:expr)
 | LeftCtx (s:expr) (c:context) (b:expr)
 | RightCtx (s a:expr) (c:context).
Fixpoint plug (c:context) (e:expr) : expr :=
  match c with Hole=>e
  | SelCtx k a b=>App (plug k e) a b
  | LeftCtx s k b=>App s (plug k e) b
  | RightCtx s a k=>App s a (plug k e)
  end.
Fixpoint residual (rho:env)(c:context)(Y:trit->Prop):trit->Prop :=
 match c with Hole=>Y
 | SelCtx k a b=>residual rho k (fun x=>Y(selectT x (eval rho a)(eval rho b)))
 | LeftCtx s k b=>residual rho k (fun x=>Y(selectT (eval rho s) x (eval rho b)))
 | RightCtx s a k=>residual rho k (fun x=>Y(selectT (eval rho s)(eval rho a) x))
 end.
Theorem context_pullback_exact : forall c rho Y e,
 residual rho c Y (eval rho e) <-> Y (eval rho (plug c e)).
Proof. induction c; intros; simpl; [reflexivity|apply IHc|apply IHc|apply IHc]. Qed.

Definition enc (b:bool) := if b then A else D.
Definition classicalEnv (l c r:bool) : env := fun n=>
  match n with 0=>enc l | 1=>enc c | 2=>enc r | _=>N end.
Definition rule_spec (rule:nat) (l c r:bool) : trit :=
  if Nat.eqb rule 30 then enc (xorb l (orb c r)) else
  if Nat.eqb rule 90 then enc (xorb l r) else N.
Definition Certified (rule:nat) :=
  { e:expr | forall l c r:bool, eval (classicalEnv l c r) e = rule_spec rule l c r }.
Print Assumptions reverseT_exact.
Print Assumptions reverse_composition.
Print Assumptions backward_sound.
Print Assumptions backward_complete.
Print Assumptions shared_binding_consistency.
Print Assumptions consensus_rewrite.
Print Assumptions context_pullback_exact.
