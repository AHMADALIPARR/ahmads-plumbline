Require Import ZArith Lia List Bool Ring.
Import ListNotations.
Open Scope Z_scope.
Definition trit (x : Z) : Prop := -1 <= x <= 1.
Definition sat (b x : Z) : Z := Z.max (-b) (Z.min b x).
Lemma trit_cases : forall t, trit t -> t = -1 \/ t = 0 \/ t = 1.
Proof. unfold trit; lia. Qed.
Lemma sat_id_inside : forall b x, -b <= x <= b -> sat b x = x.
Proof. unfold sat; lia. Qed.

Definition sum (xs : list Z) := fold_right Z.add 0 xs.
Definition mass (xs : list Z) := sum (map Z.abs xs).
Definition guarded_step (B a t : Z) := sat B (sat B a + sat B t).
Definition ordered (B a : Z) (xs : list Z) :=
  fold_left (guarded_step B) xs a.

Lemma mass_nonneg : forall xs, 0 <= mass xs.
Proof. induction xs; simpl in *; unfold mass,sum in *; simpl in *; lia. Qed.

Lemma abs_triangle : forall a b, Z.abs (a+b) <= Z.abs a + Z.abs b.
Proof. exact Z.abs_triangle. Qed.

Theorem ordered_no_saturation : forall xs B a,
  Z.abs a + mass xs <= B ->
  ordered B a xs = a + sum xs.
Proof.
  induction xs as [|t ts IH]; intros B a H.
  - simpl; unfold ordered,sum; simpl; lia.
  - change (Z.abs a + (Z.abs t + mass ts) <= B) in H.
    pose proof (mass_nonneg ts) as Hm.
    pose proof (Z.abs_nonneg a); pose proof (Z.abs_nonneg t).
    assert (HA : -B <= a <= B) by (apply Z.abs_le; lia).
    assert (HT : -B <= t <= B) by (apply Z.abs_le; lia).
    assert (HAT : -B <= a+t <= B).
    { apply Z.abs_le. pose proof (Z.abs_triangle a t). lia. }
    assert (HS : guarded_step B a t = a+t).
    { unfold guarded_step. rewrite (sat_id_inside B a HA), (sat_id_inside B t HT), (sat_id_inside B (a+t) HAT). reflexivity. }
    change (ordered B (guarded_step B a t) ts = a + (t + sum ts)).
    rewrite HS, IH; [lia|].
    pose proof (Z.abs_triangle a t). lia.
Qed.

Definition bucket (k : nat) (xs : list (nat*Z)) : Z :=
  sum (map (fun ix => if Nat.eqb (fst ix) k then snd ix else 0) xs).
Definition terms (m : list Z) (xs : list (nat*Z)) : list Z :=
  map (fun ix => nth (fst ix) m 0 * snd ix) xs.
Definition group5 (a b c d e : Z) (xs : list (nat*Z)) :=
  a * bucket 0 xs + b * bucket 1 xs + c * bucket 2 xs +
  d * bucket 3 xs + e * bucket 4 xs.
Definition valid_index (ix : nat*Z) := (fst ix < 5)%nat.

Theorem group5_exact : forall xs a b c d e,
  Forall valid_index xs ->
  sum (terms [a;b;c;d;e] xs) = group5 a b c d e xs.
Proof.
  induction xs as [|[i x] xs IH]; intros a b c d e H.
  - unfold sum,terms,group5,bucket; simpl; ring.
  - inversion H as [|? ? Hi Hxs]; subst.
    unfold valid_index in Hi; simpl in Hi.
    specialize (IH a b c d e Hxs).
    unfold group5,bucket,sum,terms in *; simpl in *.
    destruct i as [|[|[|[|[|i]]]]]; simpl in *; try lia; rewrite IH; ring.
Qed.

Lemma abs_weighted_le : forall t x, trit t -> Z.abs (t * x) <= Z.abs x.
Proof.
  intros t x H. destruct (trit_cases t H) as [Hn|[Hz|Hp]]; subst t.
  - replace (-1*x) with (-x) by ring. rewrite Z.abs_opp; lia.
  - rewrite Z.mul_0_l; simpl; apply Z.abs_nonneg.
  - rewrite Z.mul_1_l; lia.
Qed.

Lemma nth_trit5 : forall i a b c d e,
  trit a -> trit b -> trit c -> trit d -> trit e ->
  trit (nth i [a;b;c;d;e] 0).
Proof.
  intros i a b c d e Ha Hb Hc Hd He.
  destruct i as [|[|[|[|[|i]]]]]; simpl; auto.
  destruct i; simpl; unfold trit; lia.
Qed.

Lemma weighted_mass_le : forall xs a b c d e,
  trit a -> trit b -> trit c -> trit d -> trit e ->
  mass (terms [a;b;c;d;e] xs) <= mass (map snd xs).
Proof.
  induction xs as [|[i x] xs IH]; intros a b c d e Ha Hb Hc Hd He.
  - reflexivity.
  - change (Z.abs (nth i [a;b;c;d;e] 0 * x) + mass (terms [a;b;c;d;e] xs)
        <= Z.abs x + mass (map snd xs)).
    pose proof (abs_weighted_le (nth i [a;b;c;d;e] 0) x
      (nth_trit5 i a b c d e Ha Hb Hc Hd He)).
    specialize (IH a b c d e Ha Hb Hc Hd He). lia.
