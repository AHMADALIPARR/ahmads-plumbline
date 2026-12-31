# Sovereign-UTQC semantic fidelity audit

Frozen Plumbline baseline `1af27f826a13345517fe83e395ff43a319c7cc2d`.
Original Sovereign-UTQC: `1071e10357339c28f8443c98d6c456a7d1715812`.
Original implementation not vendored; probes call the pinned crate APIs.

```sh
sh verify/governance/check.sh /path/to/sovereign-utqc
```

| Evidence | Result |
|---|---:|
| Original Rust governance tests | 12/12 |
| Original Rust additional stage tests | 33/33 |
| Native Rust and Haskell probe records | 187 |
| Audited claims | 84 |
| Original C1–C14 | all covered |
| Additional tagged stage claims | 44 |
| Rust / Cargo | 1.85.1 |
| Haskell | GHC 9.6.6 |

[Claims](../../evidence/governance/claims.tsv), [native records](../../evidence/governance/native.tsv),
[original tests](../../evidence/governance/original-tests.tsv), [source hashes](../../archive/milestones/v0/source-locks/research/governance-fidelity/source.sha256).

Classification is contractual, not a claim of actor intent.
`UNAUTHORIZED_SEMANTIC_CHANGE` identifies a non-equivalent behavior change
for which stage-specific authorization was not established by the recovered
artifacts. It does not prove that authorization never existed.
`POLICY_EXTENSION` identifies the changed/new policy, not a Rust defect.
`REPRODUCIBLE_DEFECT` requires a demonstrated invariant/contract mismatch;
source expectations not exercised natively are marked as such. C14 is
unproven in the audited runtime scope.

C2–C6: automatic role voting, duplicate registrations, appended votes,
strict majority and string permissions are explicit original contracts.
New explicit votes, uniqueness, epoch binding and typed roles are changed
policies. C12: the original default covenant passes by design; the port
checks added description/seal records, not independently authenticated
compliance. Both upstream suites passing does not establish semantic equivalence.

C1: ordinary synthetic seal verification still succeeds in Rust after its
steps are changed; the Haskell checkpoint rejects an altered sealed epoch.
The formats are different. C13: the Haskell per-wire count returns 4 for
a six-gate causal chain; the original gate count returns 6. Neither alone
is a general circuit-depth implementation. Full mathematical obligations
remain separate. No policy or compiler change is proposed here.

Warnings: original Rust native suite reports unused `expected` in seal
verification and unused `e` in the linear pass error mapping. The Haskell
SHA-256 nonexhaustive pattern warning is retained when emitted.
