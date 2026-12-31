# PLUMBLINE-004C — World reconstruction

```sh
sh research/plumbline-004/world-reconstruction/check.sh
sh research/plumbline-004/world-reconstruction/check-poplog.sh
```

Optional argument: new directory for raw logs, manifests and native images.
`SBCL` and `POPLOG` select the previously used runtime executables.

## Contracts

| Artifact | Anchor/check |
|---|---|
| Ordered QA5 input journal | Existing PLUMBLINE-002 fixture and source hashes |
| QA5 expected outcome | Existing 83 ledger, 8 event, 14 hypothesis-only records; four explicit fresh query expectations |
| Native checkpoint | Image digest held by shell outside runtime; validate before loading |
| Replay suffix | Exact prefix/suffix recombination against anchored journal; digest before execution |
| Poplog lifecycle journal | Original world.p lifecycle, logical clock 50, and expected accept/reject outcomes |
| Poplog canonical state | Existing world-state.txt including epoch, worker registry, status, lease, evidence |

QA5 uses the existing `process-record` and `supported` operations for both paths.
Full replay and cuts after input 9, 14, 21 compare complete canonical
state, ledger, events, hypotheses and fresh queries. Ledger serialization sorts
copies; it does not change the underlying ledger. The native core digest is
not the canonical state digest. Logical input has no random or wall-clock
dependencies in this fixture.

Poplog uses original `world.p` and `world-restore.p` for image creation and
restoration. The journal replay invokes the original spawn, execute, prune,
quiesce and state-writing routines; the one-worker epoch/lease re-registration
reference is explicit in the anchored fixture and checked against native
restoration. Both paths must match the committed state (epoch 2, one idle
worker demon-d3 at lease 1000, preserved evidence reference). Four original
negative lifecycle events reject on both paths.

The reference files and image/suffix manifests remain unchanged during the
gates; tampered copies of the image and event journal are refused before
execution. The local digest manifest is an integrity comparison, not a proof
of authority or resistance to same-user modification.

## Observed bounded run

`evidence/` separates canonical equivalence from physical image identities
and timing. These wall times include process startup and native execution;
restore times include controller hash verification. Timing and image digests
are run-specific, not expected deterministic outputs. No production ATS
capability, real worker process, tensor handle, clock-driven event,
cryptographic WORM chain, or cross-runtime transaction is reconstructed here.
Those remain distinct integration obligations.
