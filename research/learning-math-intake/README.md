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
