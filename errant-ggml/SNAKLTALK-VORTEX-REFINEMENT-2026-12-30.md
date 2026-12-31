# SNAKLTALK — Vortex refinement (main chat, 2026-12-30)

Refines the base integration (evidenced in
`SNAKLTALK-LINEAR-OBJECT-NATIVE-WORLD-INTEGRATION-2026-12-30.txt`,
written by the parallel chat at 20:00). The base assignment
was independently re-verified here from clean state; this
file records the refinement from the 19:53:59 message: the
Vortex checkpoint architecture, the three corrections to the
supplied code, and the deterministic inference cycle.

Preserves the PUEIR consolidation freeze. No new PUEIR
versions. No duplicate kernel. No push. No merge.

## Independent re-verification of the base (clean state, this chat)

- ERRANT-GGML driver: rebuilt from source in /tmp/snak-clean,
  exit 0. 35 checks True, 0 False. All tamper rejections pass:
  wrong seal, unframed junk, truncated framed entry,
  well-framed wrong seal, modified tensor seal field.
  ERRANT_GGML_DRIVER_EXIT=0, TENSOR_SEAL_VERIFIED=True,
  WORM_CHAIN_VERIFIED=True.
- LinearObject driver: rebuilt, exit 0 (needs LANG=C.utf8;
  under the POSIX locale the em-dash/phi output aborts with
  "commitBuffer: invalid argument" — a locale issue, not a
  logic failure). 31/31 PASS, 0 FAIL.
  OWNERSHIP_VIOLATIONS_REJECTED=16, LIVE_RESOURCE_LEAKS=0.
- ResonanceVerify: rebuilt, exit 0. TRS exact 174.4phi+106.8,
  num 388.9851276379817, canon 388.985128 matches (<1e-6).
  Norm exact Rational -1916/5 = -383.2.
- Native Lisp world: full lifecycle run from clean state in
  /tmp/snak-world (world.p + world-restore.p + endworld-test.p):
  START epoch 1; SPAWN d1/d2/d3; duplicate spawn rejected;
  EXECUTE d1 done; double-execute, expired execute, unknown
  demon all rejected; PRUNE at now=50 removed 2 (d1 done,
  d2 expired), kept d3; SAVE-WORLD quiesced d3, image saved.
  Image hashed externally after save:
  `0f8baf9830b70ff6705cb670c531b809c5d6986396aa304597f84e78da9b3f5a`.
  RESTORE in a fresh process: epoch 1 -> 2, d3 re-registered
  quiesced -> idle, evidence preserved, clean exit; image
  hash still matches after restore (sha256sum -c OK).
  END-WORLD: demons [], started false, image untouched.
  NATIVE_WORLD_SAVED=YES, NATIVE_WORLD_RESTORED=YES,
  DEMON_WORKERS_PRUNED=2.

## SNAKLTALK dedup (this chat, byte comparison)

The three received copies are the same file: copy C (seq 902)
== the first 17,982 chars of copy A (seq 900); copy A continues
with "Last part to add and integrate" + the file again. The
canonical `snakltalk.st` (SHA-256
`80f38db7a4979ad1dde66e899b8477c512b7e002952c9529acf63651db9a034a`)
is copy C with exactly two edge repairs (opening `"` on line 1,
closing `).` at the end). Discovery (15 classes, 97 methods,
lifecycle, 12 defects) is in `snakltalk-discovery.md`.

## The refinement — corrections file

`snakltalk-vortex.st` (31,301 bytes, 708 lines, SHA-256
`8c324510a44104f1eaa0cff51458ec651a1ca7edc703832b37875691482a355b`).
Loads after `snakltalk.st`; the supplied file is preserved
byte-for-byte, and only the methods the corrections require
are overridden. SHA-256 of the file itself is recorded
because the file was deleted from disk once by a concurrent
cleanup in the parallel chat (20:00–20:01) and rewritten
from the delivered content at 20:04; verify the hash above
before running it.

Corrections (each marked in the file):

1. `self perform: aMessage` now verifies the capability
   authorizes THAT message. KernelCap carries an explicit
   `operations` list; an empty list authorizes nothing (fail
   closed). `execute:cap:` checks hold, then authorization,
   then consumes, then performs.
2. No seal hashes `self asString`. Every seal hashes a
   canonical length-prefixed encoding (the same framing as
   the Haskell WORM chain), so the Smalltalk and Haskell
   sides agree: Tensor seal = SHA256(`[2,3]|f32`) =
   `4b101ed0b5f90c982f0a3f988e87bf4d273f8202d3b113377725ead29cc3bede`
   (verified against sha256sum). SHA256 itself is a real
   FIPS 180-4 implementation in pure Smalltalk (the supplied
   code called it in 14 places but never defined it).
3. `lin`: no `lin` annotation exists in the supplied source
   (grep: zero matches). Nothing to enforce; linear semantics
   are the consume protocol here and the LinearObject registry
   on the Haskell side.
