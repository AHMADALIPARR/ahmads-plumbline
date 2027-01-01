(* Copyright (C) 2026 AHMADALIPARR *)



Require Import ZArith QArith String List Lia.
Import ListNotations.
Open Scope string_scope.

Inductive expr :=
| ENum (q : Q)
| EStr (s : string)
| ESym (s : string)
| EList (l : list expr)
| EApp (h : expr) (args : list expr).

Inductive pat :=
| PBlank (name : string)                    
| PBlankH (name : string) (head : string)   
| PLit (e : expr).                          

Definition binding := list (string * expr).
Definition downvalue := (list pat * expr)%type.
Definition defs := list (string * downvalue).
Definition env := list (string * expr).
Definition state := (defs * env)%type.

Definition head_name (e : expr) : string :=
  match e with
  | ENum q => if Pos.eqb (Qden q) 1%positive then "Integer" else "Rational"
  | EStr _ => "String"
  | ESym _ => "Symbol"
  | EList _ => "List"
  | EApp (ESym h) _ => h
  | EApp _ _ => "Expression"
  end.

Fixpoint expr_eqb (a b : expr) : bool :=
  let fix go (xs ys : list expr) : bool :=
    match xs, ys with
    | [], [] => true
    | x :: xs', y :: ys' => expr_eqb x y && go xs' ys'
    | _, _ => false
    end in
  match a, b with
  | ENum x, ENum y => Qeq_bool x y
  | EStr x, EStr y => String.eqb x y
  | ESym x, ESym y => String.eqb x y
  | EList x, EList y => go x y
  | EApp h1 a1, EApp h2 a2 => expr_eqb h1 h2 && go a1 a2
  | _, _ => false
  end.

Fixpoint lookup (e : env) (s : string) : option expr :=
  match e with
  | [] => None
  | (k, v) :: rest => if String.eqb k s then Some v else lookup rest s
  end.

Definition bind_one (n : string) (v : expr) (b : binding) : option binding :=
  match lookup b n with
  | Some v0 => if expr_eqb v0 v then Some b else None
  | None => Some ((n, v) :: b)
  end.

Definition match_pat (p : pat) (v : expr) (b : binding) : option binding :=
  match p with
  | PBlank n => bind_one n v b
  | PBlankH n h => if String.eqb (head_name v) h then bind_one n v b else None
  | PLit e => if expr_eqb e v then Some b else None
  end.

Fixpoint match_args (ps : list pat) (vs : list expr) (b : binding) : option binding :=
  match ps, vs with
  | [], [] => Some b
  | p :: ps', v :: vs' =>
      match match_pat p v b with
      | Some b' => match_args ps' vs' b'
      | None => None
      end
  | _, _ => None
  end.

Fixpoint subst (b : binding) (e : expr) {struct e} : expr :=
  match e with
  | ESym s => match lookup b s with Some v => v | None => e end
  | EList l => EList (map (subst b) l)
  | EApp h args => EApp (subst b h) (map (subst b) args)
  | _ => e
  end.

Fixpoint apply_defs (d : defs) (name : string) (vs : list expr) : option expr :=
  match d with
  | [] => None
  | (n, (ps, body)) :: rest =>
      if String.eqb n name then
        match match_args ps vs [] with
        | Some b => Some (subst b body)
        | None => apply_defs rest name vs
        end
      else apply_defs rest name vs
  end.

Definition is_num (e : expr) : bool :=
  match e with ENum _ => true | _ => false end.

Definition num_val (e : expr) : Q :=
  match e with ENum q => q | _ => 0 end.

Inductive eval : state -> expr -> expr -> state -> Prop :=
| E_Num : forall st q, eval st (ENum q) (ENum q) st
| E_Str : forall st s, eval st (EStr s) (EStr s) st
| E_SymVal : forall st s v,
    lookup (snd st) s = Some v -> eval st (ESym s) v st
| E_SymUndef : forall st s,
    lookup (snd st) s = None -> eval st (ESym s) (ESym s) st
