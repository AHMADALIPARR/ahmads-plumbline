(* Copyright (C) 2026 AHMADALIPARR *)
Require Import ZArith QArith String Ascii List Bool.
Require Import WolframSemantics MExprGrammar.
Import ListNotations.
Open Scope string_scope.
Open Scope nat_scope.

Definition i (n : Z) := ENum (inject_Z n).
Definition sym := ESym.
Definition bytes (ns : list nat) := string_of_list_ascii (map ascii_of_nat ns).
Definition quote (s : string) := String.append (bytes [34]) (String.append s (bytes [34])).
Definition quoted_name (s : string) := String.append "@" (quote s).
Definition app (h : string) (args : list expr) := EApp (sym h) args.

Example integer : read_expr "-123" = Some (i (-123)%Z).
Proof. vm_compute. reflexivity. Qed.
Example large_integer :
  read_expr "123456789012345678901234567890" =
    Some (i 123456789012345678901234567890%Z).
Proof. vm_compute. reflexivity. Qed.
Example exact_fraction :
  read_expr "Rational[-3,7]" = Some (ENum (Qmake (-3)%Z 7%positive)).
Proof. vm_compute. reflexivity. Qed.
Example unreduced_fraction :
  read_expr "Rational[2,2]" = Some (ENum (Qmake 2%Z 2%positive)).
Proof. vm_compute. reflexivity. Qed.
Example raw_head :
  option_map head_name (read_expr "Rational[2,2]") = Some "Rational".
Proof. vm_compute. reflexivity. Qed.
Example raw_integer_head :
  option_map head_name (read_expr "Rational[2,1]") = Some "Integer".
Proof. vm_compute. reflexivity. Qed.
Example mathematical_eq :
  match read_expr "Rational[2,2]", read_expr "1" with
  | Some x, Some y => expr_eqb x y | _, _ => false end = true.
Proof. vm_compute. reflexivity. Qed.
Example string_literal : read_expr (quote "hello") = Some (EStr "hello").
Proof. vm_compute. reflexivity. Qed.
Example escaped_bytes :
  read_expr (bytes [34;92;120;48;48;92;120;70;70;92;110;92;116;92;114;92;92;92;34;34]) =
    Some (EStr (bytes [0;255;10;9;13;92;34])).
Proof. vm_compute. reflexivity. Qed.
Example symbol_literal : read_expr "x1" = Some (sym "x1").
Proof. vm_compute. reflexivity. Qed.
Example quoted_symbol : read_expr (quoted_name "x with spaces") = Some (sym "x with spaces").
Proof. vm_compute. reflexivity. Qed.
Example quoted_empty_symbol : read_expr (quoted_name "") = Some (sym "").
Proof. vm_compute. reflexivity. Qed.
Example quoted_reserved_application :
  read_expr (String.append (quoted_name "Rational") "[2,2]") = Some (app "Rational" [i 2; i 2]).
Proof. vm_compute. reflexivity. Qed.
Example empty_list : read_expr "{}" = Some (EList []).
Proof. vm_compute. reflexivity. Qed.
Example empty_app : read_expr "List[]" = Some (app "List" []).
Proof. vm_compute. reflexivity. Qed.
Example list_value : read_expr "{1,2,3}" = Some (EList [i 1; i 2; i 3]).
Proof. vm_compute. reflexivity. Qed.
Example list_application : read_expr "List[1,2,3]" = Some (app "List" [i 1; i 2; i 3]).
Proof. vm_compute. reflexivity. Qed.
Example list_distinct :
  read_expr "{1}" <> read_expr "List[1]".
Proof. vm_compute. discriminate. Qed.
Example nested_application :
  read_expr "Plus[x,Times[2,y]]" =
    Some (app "Plus" [sym "x"; app "Times" [i 2; sym "y"]]).
Proof. vm_compute. reflexivity. Qed.
Example compound_head :
  read_expr "f[1][2]" = Some (EApp (app "f" [i 1]) [i 2]).
Proof. vm_compute. reflexivity. Qed.
Example list_head : read_expr "{1}[2]" = Some (EApp (EList [i 1]) [i 2]).
Proof. vm_compute. reflexivity. Qed.
Example number_head : read_expr "3[]" = Some (EApp (i 3) []).
Proof. vm_compute. reflexivity. Qed.
Example ordered_matrix_expression :
  read_expr "Dot[G2,G1]" = Some (app "Dot" [sym "G2"; sym "G1"]).
Proof. vm_compute. reflexivity. Qed.
Example matrix_literal :
  read_expr "{{1,2},{3,4}}" = Some (EList [EList [i 1;i 2];EList [i 3;i 4]]).
Proof. vm_compute. reflexivity. Qed.
Example assignment_inert :
  read_expr "Set[x,1]" = Some (app "Set" [sym "x"; i 1]).
Proof. vm_compute. reflexivity. Qed.
Example lazy_form_inert :
  read_expr "If[True,1,Divide[1,0]]" =
    Some (app "If" [sym "True"; i 1; app "Divide" [i 1;i 0]]).