Qed.

Theorem guarded_group5_equivalence : forall xs B a b c d e,
  Forall valid_index xs ->
  trit a -> trit b -> trit c -> trit d -> trit e ->
  mass (map snd xs) <= B ->
  ordered B 0 (terms [a;b;c;d;e] xs) = group5 a b c d e xs.
Proof.
  intros xs B a b c d e H Ha Hb Hc Hd He Hmass.
  pose proof (weighted_mass_le xs a b c d e Ha Hb Hc Hd He) as HW.
  rewrite ordered_no_saturation by (simpl; lia).
  rewrite Z.add_0_l. apply group5_exact. exact H.
Qed.
Print Assumptions guarded_group5_equivalence.

(* Models C mut_sat_add/sub/skip, including separate clamping of each operand. *)
Definition original_mac (B a w x : Z) : Z :=
  if Z.eqb w 1 then sat B (sat B a + sat B x)
  else if Z.eqb w (-1) then sat B (sat B a - sat B x)
  else a.
Definition original_dot (B a : Z) (m : list Z) (xs : list (nat*Z)) :=
  fold_left (fun acc ix => original_mac B acc (nth (fst ix) m 0) (snd ix)) xs a.
Lemma original_mac_inside : forall B a w x,
  trit w -> Z.abs a + Z.abs x <= B ->
  original_mac B a w x = a + w*x.
Proof.
  intros B a w x Ht H.
  pose proof (Z.abs_nonneg a); pose proof (Z.abs_nonneg x).
  assert (Ha : -B <= a <= B) by (apply Z.abs_le; lia).
  assert (Hx : -B <= x <= B) by (apply Z.abs_le; lia).
  destruct (trit_cases w Ht) as [Hn|[Hz|Hp]]; subst w.
  - unfold original_mac; simpl.
    rewrite (sat_id_inside B a Ha), (sat_id_inside B x Hx).
    assert (Hs : -B <= a-x <= B) by lia.
    rewrite (sat_id_inside B (a-x) Hs); change (a-x = a+(-1)*x); ring.
  - change (a = a+0*x); ring.
  - unfold original_mac; simpl.
    rewrite (sat_id_inside B a Ha), (sat_id_inside B x Hx).
    assert (Hs : -B <= a+x <= B) by lia.
    rewrite (sat_id_inside B (a+x) Hs); change (a+x = a+1*x); ring.
Qed.
Theorem original_no_saturation : forall xs B acc a b c d e,
  trit a -> trit b -> trit c -> trit d -> trit e ->
  Z.abs acc + mass (map snd xs) <= B ->
  original_dot B acc [a;b;c;d;e] xs = acc + sum (terms [a;b;c;d;e] xs).
Proof.
  induction xs as [|[i x] xs IH]; intros B acc a b c d e Ha Hb Hc Hd He H.
  - unfold original_dot,sum,terms; simpl; lia.
  - change (Z.abs acc + (Z.abs x + mass (map snd xs)) <= B) in H.
    pose proof (mass_nonneg (map snd xs)) as Hm.
    pose proof (nth_trit5 i a b c d e Ha Hb Hc Hd He) as Ht.
    assert (Hs : original_mac B acc (nth i [a;b;c;d;e] 0) x =
                 acc + nth i [a;b;c;d;e] 0*x).
    { apply original_mac_inside; [exact Ht|lia]. }
    change (original_dot B (original_mac B acc (nth i [a;b;c;d;e] 0) x) [a;b;c;d;e] xs =
          acc + (nth i [a;b;c;d;e] 0*x + sum (terms [a;b;c;d;e] xs))).
    rewrite Hs, IH; try assumption; [ring|].
    pose proof (Z.abs_triangle acc (nth i [a;b;c;d;e] 0*x)).
    pose proof (abs_weighted_le (nth i [a;b;c;d;e] 0) x Ht). lia.
Qed.

Definition guarded_fast (B a b c d e : Z) (xs : list (nat*Z)) :=
  if mass (map snd xs) <=? B then group5 a b c d e xs
  else original_dot B 0 [a;b;c;d;e] xs.
Theorem guarded_fast_exact : forall xs B a b c d e,
  Forall valid_index xs ->
  trit a -> trit b -> trit c -> trit d -> trit e ->
  guarded_fast B a b c d e xs = original_dot B 0 [a;b;c;d;e] xs.
Proof.
  intros xs B a b c d e H Ha Hb Hc Hd He.
  unfold guarded_fast. destruct (mass (map snd xs) <=? B) eqn:Hguard.
  - apply Z.leb_le in Hguard.
    rewrite (original_no_saturation xs B 0 a b c d e Ha Hb Hc Hd He) by (simpl; lia).
    rewrite Z.add_0_l. symmetry. apply group5_exact. exact H.
  - reflexivity.
Qed.
Print Assumptions guarded_fast_exact.
