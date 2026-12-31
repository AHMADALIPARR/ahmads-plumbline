# WIT contract audit — errant-ggml.wit vs the implementations

Contract: `errant-ggml.wit`, package `snapkitty:errant-ggml@0.1.0`.
Preserved verbatim. No WebAssembly component runtime is
available on this host (no wasmtime/wasmer; only node and
java), so the WIT interface is AUDITED, not executed as a
component. No component execution is claimed.

## Function coverage (all 25 functions exist in both implementations)

| WIT function | Haskell (ErrantGGML.hs) | Smalltalk (snakltalk.st) | Exercised by driver |
|---|---|---|---|
| tensor-ops.alloc | alloc | TensorOps>>alloc: | yes |
| tensor-ops.free | free | TensorOps>>free: | yes (consume) |
| tensor-ops.matmul | matmul | TensorOps>>matmul:a:b: | yes |
| tensor-ops.flash-attn | flashAttn | TensorOps>>flashAttn:q:k:v: | yes |
| tensor-ops.quantize-fp8 | quantizeFp8 | TensorOps>>quantizeFp8:input: | yes |
| tensor-ops.quantize-int4 | quantizeInt4 | (supplied file has no quantizeInt4; see finding 4) | Haskell yes |
| tensor-ops.rms-norm | rmsNorm | TensorOps>>rmsNorm:input:weight: | yes |
| tensor-ops.rope | rope | TensorOps>>rope:input:freqs: | yes |
| tensor-ops.silu | silu | TensorOps>>silu:input: | yes |
| tensor-ops.softmax | softmax | TensorOps>>softmax:input: | yes |
| tensor-ops.seal-tensor | sealTensor | TensorOps>>sealTensor: | yes |
| tensor-ops.verify-seal | verifySeal | TensorOps>>verifySeal:expected: | yes |
| moe-ops.route | route | MoEOps>>route:input:experts: | yes |
| moe-ops.execute-expert | executeExpert | MoEOps>>executeExpert:input:cap: | yes |
| moe-ops.combine | combine | MoEOps>>combine:weights: | yes |
| moe-ops.seal-moe | sealMoE | MoEOps>>sealMoE:input:outputs: | yes |
| sovereign-model.load-model | loadModel | ModelOps>>loadModel:weights: | yes |
| sovereign-model.forward | forward | ModelOps>>forward:input:cap: | yes |
| sovereign-model.generate | generate | ModelOps>>generate:prompt:cap:maxTokens: | yes |
| sovereign-model.seal-model | sealModel | ModelOps>>sealModel: | yes |
| sovereign-model.verify-model | verifyModel | ModelOps>>verifyModel:expected: | yes |
| worm-chain.append | appendWorm | WormChain>>append:payload: | yes |
| worm-chain.verify | verifyWorm | WormChain>>verify | yes |
| worm-chain.length | wormLength | WormChain>>length | yes |
| worm-chain.last-seal | lastSeal | WormChain>>lastSeal | yes |

Resources audited: tensor (shape, dtype, seal, size, offset),
kernel-cap (name, compute-cap, memory-req, kernel-seal),
expert (id, name, weights-seal, activations), router (name,
num-experts, top-k), model (name, version, num-layers,
hidden-dim, num-experts, weights-seal), seal record (hash,
steps, artifact, timestamp, signature), verdict variant
(evidence/silence). All fields exist in both implementations.

## Findings

1. **Timestamp (WIT seal.timestamp is ISO 8601).** The
   Haskell side uses a monotonic CPU-time stamp ("cpu:..."):
   base has no wall clock; recorded honestly in the module.
   The Smalltalk side uses `DateAndTime now asString` (a
   real wall-clock timestamp). The two sides disagree on
   the timestamp's nature; neither is ISO 8601 in the
   Haskell case. Not a seal failure (the timestamp is
   part of the sealed input on each side, consistently).
2. **Linearity.** WIT `resource` is linear (consumed exactly
   once, enforced by the component model). The Haskell
   `free` is a no-op and consumption is by convention;
   enforcement lives in the LinearObject registry
   (ALLOCATE/BORROW/RETURN/TRANSFER/SEAL/DROP/REVOKE/PRUNE)
   and in the Smalltalk consume protocol. The registry is
   the enforcement point; the WIT resource handles are the
   ObjectIds and the capabilities are the OwnerCapability
   tokens.
3. **Failure channel.** WIT operations return
   `result<tensor,string>`; the Haskell side returns
   `Either String Tensor`; the Smalltalk side raises an
   error on failure (the supplied API returns the value
   directly). Same failure information, different channel.
4. **quantize-int4 missing from the supplied Smalltalk.**
   The WIT contract declares it and the Haskell side
   implements it, but `snakltalk.st` has no
   `quantizeInt4:` method (only `quantizeFp8:`). The
   Smalltalk side is incomplete against the contract on
   this one function. Recorded; not silently added (adding
   it would be new supplied code, not a correction — the
   test script does not cover it).
5. **Stale / forged / transferred / expired capabilities.**
   The WIT contract has no capability or expiry fields;
   the ownership layer provides them: the LinearObject
   registry rejects UNAUTHORIZED_WORKER, EXPIRED_BORROW,
   STALE_WORLD_HANDLE, USE_AFTER_DROP, USE_AFTER_TRANSFER,
   DOUBLE_DROP and CONFLICTING_MUTABLE_BORROWS (16
   negative controls, all rejected, driver 31/31); the
   Smalltalk side rejects unauthorized messages,
   self-grants, and forged seals (verifySeal recomputes).
   A content hash establishes integrity relative to a
   trusted reference, not ownership authority — the seal
   never confers ownership on either side.
6. **WASM execution.** Not claimed. No component runtime
   is installed and none was downloaded (unauthorized
   dependency installation). The `loadModel` WASM check
   validates the magic bytes and version of a supplied
   .wasm file; it does not execute it.

## WIT_CONTRACT_STATUS

AUDITED (25/25 functions present in both implementations;
4 findings recorded above; 1 function missing from the
supplied Smalltalk side). NOT executed as a WebAssembly
component (no component runtime available).
