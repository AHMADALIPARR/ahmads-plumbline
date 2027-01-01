# M-expression grammar

A bounded, Wolfram-style surface grammar for the **original** `WolframSemantics.v`.
The executable parser produces that module's `expr`, `pat`, `downvalue` and
expression-list values directly. There is no separate AST or evaluator.
This is a Plumbline grammar, not a full Wolfram Language implementation or a
historical Lisp M-expression compatibility claim. S-expression transport is a
separate interface.

## Concrete syntax (EBNF)

```ebnf
expr       = atom, { "[", [ args ], "]" } ;
atom       = integer | rational | string | symbol | list ;
args       = expr, { ",", expr } ;
list       = "{", [ args ], "}" ;
rational   = "Rational", "[", integer, ",", positive-integer, "]" ;
integer    = [ "-" ], digit, { digit } ;
symbol     = identifier | "@", string ;
identifier = letter-or-dollar, { letter-or-dollar | digit } ;
pattern    = symbol, "_", [ head-name ] | expr ;
head-name  = symbol | "Rational" ;
definition = symbol, "[", [ pattern, { ",", pattern } ], "]", ":=", expr ;
sequence   = expr, { ";", expr } ;
string     = '"', { escaped-byte | raw-byte }, '"' ;
```

- `letter-or-dollar`: ASCII A–Z, a–z or dollar sign; `digit`: ASCII 0–9.
  Bare `Rational` is reserved for the rational literal or typed pattern head.
  Use `@"Rational"` for an actual symbol or application of that symbol.
- `positive-integer`: integer token whose numeric value is strictly positive.
  Numerator and denominator are kept unreduced, including `Rational[2,2]`.
  This preserves the original distinction between mathematical equality
  (`expr_eqb`) and head classification (`head_name`).
- Quoted strings are byte-preserving. Raw bytes 32–255 except 34, 92 and 127
  are accepted. Escapes are `\"`, `\\`, `\n`, `\r`, `\t`, and
  `\xHH` (two hexadecimal digits, either case). Quoted symbols preserve the
  same byte domain, including empty names. UTF-8 is treated as bytes, with no
  normalization. The underscore is a pattern delimiter, not an identifier
  character. Unnamed blanks and nested patterns are not in the Coq contract.
- Spaces, tabs, LF and CR separate tokens outside strings; no whitespace is
  permitted inside an integer, identifier, escape or the `:=` token.
  All public readers consume the entire input. Malformed input returns
  `None`. Application suffixes associate left-to-right; argument order is
  unchanged. No generic infix arithmetic, implicit multiplication or
  approximate decimal literals are admitted.

## Direct semantic constructors

| Input | Original Coq value |
|---|---|
| `Rational[3,7]` | `ENum (Qmake 3 7)` |
| `"hello"` | `EStr "hello"` |
| `x` | `ESym "x"` |
| `{1,2}` | `EList [ENum 1; ENum 2]` |
| `List[1,2]` | `EApp (ESym "List") [ENum 1; ENum 2]` |
| `Plus[x,2]` | `EApp (ESym "Plus") [ESym "x"; ENum 2]` |
| `f[1][2]` | `EApp (EApp (ESym "f") [ENum 1]) [ENum 2]` |
| `x_` | `PBlank "x"` |
| `x_Integer` | `PBlankH "x" "Integer"` |
| `3` (pattern reader) | `PLit (ENum 3)` |

The public entry points in `MExprGrammar.v` are:

```coq
read_expr      : string -> option expr
read_pattern   : string -> option pat
read_downvalue : string -> option (string * downvalue)
read_sequence  : string -> option (list expr)
```

`f[x_,x_] := Times[2,x]` produces an ordered definition entry suitable
for the original `apply_defs`. It does not install definitions or add a
`SetDelayed` evaluation rule. `Set[x,1];Plus[x,2]` produces a list in
source order, suitable for `eval_seq`. Parsing does not execute either
expression. For `Dot[G1,G2]` versus `Dot[G2,G1]`, no reordering or
canonicalization occurs. Evaluation coverage remains exactly the original
contract: parse success does not imply an `eval` derivation.

## Native Coq qualification

From `research/smp-bridge`, using Coq 8.20.1:

```sh
coqc -Q original '' original/WolframSemantics.v
coqc -Q original '' -Q grammar '' grammar/MExprGrammar.v
coqc -Q original '' -Q grammar '' grammar/MExprGrammarCheck.v
```

The checks use actual original constructors, `expr_eqb`, `head_name` and
`apply_defs`. They include repeated-variable consistency, first-match
selection, raw rational representation, list/application separation,
ordered nested application, all 256 escaped byte values for strings and
symbols, malformed inputs, depth 128 and width 256. Fuel bounds structural
recursion by the input length or token count. These finite executable checks
are not a universal proof of grammar completeness or parser complexity.
No S-expression bridge, changed semantics, runtime dependency, or change to
the original evaluator is included.
