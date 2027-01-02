# Learning mathematics intake

Single draft intake branch for user-supplied mathematics and learning algorithms. Preserve supplied originals; place any corrected derivatives and executable evidence separately. No original runtime or frozen SOVEREIGN-COMPOSITION-002 baseline changes.

## Intake 001 — K3 entropy (HOL Light)

- Original: original/hol-light/k3_entropy.ml
- Source: Ahmad Ali Parr, dated 2026-08-03, supplied in conversation.
- Git blob: 45ed967e961f1af1f64a51132a099eb9f6407d05 (read-back text matched the submitted content; final LF).
- Status: PRESERVED / HOL LIGHT REPLAY NOT RUN.
- Referenced Coq, Lean and JavaScript artifacts are not part of this intake and their linkage is unverified.

Arithmetic review: the specified nine Hodge entries sum to 24. The normalized distribution has four entries 1/24, one entry 5/6 and four zero entries. Its Shannon entropy in nats is log(24)/6 - (5/6)*log(5/6), approximately 0.6816102690529531, not 0.831. The threshold 0.20 is nevertheless mathematically valid. An exact lower-bound proof candidate uses log(p) <= p-1 for positive p: H >= sum p(1-p) = 1 - 404/576 = 43/144 > 1/5. This is an analytical review, not a kernel-checked HOL Light proof.

The existing proof script and its hardcoded print messages remain unmodified. Require a fresh HOL Light replay, explicit theorem-type and tactic checks, and actual theorem binding verification before assigning proof credit. The Hodge distribution entropy is not by itself a quantum-randomness test, a NISQ noise guarantee, or evidence of improved learning.

Future additions belong on this same draft branch, with distinct source paths and qualification status. No execution credit from ingestion alone.

## Intake 002 — SovereignJudge (Coq / OCaml)

- Original: original/coq/SovereignJudge.v
- Source: Ahmad Ali Parr, SnapKitty Collective, 2026, supplied in conversation.
- Git blob: 0e517954400074e8471d919ed191b95e72bdacd3 (read-back text matched the submitted source, final LF).
- Status: PRESERVED / COQ REPLAY AND OCAML EXTRACTION NOT RUN.
- Contains five operational verdict constructors, three moral verdict constructors, seven Boolean action fields, a policy fold, nine critical task names, and 15 theorem declarations. Referenced Lean, Prolog, SnaklTalk, ERRANT and BOB interfaces are not independently qualified here.

Static review: the pasted header lacks its opening comment delimiter and the trailing usage comment lacks its closing delimiter. Preserve both in the original. A separate derivative must check recursive list equality syntax, list/string scope and length resolution, omega availability, all theorem scripts, output filename and extraction type mappings (in particular Coq string representation versus native OCaml string and bounded native int versus unbounded nat). Extraction is not proof of arbitrary runtime behavior.

Policy review: priority orders verdict classes, not all distinct payloads. Same-priority non-human verdicts retain the first payload; combine is not generally commutative. The empty policy list returns approve by default; human-required IDs can be discarded when escalation dominates. The critical-task predicate is only an exact string membership check, not a mandatory authorization mechanism. Do not use this original as an operational authority or bypass the existing PUEIR/ERRANT admission boundary. Boolean action predicates are supplied inputs, not evidence that real-world claims are true or lawful.

Proposed qualification: exhaustive 128 Boolean action assignments; 25 verdict-class pairs with distinct payload controls; empty/singleton/tie/ordering tests; all nine critical names and unknown-name controls; closed proof assumptions; actual OCaml extraction, compilation and parity; independent human-gate enforcement with fail-closed handling of missing policy/evidence and separate retained obligations. No source modification, runtime activation, World Tick commitment or learning credit.