4. `addCapability:` refuses self-granting. Only
   `VortexCivilization>>grantCapability:operations:to:` grants,
   only from the allowed list (`observe sealState reportStatus
   actSeal actVerifyChain`), only to a member agent.
5. WormChain: Dictionary access corrected (`at: #previous` /
   `at: #seal`); `verify` recomputes every seal from the
   stored canonical input (links alone no longer suffice);
   chains of any length are verified.
6. `VortexAgent>>vote:` implemented (was missing; the
   civilization sent it to every agent). Capability-based:
   #for if a held capability authorizes the proposal, else
   #against.
7. VortexAgent extended, not replaced: knowledge, goals,
   worldEpoch, lease, evidence, reasoningTrace.
8. SealedImage seals the actual saved image bytes
   (`ObjectMemory snapshot:` then read + hash), not the
   image name.
9. `TensorOps>>matmul:` rejects incompatible dimensions.
10. `ModelOps>>loadModel:weights:` validates WASM magic
    bytes and parses the weights metadata file, mirroring
    the Haskell loadModel.

Vortex checkpoint (per the refinement table): worldImage,
imageHash, previousSeal, agentIdentity, capabilityState,
reasoningTrace, executionEvidence, worldEpoch,
outstandingGoals, outstandingDebt (156, the ledger value).
The image is saved first, then hashed from the saved file
bytes, then sealed — no circular dependency. The
deterministic inference cycle is implemented as
`runInferenceCycle`: EXAMINE -> SELECT -> DERIVE ->
VALIDATE -> EXECUTE -> COLLECT -> UPDATE -> CHECKPOINT,
returning #continue / #deadlock / #end. The Demon is the
agent; the image is its persistent state; the WORM chain
is its history; Plumbline determines whether it continues
to exist.

`snakltalk-test.st` (7,501 bytes) exercises the corrections:
SHA256 vectors, the Tensor seal against the Haskell value,
WormChain tamper rejection, capability authorization
(allowed/denied/not-held), self-grant rejection, disallowed
grant, non-member grant, vote, matmul guard, seal
round-trip and forged-seal rejection, the inference cycle
(continue, continue, deadlock) and all ten checkpoint fields.

## What is NOT yet executed

SMALLTALK_NATIVE_EXECUTION=NOT RUN. No authentic Smalltalk
runtime exists on this host (no gst, squeak, pharo, cuis;
`find` over the filesystem found none). `apt-get install -s
gnu-smalltalk` reports "Unable to locate package
gnu-smalltalk": the apt lists are empty (/var/lib/apt/lists
holds only auxfiles/lock/partial) although universe is
enabled in ubuntu.sources — an `apt-get update` would be
needed first. Installing a runtime is not authorized, so
the corrections file and the test script are written and
ready but unrun. The Smalltalk was NOT translated into
Python, Haskell, or another substitute runtime.

CLOJURE_EXECUTION_STATUS=NOT RUN. No `clojure` binary;
only /usr/bin/java; no clojure jar, no sicmutils. Installing
Clojure + sicmutils is not authorized. The resonance math is
independently verified by the Haskell driver (above).

WIT_CONTRACT_STATUS=PRESERVED, NOT EXECUTED (audited;
see `wit-audit.md` and the parallel chat's
`WIT-AUDIT-2026-12-30.md`). No WebAssembly component
runtime is available; no component execution is claimed.
Additional findings here: `quantize-int4` is declared in
the WIT and implemented in Haskell but missing from the
supplied Smalltalk; the Haskell seal timestamp is monotonic
CPU-time, not ISO 8601; verify-seal/verify-model consume
the resource they verify in the WIT signature (the parallel
chat's audit) — verification should borrow, not consume.

## Completion evidence

ERRANT_GGML_DRIVER_EXIT=0
TENSOR_SEAL_VERIFIED=True
WORM_CHAIN_VERIFIED=True
SMALLTALK_NATIVE_EXECUTION=NOT RUN (no authentic Smalltalk runtime available; corrections + test written, awaiting install authorization)
LINEAR_OBJECT_CHECKS=31/31
OWNERSHIP_VIOLATIONS_REJECTED=16
WIT_CONTRACT_STATUS=PRESERVED, NOT EXECUTED
NATIVE_WORLD_SAVED=YES
NATIVE_WORLD_RESTORED=YES
DEMON_WORKERS_PRUNED=2
LIVE_RESOURCE_LEAKS=0
STALE_CAPABILITIES_REJECTED=16
CLOJURE_EXECUTION_STATUS=NOT RUN (no Clojure runtime available; math independently verified by Haskell)
HISTORICAL_DEBT=156
CUMULATIVE_PROTOCOL_VIOLATIONS=5
NEW_DEPENDENCIES=0
ACCEPTANCE_STATUS=DEADLOCK

No Python. No duplicate source trees. No new PUEIR
versions. No unauthorized dependency installation. No
unauthorized repository edits. No push or merge.

EVIDENCE OR SILENCE.
