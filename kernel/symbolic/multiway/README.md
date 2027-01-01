# QLAM-MULTIWAY-001B — bounded typed hypergraph frontier

A narrow Perl-core computational interface for Plumbline. The private
symbolic interpreter and other CAS engines are not vendored here. This is a
new bounded graph successor port of the local-rule/visited-frontier method,
not another Wolfram evaluator. External PWC execution remains an optional
caller-owned process; the original private CAS stays at its original location.

## Contracts

Input: a canonical ASCII JSON object containing exactly
`graph`, an ordered `rules` array, and an explicit `budget` object.
Use `fixtures/diamond.json` as the smallest executable example.

A graph is `{"vertices":{"v":"Cell"},"edges":{"e":{"type":"A","ends":["v"]}}}`.
Hyperedge endpoints are **ordered**, edge instances have unique IDs, parallel
edges and repeated endpoints are allowed, and isolated vertices count.
A rule is:

- `id`: unique stable symbolic name.
- `vars`: map of bound variable names to vertex types.
- `fresh`: map of new variable names to vertex types, disjoint from `vars`.
- `lhs`: ordered patterns with `name,type,ends,mode`, where mode is
  `consume` or `read`. Every declared variable occurs on the left.
- `rhs`: ordered templates with `type,ends`, referring to bound or fresh
  variables only. Every new vertex must appear in a right-hand edge.

Distinct variables and distinct left edge names bind injectively; repeated
variables must agree. Matching tests edge label, arity, ordered incidence and
vertex type. At least one edge is consumed. All bindings of each ordered rule
are enumerated (not first-match evaluation). Vertices are never deleted in this
initial slice; consumed edges disappear, read edges remain, and each
right-hand edge receives a fresh ID. This is a positive finite typed grammar,
not unrestricted graph matching (no negative conditions or vertex deletion).

The public input is JSON data, not host code or an additional expression
evaluator. SMP/PUEIR transports can construct this exact packet. A live
S-expression lowering, private PWC rule-evaluation dispatch, JCL admission,
ATS leases, Vortex memory and DreamPlanet rendering are **not** claimed.

## Two explicit frontiers

```sh
perl kernel/symbolic/multiway/bin/multiway.pl explore < kernel/symbolic/multiway/fixtures/diamond.json
perl kernel/symbolic/multiway/bin/multiway.pl frontier < kernel/symbolic/multiway/fixtures/diamond.json
```

`explore` preserves concrete path occurrences and causal context. Each
structural state is interned by the lexicographically minimal complete
encoding over every type-preserving vertex relabeling, with sorted multiset
of ordered labeled edges. SHA-256 indexes this complete key; collisions are
checked against the corresponding key. It is an exact bounded factorial
canonicalizer, not an efficient general graph-isomorphism algorithm.

Logical event identity is bound to the rule data and the concrete vertex and
edge match, independent of traversal order. Fresh IDs derive from the
logical event and output index. Distinct path occurrences have their own
parent/event identities even if their canonical state is shared. Event
records include consumed and added edge snapshots, so a recorded transition
can be replayed. Dependency edges come from producer-to-reader/consumer and
prior-reader-to-consumer token dependencies, not traversal order.
Read/read overlap does not imply a dependency. Convergence lists every
recorded incoming occurrence transition for a canonical target with more
than one incoming transition. Predecessors enumerate recorded incoming
histories only; they do not infer unobserved predecessors or a global inverse.

`frontier` is the simpler visited-state quotient corresponding to the
original finite braid closure: each canonical representative is expanded
once. Its transition records retain alternate incoming representative
matches, but they are **not** causal histories. Use `explore` for that.
Isomorphic graph representatives are safe for this positive typed matching
relation, within the configured bounds; the implementation does not assign
rule authority or biological fitness to either mode.

Bounds: `depth,occurrences,transitions,matches,vertices,edges,labelings`.
The last is a per-canonicalization permutation bound. In quotient mode,
`occurrences` bounds number of representatives. A root that exceeds size
or labeling bounds is rejected with an explicit limit; other cutoffs mark
the result incomplete and report the named cut. At the depth limit the
result is conservatively incomplete. Counters are exact counts of accepted
records and attempted matches, not CPU time, energy, metabolic resources or
global physical histories. A positive growth system may never terminate
without these bounds.

The CLI accepts at most 65,536 bytes, rejects noncanonical input (including
duplicate keys), and emits deterministic JSON with status `UNADMITTED`.
Exit 0 means completed within bounds; 3 means bound/cutoff; 2 means invalid
input. The engine cannot commit World Ticks or issue ATS leases. No physical
or biological claim follows from these finite experiments.

## Reproduction

```sh
make check-multiway MULTIWAY_OUT=/tmp/new-multiway
make check-multiway-formal MULTIWAY_FORMAL_OUT=/tmp/new-formal COQC=coqc
# Optional: owner-authorized, existing private checkout; no clone or export
make check-multiway-pwc QLAMBDA_ROOT=/path/to/private/checkout MULTIWAY_PWC_OUT=/tmp/new-pwc
```

Perl core modules JSON::PP, Digest::SHA, Exporter, FindBin and Test::More only.
Coq is optional for the separate formal target. The optional PWC replay
accepts an existing local private checkout, runs its unchanged interpreter,
retains the original source parse failure and the normalized full-program
`Pick`/Sort failure as explicit negative controls, and executes the unchanged
two frontier function bodies after a separate one-line declaration repair.
It compares all positive braid words of length 0–5 on three generators
against independent pairwise adjacency and union-find; it then invokes the
original MetaCA reference. Source digests before and after must match.
Neither source nor private CAS implementation is copied into Plumbline.
If the upstream source or supported language changes, the negative controls
must be reviewed rather than treated as future failures.

## Qualification ledger

| Contract | Scope |
|---|---|
| MW-01 | typed, ordered, injective matches; repeated-variable and invalid input controls |
| MW-02 | deterministic fresh IDs; consumed/created token snapshots |
| MW-03 | 3,072 vertex renamings across 512 directed loop-allowing graphs |
| MW-04 | independent bitmask isomorphism oracle: 512 graphs, 104 classes |
| MW-05 | distinct occurrences, convergence and forward event replay |
| MW-06 | independent schedule commutation; producer/consumer dependencies |
| MW-07 | overlapping consumption and read/consume conflict controls |
| MW-08 | observed reverse history enumeration |
| MW-09 | named finite cutoffs, consumed/created counts, invalid CLI controls |
| MW-10 | typed graph specialization of positive braid relations: 364/364 neighbors and classes, 168 classes, 210 edges; external legacy and MetaCA reference parity |

`formal/EventContracts.v` proves abstract token footprint invariants,
noninterference, enabledness preservation and pointwise commutation of
independent events. This is not an extraction or machine-checked
correspondence between the Perl matcher and Coq; those remain separate
obligations. No proof of general hypergraph completeness, emergent spacetime,
adaptation or biological evolution is asserted.

New port files are under the existing Plumbline root license; no upstream
private source or license text is copied or changed.
