(* Copyright (C) 2026 AHMADALIPARR *)
(* Concrete M-style syntax only. Semantic values are the original Coq types. *)
Require Import ZArith QArith String Ascii List Bool.
Require Import WolframSemantics.
Import ListNotations.
Open Scope string_scope.
Open Scope nat_scope.


Inductive token :=
| TName (s : string) | TString (s : string) | TInt (z : Z)
| TRational | TLBr | TRBr | TLCur | TRCur | TComma | TBlank
| TDelayed | TSemi.

Definition code := nat_of_ascii.
Definition between (lo hi : nat) (c : ascii) : bool :=
  (lo <=? code c)%nat && (code c <=? hi)%nat.
Definition digit := between 48 57.
Definition name_start (c : ascii) : bool :=
  between 65 90 c || between 97 122 c || Nat.eqb (code c) 36.
Definition name_char (c : ascii) : bool := name_start c || digit c.
Definition whitespace (c : ascii) : bool :=
  existsb (Nat.eqb (code c)) [9; 10; 13; 32].

Fixpoint take_while (p : ascii -> bool) (cs : list ascii)
  : list ascii * list ascii :=
  match cs with
  | [] => ([], [])
  | c :: rest =>
      if p c then let '(xs, ys) := take_while p rest in (c :: xs, ys)
      else ([], cs)
  end.

Definition decimal (cs : list ascii) : Z :=
  fold_left (fun z c => (10 * z + Z.of_nat (code c - 48))%Z) cs 0%Z.

Definition hex_digit (c : ascii) : option nat :=
  if digit c then Some (code c - 48)%nat
  else if between 65 70 c then Some (code c - 55)%nat
  else if between 97 102 c then Some (code c - 87)%nat
  else None.

(* Literal bytes are preserved; escapes are deliberately finite. *)
Fixpoint quoted (cs : list ascii) : option (list ascii * list ascii) :=
  match cs with
  | [] => None
  | c :: rest =>
      match code c with
      | 34 => Some ([], rest)
      | 92 =>
          match rest with
          | [] => None
          | e :: tail =>
              if Nat.eqb (code e) 120 then
                match tail with
                | hi :: lo :: suffix =>
                    match hex_digit hi, hex_digit lo, quoted suffix with
                    | Some h, Some l, Some (xs, ys) =>
                        Some (ascii_of_nat (16 * h + l) :: xs, ys)
                    | _, _, _ => None
                    end
                | _ => None
                end
              else let decoded :=
                match code e with
                | 34 => Some 34 | 92 => Some 92 | 110 => Some 10
                | 114 => Some 13 | 116 => Some 9 | _ => None
                end in
              match decoded, quoted tail with
              | Some n, Some (xs, ys) => Some (ascii_of_nat n :: xs, ys)
              | _, _ => None
              end
          end
      | _ =>
          if (32 <=? code c)%nat && negb (Nat.eqb (code c) 127) then
            match quoted rest with
            | Some (xs, ys) => Some (c :: xs, ys)
            | None => None
            end
          else None
      end
  end.

Definition lex_one (cs : list ascii) : option (token * list ascii) :=
  match cs with
  | [] => None
  | c :: rest =>
      if digit c then
        let '(ds, tail) := take_while digit rest in
        Some (TInt (decimal (c :: ds)), tail)
      else if name_start c then
        let '(ns, tail) := take_while name_char rest in
        let s := string_of_list_ascii (c :: ns) in
        Some (if String.eqb s "Rational" then TRational else TName s, tail)
      else match code c with
      | 45 => (* minus belongs only to an integer literal *)
          match take_while digit rest with
          | ([], _) => None
          | (ds, tail) => Some (TInt (- decimal ds)%Z, tail)
          end
      | 34 =>
          match quoted rest with
          | Some (xs, ys) => Some (TString (string_of_list_ascii xs), ys)
          | None => None
          end
      | 64 => (* @"..." is an explicitly quoted symbol, not a string *)
          match rest with
          | q :: tail =>
              if Nat.eqb (code q) 34 then
                match quoted tail with
                | Some (xs, ys) => Some (TName (string_of_list_ascii xs), ys)
                | None => None
                end
              else None
          | [] => None
          end
      | 91 => Some (TLBr, rest) | 93 => Some (TRBr, rest)
      | 123 => Some (TLCur, rest) | 125 => Some (TRCur, rest)
      | 44 => Some (TComma, rest) | 95 => Some (TBlank, rest)
      | 59 => Some (TSemi, rest)
      | 58 =>
          match rest with
          | e :: tail => if Nat.eqb (code e) 61 then Some (TDelayed, tail) else None
          | [] => None
          end
      | _ => None
      end
  end.

Fixpoint lex_fuel (fuel : nat) (cs : list ascii) : option (list token) :=
  match cs with
  | [] => Some []
  | c :: rest =>
      match fuel with
      | O => None
      | S f =>
          if whitespace c then lex_fuel f rest
          else match lex_one cs with
          | Some (t, tail) =>
              match lex_fuel f tail with
              | Some ts => Some (t :: ts)
              | None => None
              end
          | None => None
          end
      end
  end.

