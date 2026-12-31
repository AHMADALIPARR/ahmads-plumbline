# Live QA5/Vortex evidence boundary

```sh
sh research/plumbline-005/live-evidence/produce.sh 42 1 KEEP observe 1 /tmp/live42
sh research/plumbline-005/live-evidence/check.sh
```

The controller selects datum, current epoch, claim, operation, and reward.
The producer replays the pinned PLUMBLINE-002 journal through native QA5;
only saturated results with an ancestry-valid proof and no quarantined
or conflicting claim may set the verified bit. A fresh Vortex agent receives
the existing civilization-granted observe capability, votes on the actual
operation, and records the decision as native execution-evidence data.
The civilization vote is evaluated when the member votes for the proposal.

The evidence payload reuses OmegaSeal.encodeField to bind the request, exact
fixture digest, QA5 proof or negative result and Vortex vote record. Its SHA-256
uses the existing PUEIR implementation. The output wire retains the existing
PLUMBLINE-004A frame contract with the live payload's digest. The output
directory must be new; transient proof and vote files are produced in a
controller-owned temporary directory, not read from candidate input.

The registry must independently pin the live reference frame and payload
digest and verify its current epoch. A digest is not a signature or a proof
of authority. The binder trusts the local native producer and controller
files; it does not authenticate unrelated externally supplied proof text.
The synthetic Vortex grant is not an ATS capability or persisted world
capability; only the trusted registry commits its separate transaction.
No native operation is executed by voting, and reward cannot alter the
conjunction. Runtime versions and gate results are in evidence.
