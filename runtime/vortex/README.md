# ERRANT-GGML — Sovereign Tensor Operations

Sovereign tensor operations with linear capabilities and a
WORM-sealed audit trail. This is an integration, not a new
PUEIR version and not a duplicate kernel: the executable
implementation is the base-only Haskell module
(`ErrantGGML.hs`); the WIT contract, the Smalltalk, and the
Clojure resonance are its interface and companion
implementations, preserved verbatim.

## Files

- `ErrantGGML.hs` — Corrected ERRANT-GGML module (base
  only). Every seal is a real SHA-256 via the native
  SEDP-002 `Sha256` (in `compiler/pueir/common/src/`). Every
  dimension check is total. No placeholders. Compiles
  with `-Wall`, 0 warnings.
- `ErrantGGMLDriver.hs` — Driver. Run from a clean state;
  exit 0. See `SNAKLTALK-LINEAR-OBJECT-NATIVE-WORLD-INTEGRATION-2026-12-30.txt`
  for the full check list.
- `LinearObject.hs` — Enforceable ownership semantics.
  Every owned resource carries OBJECT_ID, RESOURCE_KIND,
  OWNER_CAPABILITY, WORLD_ID, WORLD_EPOCH, WORKER_LEASE,
  BORROW_STATE, CONTENT_SEAL, LIFECYCLE_STATE.
  Operations: ALLOCATE, BORROW, RETURN, TRANSFER, SEAL,
  DROP, REVOKE, PRUNE.
- `LinearObjectDriver.hs` — Driver: 31/31 checks pass,
  16 negative controls rejected, 0 live resource leaks.
- `errant-ggml.wit` — WIT contract, package
  `snapkitty:errant-ggml@0.1.0`. Preserved verbatim. See
  `WIT-AUDIT-2026-12-30.md` and `wit-audit.md`. Status:
  PRESERVED, NOT EXECUTED (no WASM component runtime here).
- `snakltalk.st` — SNAKLTALK Smalltalk, supplied verbatim
  (647 lines). 15 classes, 97 methods. NOT executed (no
  authentic Smalltalk runtime available; not translated).
- `snakltalk-vortex.st` — Vortex corrections and
  extensions, written under the user's refinement
  instruction (708 lines). Load after `snakltalk.st`. Real
  FIPS 180-4 SHA-256 in Smalltalk, canonical
  length-prefixed seals, per-message capability
  authorization, civilization-only grants, WormChain seal
  recomputation, the missing `vote:` method, the
  VortexAgent extension, the deterministic inference cycle,
  and the 10-field world checkpoint. See
  `SNAKLTALK-VORTEX-REFINEMENT-2026-12-30.md`.
- `snakltalk-test.st` — Exercises the Vortex corrections
  (SHA-256 vectors, tamper rejection, authorization, vote,
  cycle, checkpoint fields). Unrun (no Smalltalk runtime).
- `resonance.clj` — `sovereign.resonance`, the Clojure
  photon-resonance bridge. Preserved verbatim. NOT executed
  under Clojure (no Clojure runtime); the math is
  independently verified by `ResonanceVerify.hs`.
- `ResonanceVerify.hs` — Independent verification of the
  resonance math (base only, exact Fibonacci reduction).
  TRS = 174.4φ + 106.8 ≈ 388.985128, matches the canon;
  norm exact −1916/5 = −383.2. The resonance value is NOT
  an acceptance credential.

## Build and run

The Haskell modules need the native `Sha256` from the
PUEIR common package (`compiler/pueir/common/src/` on this branch)
and a GHC that can link `libgmp` (if the linker cannot
find `-lgmp`, pass `-L` pointing at a directory containing
a `libgmp.so` symlink to the runtime `libgmp.so.10`).

```sh
ghc-8.10.7 -Wall -O2 -hide-all-packages -package base \
  -i. -ipueir/common/src ErrantGGMLDriver.hs -o errant-driver
./errant-driver          # exit 0
ghc-8.10.7 -Wall -O2 -hide-all-packages -package base \
  -i. -ipueir/common/src LinearObjectDriver.hs -o linear-driver
LANG=C.utf8 LC_ALL=C.utf8 ./linear-driver   # 31/31
```

## Status

ERRANT_GGML_DRIVER_EXIT=0. TENSOR_SEAL_VERIFIED=True.
WORM_CHAIN_VERIFIED=True (canonical length-prefixed
framing; tampered chains rejected). SMALLTALK_NATIVE_EXECUTION
and CLOJURE_EXECUTION_STATUS are NOT RUN (no runtimes).
LINEAR_OBJECT_CHECKS=31/31. OWNERSHIP_VIOLATIONS_REJECTED=16.
WIT_CONTRACT_STATUS=PRESERVED, NOT EXECUTED.
NEW_DEPENDENCIES=0. HISTORICAL_DEBT=156.
ACCEPTANCE_STATUS=DEADLOCK.

A content hash establishes integrity relative to a trusted
reference; it is not ownership authority.