Definition lex (s : string) : option (list token) :=
  lex_fuel (String.length s) (list_ascii_of_string s).

Definition closes (curly : bool) (t : token) : bool :=
  match t with TRCur => curly | TRBr => negb curly | _ => false end.

Definition parsed (A : Type) := option (A * list token).

(* Grammar descent is bounded by caller-independent token count. Repeated
   application suffixes associate to the left. No reduction or lookup occurs. *)
Fixpoint parse_expr (fuel : nat) (ts : list token) : parsed expr :=
  match fuel with
  | O => None
  | S f =>
      let atom : parsed expr :=
        match ts with
        | TInt z :: rest => Some (ENum (inject_Z z), rest)
        | TString s :: rest => Some (EStr s, rest)
        | TName s :: rest => Some (ESym s, rest)
        | TRational :: TLBr :: TInt n :: TComma :: TInt d :: TRBr :: rest =>
            if (0 <? d)%Z then Some (ENum (Qmake n (Z.to_pos d)), rest) else None
        | TLCur :: TRCur :: rest => Some (EList [], rest)
        | TLCur :: rest =>
            match parse_args f true rest with
            | Some (args, tail) => Some (EList args, tail)
            | None => None
            end
        | _ => None
        end in
      match atom with
      | Some (h, rest) => parse_suffix f h rest
      | None => None
      end
  end
with parse_suffix (fuel : nat) (h : expr) (ts : list token) : parsed expr :=
  match fuel with
  | O => None
  | S f =>
      match ts with
      | TLBr :: TRBr :: rest => parse_suffix f (EApp h []) rest
      | TLBr :: rest =>
          match parse_args f false rest with
          | Some (args, tail) => parse_suffix f (EApp h args) tail
          | None => None
          end
      | _ => Some (h, ts)
      end
  end
with parse_args (fuel : nat) (curly : bool) (ts : list token) : parsed (list expr) :=
  match fuel with
  | O => None
  | S f =>
      match parse_expr f ts with
      | Some (e, TComma :: rest) =>
          match parse_args f curly rest with
          | Some (es, tail) => Some (e :: es, tail)
          | None => None
          end
      | Some (e, t :: tail) => if closes curly t then Some ([e], tail) else None
      | _ => None
      end
  end.

Definition token_budget (ts : list token) : nat := (4 * List.length ts + 4)%nat.

Definition parse_pat (fuel : nat) (ts : list token) : parsed pat :=
  match ts with
  | TName n :: TBlank :: TName h :: rest => Some (PBlankH n h, rest)
  | TName n :: TBlank :: TRational :: rest => Some (PBlankH n "Rational", rest)
  | TName n :: TBlank :: rest => Some (PBlank n, rest)
  | _ =>
      match parse_expr fuel ts with
      | Some (e, rest) => Some (PLit e, rest)
      | None => None
      end
  end.

Fixpoint parse_pats (fuel : nat) (ts : list token) : parsed (list pat) :=
  match fuel with
  | O => None
  | S f =>
      match parse_pat f ts with
      | Some (p, TComma :: rest) =>
          match parse_pats f rest with
          | Some (ps, tail) => Some (p :: ps, tail)
          | None => None
          end
      | Some (p, TRBr :: rest) => Some ([p], rest)
      | _ => None
      end
  end.

Definition complete {A : Type} (r : parsed A) : option A :=
  match r with Some (v, []) => Some v | _ => None end.

Definition read_expr (s : string) : option expr :=
  match lex s with
  | Some ts => complete (parse_expr (token_budget ts) ts)
  | None => None
  end.

Definition read_pattern (s : string) : option pat :=
  match lex s with
  | Some ts => complete (parse_pat (token_budget ts) ts)
  | None => None
  end.

(* A definition is data in the original ordered defs format. This is NOT
   an operational SetDelayed rule; the caller controls installation. *)
Definition read_downvalue (s : string) : option (string * downvalue) :=
  match lex s with
  | Some (TName n :: TLBr :: rest) =>
      let fuel := token_budget rest in
      let ps :=
        match rest with
        | TRBr :: tail => Some ([], tail)
        | _ => parse_pats fuel rest
        end in
      match ps with
      | Some (patterns, TDelayed :: body) =>
          match complete (parse_expr fuel body) with
          | Some e => Some (n, (patterns, e))
          | None => None
          end
      | _ => None
      end
  | _ => None
  end.

Fixpoint parse_seq (fuel : nat) (ts : list token) : option (list expr) :=
  match fuel with
  | O => None
  | S f =>
      match parse_expr f ts with
      | Some (e, []) => Some [e]
      | Some (e, TSemi :: rest) =>
          match parse_seq f rest with
          | Some es => Some (e :: es)
          | None => None
          end
      | _ => None
      end
  end.

Definition read_sequence (s : string) : option (list expr) :=
  match lex s with Some ts => parse_seq (token_budget ts) ts | None => None end.