Proof. vm_compute. reflexivity. Qed.
Example blank : read_pattern "x_" = Some (PBlank "x").
Proof. vm_compute. reflexivity. Qed.
Example headed_blank : read_pattern "x_Integer" = Some (PBlankH "x" "Integer").
Proof. vm_compute. reflexivity. Qed.
Example rational_blank : read_pattern "x_Rational" = Some (PBlankH "x" "Rational").
Proof. vm_compute. reflexivity. Qed.
Example literal_pat : read_pattern "f[2]" = Some (PLit (app "f" [i 2])).
Proof. vm_compute. reflexivity. Qed.
Example exact_downvalue :
  read_downvalue "f[x_,x_] := Times[2,x]" =
    Some ("f", ([PBlank "x"; PBlank "x"], app "Times" [i 2;sym "x"])).
Proof. vm_compute. reflexivity. Qed.
Example empty_downvalue :
  read_downvalue "f[]:=7" = Some ("f", ([], i 7)).
Proof. vm_compute. reflexivity. Qed.
Example original_repeated_binding :
  match read_downvalue "f[x_,x_] := Times[2,x]" with
  | Some d => apply_defs [d] "f" [i 3;i 3] | None => None end =
    Some (app "Times" [i 2;i 3]).
Proof. vm_compute. reflexivity. Qed.
Example original_repeated_reject :
  match read_downvalue "f[x_,x_] := Times[2,x]" with
  | Some d => apply_defs [d] "f" [i 3;i 4] | None => Some (i 0) end = None.
Proof. vm_compute. reflexivity. Qed.
Example original_first_match :
  match read_downvalue "f[x_Integer]:=1", read_downvalue "f[x_]:=2" with
  | Some d1, Some d2 => apply_defs [d1;d2] "f" [i 0] | _, _ => None end = Some (i 1).
Proof. vm_compute. reflexivity. Qed.
Example sequence :
  read_sequence "Set[x,2];Plus[x,3]" =
    Some [app "Set" [sym "x";i 2]; app "Plus" [sym "x";i 3]].
Proof. vm_compute. reflexivity. Qed.
Example whitespace_ok :
  read_expr "  Plus [ 1 , 2 ] " = Some (app "Plus" [i 1;i 2]).
Proof. vm_compute. reflexivity. Qed.

Definition rejected {A : Type} (v : option A) : bool :=
  match v with None => true | Some _ => false end.
Definition bad_exprs : list string :=
  [""; "f["; "f[1,]"; "f[,1]"; "f[1}"; "{1]";
   "{1,}"; "1 2"; "1.5"; "1/2"; "Rational[1,0]"; "Rational[1,-2]";
   "Rational[x,2]"; "Rational[1,2,3]"; "f[x_]"; "x+1"; "Set[x,1];x";
   quote (bytes [92;113]); quote (bytes [92;120;48;71]); bytes [34;97];
   "@x"; "-"; "f[1]]"].
Example malformed_expressions :
  forallb (fun s => rejected (read_expr s)) bad_exprs = true.
Proof. vm_compute. reflexivity. Qed.
Example malformed_patterns :
  forallb (fun s => rejected (read_pattern s)) ["_";"x__";"x_1";"x_[y]";"x_Integer garbage"] = true.
Proof. vm_compute. reflexivity. Qed.
Example malformed_definitions :
  forallb (fun s => rejected (read_downvalue s))
    ["f[x_] = x";"f[x_,] := 1";"f[x_] := "; "f[x_] := 1;2";"f[x_] := x_"] = true.
Proof. vm_compute. reflexivity. Qed.
Example malformed_sequences :
  forallb (fun s => rejected (read_sequence s)) ["";";";"1;";";1";"1;;2"] = true.
Proof. vm_compute. reflexivity. Qed.

Definition hex_code (n : nat) : nat :=
  if (n <? 10)%nat then 48 + n else 65 + (n - 10).
Definition hex_byte (n : nat) : string :=
  bytes [34;92;120;hex_code (n / 16);hex_code (n mod 16);34].
Definition all_bytes_match (n : nat) : bool :=
  match read_expr (hex_byte n), read_expr (String.append "@" (hex_byte n)) with
  | Some (EStr a), Some (ESym b) =>
      String.eqb a (bytes [n]) && String.eqb b (bytes [n])
  | _, _ => false
  end.
Example all_256_byte_escapes :
  forallb all_bytes_match (List.seq 0 256) = true.
Proof. vm_compute. reflexivity. Qed.

Fixpoint nested_source (n : nat) : string :=
  match n with O => "x" | S k => String.append "f[" (String.append (nested_source k) "]") end.
Fixpoint nested_tree (n : nat) : expr :=
  match n with O => sym "x" | S k => app "f" [nested_tree k] end.
Example deep_application :
  read_expr (nested_source 128) = Some (nested_tree 128).
Proof. vm_compute. reflexivity. Qed.

Definition flat_source (n : nat) : string :=
  String.append "f[" (String.append
    (fold_right (fun _ acc => String.append "1," acc) "1" (repeat tt n)) "]").
Example wide_application :
  read_expr (flat_source 255) = Some (app "f" (repeat (i 1) 256)).
Proof. vm_compute. reflexivity. Qed.
