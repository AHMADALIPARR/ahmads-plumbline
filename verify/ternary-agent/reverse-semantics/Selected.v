Require Import ReverseSemantics.
Definition selected30 : expr := (App (Var 0) (App (Var 1) (Var 2) (Lit A)) (App (App (Var 1) (Var 2) (Lit A)) (Lit A) (Lit D))).
Definition certified30 : Certified 30.
Proof. exists selected30. intros [] [] []; reflexivity. Defined.
Print Assumptions certified30.
Definition selected90 : expr := (App (Var 0) (Var 2) (App (Var 2) (Lit A) (Lit D))).
Definition certified90 : Certified 90.
Proof. exists selected90. intros [] [] []; reflexivity. Defined.
Print Assumptions certified90.
