# SMP S-expression constructor bridge

Source authority: ../original/WolframSemantics.v, Git blob
0832b10b758e9279bfa5c8e80761d0f3f4cf89fc. Original Coq source unchanged.
This is a separate bounded Go codec and structural semantics port,
not an evaluator and not a change to the existing PUEIR circuit grammar.

## Wire grammar

    expr ::= (num Z positive) | (str quoted) | (sym quoted)
           | (list expr*) | (app expr expr*)
    pat  ::= (blank quoted) | (blankh quoted quoted) | (lit expr)

Z and positive are canonical decimal integers; positive is strictly
positive. Preserve the original Q numerator and denominator, including
unreduced fractions. quoted uses Go double-quoted byte-string escapes
(e.g. backslash-x-ff for a non-UTF8 byte); encoded input is valid UTF-8.
The application head is itself an expression. List values and List
applications are not conflated.

    (app (sym "Plus") (num 2 1) (num 3 1))
    (list (num 2 1) (num 3 1))
    (app (sym "List") (num 2 1) (num 3 1))
    (blankh "x" "Integer")

M-style grammar authors can target these explicit forms without
depending on Lisp's untagged atom inference. The CLI canonicalizes
one expression or one pattern from stdin, not arbitrary programs.
Input bounds: 65536 bytes, 64 expression levels, 4096 expression
nodes, 1025 characters per integer token. Printed output may require
more bytes than the input if escapes expand; bounded canonical inputs
are the tested roundtrip domain. No host evaluation.

## Structural semantics

The Go functions mirror head_name, expr_eqb, lookup, bind_one,
match_pat, match_args, subst, apply_defs. match combines the bind and
pattern operations. Rational equality uses exact big.Rat comparisons
without changing the stored raw Q. Integer head classification tests
the stored denominator for 1, as in Coq. Substitution visits the
head and arguments of an application and list items, not the inside
of the replacement itself. Ordered definitions select the first
matching name and argument pattern list. No sorting or normalization.
Matching and substitution are library-internal, exercised by tests;
the CLI only exposes the codec. No definition installer, eval,
eval_list or eval_seq implementation. No matrix execution yet.

## Native replay

    cd research/smp-bridge/sexpr
    GO111MODULE=off go test -v -count=1
    GO111MODULE=off go vet
    printf '%s\n' '(app (sym "Plus") (num 2 1) (num 3 1))' | GO111MODULE=off go run bridge.go expr

Go 1.23.2 linux/amd64: 252 expression roundtrips, 4 pattern roundtrips,
22 negative parser cases, and TestSemantics PASS; go vet exit 0.
These are locally executed fixtures, not a formal correspondence proof.
Coq/OCaml unavailable in this environment; original proof replay and
extracted reference parity are not claimed. The user reported original
Coq 8.20.1 compilation and 41 closed lemmas on the parent PR.
No application dependencies, no original edits, no new CI workflow.