| E_ListLit : forall st l vs st',
    eval_list st l vs st' ->
    apply_defs (fst st') "List" vs = None ->
    eval st (EApp (ESym "List") l) (EList vs) st'
| E_PlusNum : forall st a b x y st',
    eval_list st [a; b] [ENum x; ENum y] st' ->
    apply_defs (fst st') "Plus" [ENum x; ENum y] = None ->
    eval st (EApp (ESym "Plus") [a; b]) (ENum (x + y)) st'
| E_TimesNum : forall st a b x y st',
    eval_list st [a; b] [ENum x; ENum y] st' ->
    apply_defs (fst st') "Times" [ENum x; ENum y] = None ->
    eval st (EApp (ESym "Times") [a; b]) (ENum (x * y)) st'
| E_DivideNum : forall st a b x y st',
    eval_list st [a; b] [ENum x; ENum y] st' ->
    apply_defs (fst st') "Divide" [ENum x; ENum y] = None ->
    eval st (EApp (ESym "Divide") [a; b]) (ENum (x / y)) st'
| E_IfTrue : forall st c t f v st1 st',
    eval st c (ESym "True") st1 -> eval st1 t v st' ->
    eval st (EApp (ESym "If") [c; t; f]) v st'
| E_IfFalse : forall st c t f v st1 st',
    eval st c (ESym "False") st1 -> eval st1 f v st' ->
    eval st (EApp (ESym "If") [c; t; f]) v st'
| E_SetSym : forall st s rhs v st',
    eval st rhs v st' ->
    eval st (EApp (ESym "Set") [ESym s; rhs]) v (fst st', (s, v) :: snd st')
| E_PartOk : forall st le ie l i v st',
    eval_list st [le; ie] [EList l; ENum i] st' ->
    apply_defs (fst st') "Part" [EList l; ENum i] = None ->
    (1 <= Qnum i)%Z -> Qden i = 1%positive ->
    nth_error l (Z.to_nat (Qnum i - 1)) = Some v ->
    eval st (EApp (ESym "Part") [le; ie]) v st'
| E_PartNeg : forall st le ie l i v st',
    eval_list st [le; ie] [EList l; ENum i] st' ->
    apply_defs (fst st') "Part" [EList l; ENum i] = None ->
    (Qnum i < 0)%Z -> Qden i = 1%positive ->
    nth_error l (length l - Z.to_nat (- Qnum i)) = Some v ->
    eval st (EApp (ESym "Part") [le; ie]) v st'
| E_PartBad : forall st le ie l i st',
    eval_list st [le; ie] [EList l; ENum i] st' ->
    apply_defs (fst st') "Part" [EList l; ENum i] = None ->
    Qden i = 1%positive ->
    nth_error l (Z.to_nat (Qnum i - 1)) = None ->
    (1 <= Qnum i)%Z ->
    eval st (EApp (ESym "Part") [le; ie])
           (EApp (ESym "Part") [EList l; ENum i]) st'
| E_AppUser : forall st name args vs body v st1 st',
    eval_list st args vs st1 ->
    apply_defs (fst st1) name vs = Some body ->
    eval st1 body v st' ->
    name <> "If" -> name <> "Set" -> name <> "SetDelayed" ->
    eval st (EApp (ESym name) args) v st'
| E_AppUndef : forall st name args vs st1,
    eval_list st args vs st1 ->
    apply_defs (fst st1) name vs = None ->
    name <> "List" -> name <> "Plus" -> name <> "Times" -> name <> "Divide" ->
    name <> "If" -> name <> "Set" -> name <> "Part" ->
    eval st (EApp (ESym name) args) (EApp (ESym name) vs) st1

with eval_list : state -> list expr -> list expr -> state -> Prop :=
| EL_Nil : forall st, eval_list st [] [] st
| EL_Cons : forall st e es v vs st1 st2,
    eval st e v st1 -> eval_list st1 es vs st2 ->
    eval_list st (e :: es) (v :: vs) st2.

Inductive eval_seq : state -> list expr -> expr -> state -> Prop :=
| ES_Last : forall st e v st',
    eval st e v st' -> eval_seq st [e] v st'
| ES_Cons : forall st e es w v st1 st2,
    eval st e w st1 -> eval_seq st1 es v st2 ->
    eval_seq st (e :: es) v st2.

Scheme eval_ind2 := Induction for eval Sort Prop
  with eval_list_ind2 := Induction for eval_list Sort Prop.

Ltac det_finish :=
  repeat match goal with
  | [ Ha : apply_defs ?d ?n ?vs = Some ?b1 , Hb : apply_defs ?d ?n ?vs = Some ?b2 |- _ ] =>
      assert (b1 = b2) by congruence; subst; clear Ha; clear Hb
  | [ IH : forall v2 st2, eval _ _ v2 st2 -> _ /\ _ , H : eval _ _ _ _ |- _ ] =>
      destruct (IH _ _ H); subst; clear H
  | [ IH : forall vs2 st2, eval_list _ _ vs2 st2 -> _ /\ _ , H : eval_list _ _ _ _ |- _ ] =>
      destruct (IH _ _ H); subst; clear H
  end;
  repeat match goal with
  | [ H : _ :: _ = _ :: _ |- _ ] => inversion H; subst; clear H
  | [ H : EList _ = EList _ |- _ ] => inversion H; subst; clear H
  | [ H : ENum _ = ENum _ |- _ ] => inversion H; subst; clear H
  end;
  try discriminate; try lia; try (split; congruence); try congruence.

Lemma eval_det : forall st e v1 st1,
  eval st e v1 st1 -> forall v2 st2, eval st e v2 st2 -> v1 = v2 /\ st1 = st2.
Proof.
  intros st e v1 st1 H.
  induction H using eval_ind2 with
    (P0 := fun st es vs st' (H : eval_list st es vs st') =>
             forall vs2 st2, eval_list st es vs2 st2 -> vs = vs2 /\ st' = st2);
  intros v2 st9 H2; inversion H2; subst; det_finish.
Qed.

Lemma eval_list_det : forall st es vs1 st1,
  eval_list st es vs1 st1 -> forall vs2 st2, eval_list st es vs2 st2 -> vs1 = vs2 /\ st1 = st2.
Proof.
  intros st es vs1 st1 H. induction H.
  - intros vs2 st2 H2. inversion H2. auto.
  - intros vs2 st9 H2. inversion H2; subst.
    pose proof (eval_det _ _ _ _ H) as Hd.
    specialize (Hd _ _ ltac:(eassumption)).
    destruct Hd; subst.
    pose proof (IHeval_list) as Hl.
    specialize (Hl _ _ ltac:(eassumption)).
    destruct Hl; subst. auto.
Qed.

Lemma eval_list_two_nums : forall st x y,
  eval_list st [ENum x; ENum y] [ENum x; ENum y] st.
Proof.
  intros st x y. eapply EL_Cons. constructor.
  eapply EL_Cons. constructor. constructor.
Qed.

Lemma eval_list_one : forall st le l i,
  eval st le (EList l) st ->
  eval_list st [le; ENum i] [EList l; ENum i] st.
Proof.
  intros st le l i H. eapply EL_Cons. exact H.
  eapply EL_Cons. constructor. constructor.
Qed.

Lemma arith_plus : forall st x y,
  apply_defs (fst st) "Plus" [ENum x; ENum y] = None ->
  eval st (EApp (ESym "Plus") [ENum x; ENum y]) (ENum (x + y)) st.
Proof.
  intros st x y H. eapply E_PlusNum.
  - apply eval_list_two_nums.
  - exact H.
Qed.

Lemma arith_times : forall st x y,
  apply_defs (fst st) "Times" [ENum x; ENum y] = None ->
  eval st (EApp (ESym "Times") [ENum x; ENum y]) (ENum (x * y)) st.
Proof.
  intros st x y H. eapply E_TimesNum.
  - apply eval_list_two_nums.
  - exact H.
Qed.

Lemma arith_divide : forall st x y,
  apply_defs (fst st) "Divide" [ENum x; ENum y] = None ->
  eval st (EApp (ESym "Divide") [ENum x; ENum y]) (ENum (x / y)) st.
Proof.
  intros st x y H. eapply E_DivideNum.
  - apply eval_list_two_nums.
  - exact H.
Qed.

Lemma part_positive : forall st le l i v,
  eval st le (EList l) st ->
  apply_defs (fst st) "Part" [EList l; ENum (inject_Z i)] = None ->
  (1 <= i)%Z ->
  nth_error l (Z.to_nat (i - 1)) = Some v ->
  eval st (EApp (ESym "Part") [le; ENum (inject_Z i)]) v st.
Proof.
  intros st le l i v Hle Hnone Hge Hnth.
  eapply E_PartOk with (st' := st).
  - apply eval_list_one. exact Hle.
  - exact Hnone.
  - exact Hge.
  - reflexivity.
  - exact Hnth.
Qed.

Lemma eval_seq_det : forall st es v1 st1,
  eval_seq st es v1 st1 -> forall v2 st2, eval_seq st es v2 st2 -> v1 = v2 /\ st1 = st2.
Proof.
  intros st es v1 st1 H. induction H.
  - intros v2 st9 H2. inversion H2; subst.
    + eapply eval_det; eassumption.
    + match goal with
      | [ Ha : eval _ _ _ _ , Hb : eval _ _ _ _ |- _ ] =>
          destruct (eval_det _ _ _ _ Ha _ _ Hb); subst
      end.
      match goal with
      | [ Hb : eval_seq _ [] _ _ |- _ ] => inversion Hb
      end.
  - intros v2 st9 H2. inversion H2; subst.
    + match goal with
      | [ Ha : eval _ _ _ _ , Hb : eval _ _ _ _ |- _ ] =>
          destruct (eval_det _ _ _ _ Ha _ _ Hb); subst
      end.
      match goal with
      | [ Hb : eval_seq _ [] _ _ |- _ ] => inversion Hb
      end.
    + match goal with
      | [ Ha : eval _ _ _ _ , Hb : eval _ _ _ _ |- _ ] =>
          destruct (eval_det _ _ _ _ Ha _ _ Hb); subst
      end.
      pose proof (IHeval_seq) as Hl.
      specialize (Hl _ _ ltac:(eassumption)).
      destruct Hl; subst. auto.
Qed.

Lemma apply_defs_match : forall name ps body rest vs b,
  match_args ps vs [] = Some b ->
  apply_defs ((name, (ps, body)) :: rest) name vs = Some (subst b body).
Proof.
  intros. simpl. rewrite String.eqb_refl. rewrite H. reflexivity.
Qed.

Lemma apply_defs_skip_nomatch : forall name ps body rest vs,
  match_args ps vs [] = None ->
  apply_defs ((name, (ps, body)) :: rest) name vs = apply_defs rest name vs.
Proof.
  intros. simpl. rewrite String.eqb_refl. rewrite H. reflexivity.
Qed.

Lemma apply_defs_skip_other : forall n name ps body rest vs,
  n <> name ->
  apply_defs ((n, (ps, body)) :: rest) name vs = apply_defs rest name vs.
Proof.
  intros. simpl. destruct (String.eqb n name) eqn:E.
  - apply String.eqb_eq in E. contradiction.
  - reflexivity.
Qed.

Lemma app_user_characterization : forall st name args vs body v st1 st',
  eval_list st args vs st1 ->
  apply_defs (fst st1) name vs = Some body ->
  eval st1 body v st' ->
  name <> "If" -> name <> "Set" -> name <> "SetDelayed" ->
  eval st (EApp (ESym name) args) v st'.
Proof.
  intros. eapply E_AppUser; eassumption.
Qed.

Lemma eval_list_two_order : forall st a b va vb st2,
  eval_list st [a; b] [va; vb] st2 ->
  exists st1, eval st a va st1 /\ eval st1 b vb st2.
Proof.
  intros st a b va vb st2 H.
  inversion H; subst.
  match goal with
  | [ Hb : eval_list _ _ _ _ |- _ ] => inversion Hb; subst
  end.
  match goal with
  | [ Hb : eval_list _ [] [] _ |- _ ] => inversion Hb; subst
  end.
  eexists. split; eassumption.
Qed.

Lemma set_visible_to_later_arg : forall st s rhs v,
  eval st rhs v st ->
  eval_list st [EApp (ESym "Set") [ESym s; rhs]; ESym s]
              [v; v]
              (fst st, (s, v) :: snd st).
Proof.
  intros st s rhs v H.
  eapply EL_Cons.
  - eapply E_SetSym. exact H.
  - eapply EL_Cons.
    + eapply E_SymVal. simpl. rewrite String.eqb_refl. reflexivity.
    + constructor.
Qed.

Open Scope Q_scope.

Fixpoint sum_n (n : nat) (F : nat -> Q) : Q :=
  match n with
  | O => 0%Q
  | S n' => sum_n n' F + F n'
  end.

Lemma sum_n_S : forall n F, sum_n (S n) F == sum_n n F + F n.
Proof. intros. reflexivity. Qed.

Lemma sum_ext : forall n F G,
  (forall k, (k < n)%nat -> F k == G k) -> sum_n n F == sum_n n G.
Proof.
  induction n; intros F G H.
  - reflexivity.
  - simpl. rewrite (IHn F G).
    + rewrite (H n) by lia. reflexivity.
    + intros k Hk. apply H. lia.
Qed.

Lemma sum_zero : forall n F,
  (forall k, (k < n)%nat -> F k == 0) -> sum_n n F == 0.
Proof.
  induction n; intros F H.
  - reflexivity.
  - simpl. rewrite (IHn F) by (intros; apply H; lia).
    rewrite (H n) by lia. ring.
Qed.

Lemma sum_plus : forall n F G,
  sum_n n (fun k => F k + G k) == sum_n n F + sum_n n G.
Proof.
  induction n; intros F G.
  - simpl. ring.
  - simpl. rewrite IHn. ring.
Qed.

Lemma sum_scal_l : forall n c F,
  sum_n n (fun k => c * F k) == c * sum_n n F.
Proof.
  induction n; intros c F.
  - simpl. ring.
  - simpl. rewrite IHn. ring.
Qed.

Lemma sum_scal_r : forall n F c,
  sum_n n (fun k => F k * c) == sum_n n F * c.
Proof.
  induction n; intros F c.
  - simpl. ring.
  - simpl. rewrite IHn. ring.
Qed.

Lemma sum_swap : forall n F,
  sum_n n (fun i => sum_n n (fun j => F i j)) ==
  sum_n n (fun j => sum_n n (fun i => F i j)).
Proof.
  induction n; intros F.
  - reflexivity.
  - assert (E1 : sum_n (S n) (fun i => sum_n (S n) (fun j => F i j)) ==
                 sum_n n (fun i => sum_n n (fun j => F i j) + F i n) + (sum_n n (fun j => F n j) + F n n)).
    { rewrite sum_n_S. apply Qplus_comp.
      - apply sum_ext. intros k _. rewrite sum_n_S. reflexivity.
      - rewrite sum_n_S. reflexivity. }
    assert (E2 : sum_n (S n) (fun j => sum_n (S n) (fun i => F i j)) ==
                 sum_n n (fun j => sum_n n (fun i => F i j) + F n j) + (sum_n n (fun i => F i n) + F n n)).
    { rewrite sum_n_S. apply Qplus_comp.
      - apply sum_ext. intros k _. rewrite sum_n_S. reflexivity.
      - rewrite sum_n_S. reflexivity. }
    rewrite E1. rewrite E2.
    rewrite (sum_plus n (fun i => sum_n n (fun j => F i j)) (fun i => F i n)).
    rewrite (sum_plus n (fun j => sum_n n (fun i => F i j)) (fun j => F n j)).
    rewrite (IHn F). ring.
Qed.

Definition mat := nat -> nat -> Q.
Definition matmul (n : nat) (A B : mat) : mat :=
  fun i j => sum_n n (fun k => A i k * B k j).
Definition mat_id : mat := fun i j => if Nat.eqb i j then 1 else 0.

Lemma matmul_entry : forall n A B i j,
  matmul n A B i j == sum_n n (fun k => A i k * B k j).
Proof. intros. reflexivity. Qed.

Lemma matmul_ext : forall n A A' B B',
  (forall i j, (i < n)%nat -> (j < n)%nat -> A i j == A' i j) ->
  (forall i j, (i < n)%nat -> (j < n)%nat -> B i j == B' i j) ->
  forall i j, (i < n)%nat -> (j < n)%nat ->
  matmul n A B i j == matmul n A' B' i j.
Proof.
  intros n A A' B B' HA HB i j Hi Hj. unfold matmul.
  apply sum_ext. intros k Hk. apply Qmult_comp.
  - apply HA; assumption.
  - apply HB; assumption.
Qed.

Lemma matmul_assoc : forall n A B C,
  forall i j, (i < n)%nat -> (j < n)%nat ->
  matmul n (matmul n A B) C i j == matmul n A (matmul n B C) i j.
Proof.
  intros n A B C i j Hi Hj. unfold matmul. cbn beta.
  transitivity (sum_n n (fun k => sum_n n (fun j0 => (A i j0 * B j0 k) * C k j))).
  - apply sum_ext. intros k _. rewrite <- sum_scal_r.
    apply sum_ext. intros j0 _. ring.
  - transitivity (sum_n n (fun j0 => sum_n n (fun k => (A i j0 * B j0 k) * C k j))).
    + apply sum_swap.
    + apply sum_ext. intros j0 _. rewrite <- sum_scal_l.
      apply sum_ext. intros k _. ring.
Qed.

Lemma sum_delta_r : forall n (A : mat) i j,
  (j < n)%nat ->
  sum_n n (fun k => A i k * (if Nat.eqb k j then 1 else 0)) == A i j.
Proof.
  induction n; intros A i j Hj.
  - lia.
  - simpl. destruct (Nat.eq_dec j n) as [-> | Hne].
    + rewrite Nat.eqb_refl.
      assert (Hz : sum_n n (fun k => A i k * (if Nat.eqb k n then 1 else 0)) == 0).
      { apply sum_zero. intros k Hk.
        destruct (Nat.eqb k n) eqn:E.
        - apply Nat.eqb_eq in E. lia.
        - ring. }
      rewrite Hz. ring.
    + assert (Hkn : (if Nat.eqb n j then 1 else 0) = 0).
      { destruct (Nat.eqb n j) eqn:E.
        - apply Nat.eqb_eq in E. congruence.
        - reflexivity. }
      rewrite Hkn. rewrite (IHn A i j) by lia. ring.
Qed.

Lemma sum_delta_l : forall n (A : mat) i j,
  (i < n)%nat ->
  sum_n n (fun k => (if Nat.eqb i k then 1 else 0) * A k j) == A i j.
Proof.
  induction n; intros A i j Hi.
  - lia.
  - simpl. destruct (Nat.eq_dec i n) as [-> | Hne].
    + rewrite Nat.eqb_refl.
      assert (Hz : sum_n n (fun k => (if Nat.eqb n k then 1 else 0) * A k j) == 0).
      { apply sum_zero. intros k Hk.
        destruct (Nat.eqb n k) eqn:E.
        - apply Nat.eqb_eq in E. lia.
        - ring. }
      rewrite Hz. ring.
    + assert (Hkn : (if Nat.eqb i n then 1 else 0) = 0).
      { destruct (Nat.eqb i n) eqn:E.
        - apply Nat.eqb_eq in E. congruence.
        - reflexivity. }
      rewrite Hkn. rewrite (IHn A i j) by lia. ring.
Qed.

Lemma matmul_id_r : forall n A i j,
  (j < n)%nat -> matmul n A mat_id i j == A i j.
Proof. intros. unfold matmul, mat_id. apply sum_delta_r. assumption. Qed.

Lemma matmul_id_l : forall n A i j,
  (i < n)%nat -> matmul n mat_id A i j == A i j.
Proof. intros. unfold matmul, mat_id. apply sum_delta_l. assumption. Qed.

Definition chain (n : nat) (fs : list mat) (acc : mat) : mat :=
  fold_left (fun a f => matmul n a f) fs acc.

Lemma chain_snoc : forall n fs g acc,
  chain n (fs ++ [g]) acc = matmul n (chain n fs acc) g.
Proof.
  intros n fs. induction fs as [| f fs IH]; intros g acc.
  - reflexivity.
  - simpl. apply IH.
Qed.

Lemma chain_two : forall n f g acc,
  chain n [f; g] acc = matmul n (matmul n acc f) g.
Proof. intros. reflexivity. Qed.

Definition permfold (n : nat) (gs : list mat) (acc : mat) : mat :=
  fold_left (fun a g => matmul n g a) gs acc.

Lemma permfold_snoc : forall n gs g acc,
  permfold n (gs ++ [g]) acc = matmul n g (permfold n gs acc).
Proof.
  intros n gs. induction gs as [| g0 gs IH]; intros g acc.
  - reflexivity.
  - simpl. apply IH.
Qed.

Fixpoint rprod (n : nat) (gs : list mat) : mat :=
  match gs with
  | [] => mat_id
  | g :: gs' => matmul n (rprod n gs') g
  end.

Lemma permfold_rprod : forall n gs acc,
  forall i j, (i < n)%nat -> (j < n)%nat ->
  permfold n gs acc i j == matmul n (rprod n gs) acc i j.
Proof.
  intros n gs. induction gs as [| g gs IH]; intros acc i j Hi Hj.
  - simpl. symmetry. apply matmul_id_l. assumption.
  - simpl. transitivity (matmul n (rprod n gs) (matmul n g acc) i j).
    + apply IH; assumption.
    + symmetry. apply matmul_assoc; assumption.
Qed.

Definition G1 : mat := fun i j =>
  match i, j with
  | 0%nat, 0%nat => -1 | 0%nat, 1%nat => 2
  | 1%nat, 0%nat => 1
  | 2%nat, 2%nat => 1
  | _, _ => 0
  end.
Definition G2 : mat := fun i j =>
  match i, j with
  | 0%nat, 0%nat => 1
  | 1%nat, 1%nat => -1 | 1%nat, 2%nat => 2
  | 2%nat, 1%nat => 1
  | _, _ => 0
  end.

Lemma b3_chain_00 : chain 3 [G1; G2] mat_id 0%nat 0%nat == -1.
Proof. vm_compute. reflexivity. Qed.
Lemma b3_chain_01 : chain 3 [G1; G2] mat_id 0%nat 1%nat == -2.
Proof. vm_compute. reflexivity. Qed.
Lemma b3_chain_02 : chain 3 [G1; G2] mat_id 0%nat 2%nat == 4.
Proof. vm_compute. reflexivity. Qed.
Lemma b3_chain_10 : chain 3 [G1; G2] mat_id 1%nat 0%nat == 1.
Proof. vm_compute. reflexivity. Qed.
Lemma b3_chain_21 : chain 3 [G1; G2] mat_id 2%nat 1%nat == 1.
Proof. vm_compute. reflexivity. Qed.

Lemma b3_permfold_00 : permfold 3 [G1; G2] mat_id 0%nat 0%nat == -1.
Proof. vm_compute. reflexivity. Qed.
Lemma b3_permfold_01 : permfold 3 [G1; G2] mat_id 0%nat 1%nat == 2.
Proof. vm_compute. reflexivity. Qed.
Lemma b3_permfold_10 : permfold 3 [G1; G2] mat_id 1%nat 0%nat == -1.
Proof. vm_compute. reflexivity. Qed.
