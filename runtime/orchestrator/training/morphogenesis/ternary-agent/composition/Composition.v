(* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 *)
From Coq Require Import Bool List.
Require Import SymbolicLife.
Import ListNotations.
(* Shape of the concrete typed AST emitted by DSSS:
   (T v0 (T v1 -1 v2) 1). *)
Definition typedLife (three alive two : trit) : trit :=
  selectT three (selectT alive D two) A.
Theorem typed_boolean : forall three alive two : bool,
  typedLife (enc three) (enc alive) (enc two) =
  enc (orb three (andb alive two)).
Proof. intros [] [] []; reflexivity. Qed.
Theorem typed_wrapper_consensus : forall s three alive two,
  selectT s (typedLife three alive two) (typedLife three alive two) =
  typedLife three alive two.
Proof. intros; apply selector_consensus. Qed.
Theorem typed_matches_existing_grammar : forall c a b d e f g h i,
  let xs := [a;b;d;e;f;g;h;i] in
  typedLife (enc (Nat.eqb (count xs) 3)) (enc c)
            (enc (Nat.eqb (count xs) 2)) = grammar c xs.
Proof.
  intros c a b d e f g h i. simpl.
  transitivity (classical c [a;b;d;e;f;g;h;i]).
  - unfold classical; apply typed_boolean.
  - symmetry; apply classical_grammar_512.
Qed.
Print Assumptions typed_boolean.
Print Assumptions typed_wrapper_consensus.
Print Assumptions typed_matches_existing_grammar.
