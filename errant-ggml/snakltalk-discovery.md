# SNAKLTALK — discovery and deduplication

## Deduplication of the three received copies

Received in the other chat (2026-12-30 19:45–19:46 PST):

- Copy A: message seq 900 (19:45:29). The file, then the line
  "Last part to add and integrate" followed by the file again
  (a double paste inside one message).
- Copy B: the second half of copy A (after the marker) — the
  same file a second time.
- Copy C: message seq 902 (19:46:xx). The file again ("I sent
  twice on accident").

Verification (byte comparison): copy C == the first 17,982
chars of copy A. Copy A continues at char 17,984 with the
"Last part" marker and the file again. All three copies are
the same file content.

Canonical file: `snakltalk.st` (17,988 chars, 22,434 bytes,
SHA-256 `80f38db7a4979ad1dde66e899b8477c512b7e002952c9529acf63651db9a034a`),
saved by the other chat = copy C with exactly two repairs,
both at the file's edges, both required for the file to parse:
- Line 1: the opening `"` was missing (the paste began with
  the `════` line and a closing quote). Added.
- End: the genesis expression was unclosed (ended at `'Ω'`
  with no `).`). Added.
No other byte differs from the received copy.

## Classes, methods, object lifecycle (as supplied)

| Class | Superclass | Instance variables | Methods |
|---|---|---|---|
| LinearObject | Object | consumed | initialize, consume, isConsumed, move |
| KernelCap | LinearObject | name, computeCap, memoryReq, kernelSeal, consumed | initialize:... , name, computeCap, memoryReq, kernelSeal, consume |
| Tensor | LinearObject | shape, dtype, seal, size, offset, consumed | initialize:dtype:, shape, dtype, seal, size, offset, consume |
| Seal | Object | hash, steps, artifact, timestamp, signature | initialize:steps:artifact:timestamp:signature:, accessors |
| Verdict | Object | type, value | initialize:value:, type, value; class>>evidence:, silence: |
| WormChain | Object | chain | initialize, append:payload:, verify, length, lastSeal |
| Expert | LinearObject | id, name, weightsSeal, activations, consumed | initialize:name:weightsSeal:activations:, accessors, consume |
| Router | LinearObject | name, numExperts, topK, consumed | initialize:numExperts:topK:, accessors, consume |
| Model | LinearObject | name, version, numLayers, hiddenDim, numExperts, weightsSeal, consumed | initialize:version:numLayers:hiddenDim:numExperts:weightsSeal:, accessors, consume |
| VortexAgent | LinearObject | name, hat, role, capabilities, wormChain, consumed | initialize:hat:role:, accessors, addCapability:, hasCapability:, execute:cap:, seal, verify:, consume |
| VortexCivilization | Object | name, agents, wormChain | initialize:, name, agents, addAgent:, removeAgent:, vote:, seal, verify: |
| SealedImage | Object | hash, wormChain | class>>seal, initialize:, hash, verify, length, class>>genesis: |
| TensorOps | Object | — | class>>alloc:, free:, matmul:a:b:, flashAttn:q:k:v:, quantizeFp8:input:, rmsNorm:input:weight:, rope:input:freqs:, silu:input:, softmax:input:, sealTensor:, verifySeal:expected: |
| MoEOps | Object | — | class>>route:input:experts:, executeExpert:input:cap:, combine:weights:, sealMoE:input:outputs: |
| ModelOps | Object | — | class>>loadModel:weights:, forward:input:cap:, generate:prompt:cap:maxTokens:, sealModel:, verifyModel:expected: |

Object lifecycle (as supplied): allocate (`new` +
`initialize:`) → use (methods consume their inputs) →
`consume` (linear, once; second consume raises) → sealed
(`seal` / `sealTensor:`) → image sealed (`SealedImage`).
There is no DROP / REVOKE / PRUNE in the supplied source;
those live in the Haskell LinearObject registry.

## Defects found in the supplied source (all fixed in snakltalk-vortex.st)

1. `SHA256` is called in 14 places but never defined.
   No seal could execute.
2. `WormChain>>verify` and `lastSeal` send `previous` /
   `seal` to a Dictionary (`(chain at: i) previous`) —
   doesNotUnderstand at runtime. Must be `at: #previous` /
   `at: #seal`.
3. `WormChain>>verify` checks link continuity only; a
   tampered seal with consistent links passes. It also
   returns true for a chain of fewer than 2 entries without
   checking anything.
4. `WormChain>>append:` uses `'0' repeat: 64` — `String>>repeat:`
   is not a standard GNU Smalltalk method.
5. `VortexAgent>>execute:cap:` checks only that the agent
   holds *some* capability, not that it authorizes *that*
   message. `perform:` then runs any message.
6. `VortexAgent>>addCapability:` lets the agent grant itself
   any capability, unrestricted.
7. `VortexAgent>>vote:` does not exist; `VortexCivilization>>vote:`
   sends it to every agent (doesNotUnderstand at runtime).
8. All seals hash `self asString` or an ambiguous
   concatenation (`shape asString , dtype`): a printable
   representation is not necessarily complete or
   deterministic, and concatenation is ambiguous.
9. `SealedImage class>>seal` hashes `Smalltalk image name`
   (a filename string), not the image content.
10. `TensorOps>>matmul:` never checks dimensions; it
    produces a wrong-shaped output silently.
11. `ModelOps>>loadModel:weights:` ignores the WASM path
    (no magic validation) and hardcodes the model fields
    instead of parsing the weights file.
12. `lin`: no `lin` annotation exists anywhere in the
    supplied source (grep: zero matches). Nothing to
    enforce; linear semantics are the consume protocol.

## VortexAgent extension (snakltalk-vortex.st)

Added instance variables: knowledge, goals, worldEpoch,
lease, evidence, reasoningTrace. Added: the deterministic
inference cycle (examine → select → derive → validate →
execute → collect → update → checkpoint), the world
checkpoint (10 fields per the assignment), capability
authorization, civilization-granted capabilities, vote:,
and the real SHA-256. The supplied classes and methods
are preserved; only the methods listed in the corrections
file are overridden, each marked with its correction.
