# JCL vault plan — ordered artifact-copy semantics

Source: Bio-Semantics [`templates/vault.jcl`](https://github.com/SNAPKITTYWEST/bio-semantics/blob/c1e104ac48982641207cb684c5c9cac832fdf852/templates/vault.jcl), Git blob `10acd9658aef4ef717bfaa9247b693af8569449d`, SHA-256 `bde899bc2fa7c9430942d3b02d7cec4992c29560f47186eb9b73fd10311f49bc`. Original template and its license/provenance remain upstream. The RPGLE template calls an unsupplied `RUNSTAGE`; no IBM i runtime or z/OS job is executed. This is a bounded Go JCL plan projection, not an IBM JCL interpreter.

| Original vault stage | Existing Go JCL opcode | Typed operands |
|---|---|---|
| COPYREP | SUBMIT (0) | report source ID, fresh destination ID |
| Report return | AWAIT (1) | submit instruction 1 |
| COND=(0,NE,COPYREP) | CONDITIONAL (8) | await instruction 2, expected RC 0, true target 4 |
| COPYMAN | SUBMIT (0) | manifest source ID, fresh destination ID |
| Manifest return | AWAIT (1) | submit instruction 4 |

`compiler/pueir/kernel/go/jcl_vault.go` uses the existing constructor, original numeric control opcodes and complete v2 circuit/manifest framing. The actual circuit, job, manifest and artifact IDs must be supplied; no dummy circuit is fabricated to archive a classical dataset. Existing v2 framing requires a circuit; classical-only manifest framing remains a separate obligation. Existing `JCLManifest.MarshalBinary` on its own serializes the header, not instructions. This adapter avoids claiming complete standalone v1 serialization.

The external `VaultBinding` holds four distinct nonzero artifact IDs and both source content digests. The domain-separated plan digest binds the exact v2 frame, template hash, source hashes, and destination IDs; it is not an ATS capability or a signature. The domain is distinct from algebraic gate jobs. Zero retries; explicit failure path. Reject mismatched input or altered frames, altered conditional targets, flags, source identities and operand order.

`NextVaultStep` is pure bounded status classification: report completion is necessary before the manifest may be submitted. The report must be explicitly successful, return code zero, independently verified matching digest, and a new destination. A failed, timed-out, blocked, mismatched or overwrite report skips the manifest; inconsistent ordering is rejected. Manifest failure is not a successful vault. A successful local copy of both artifacts remains local evidence, not a WORM commit. The caller must still independently verify physical copies and obtain existing ATS authority, including fresh destinations and failure handling; no report copying, registry, WORM chain, World Tick, scheduler or authority is implemented. No raw training shard is published.

## Native qualification

```sh
cd compiler/pueir/kernel/go
go test -count=1 -v -run '^TestVault' .
go test -count=1 ./...
go vet ./...
```

Executed with Go 1.24.4: all three targeted test groups passed, including 14 malformed binding/frame controls plus cross-namespace rejection, 15 pure status/ordering cases, and canonical v2 round trip. Original Go suite and vet returned exit 0. No actual artifact copy or automatic merge. This is the first narrow contract for the original vault template, not proof of all ten JCL opcode execution handlers.
