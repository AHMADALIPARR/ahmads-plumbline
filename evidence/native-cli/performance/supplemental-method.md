# Supplemental measurements

All runs use existing Plumbline native interfaces at source revision `c2bb8f3140ac4d4b78f97decf6ad93043cb6603a`, Linux Xeon 8573C VM, one logical CPU (CPU 0). SBCL 2.5.2.debian, GNU Smalltalk 3.2.5, Node 24.24.0, GCC 14.2.0. Existing native backend binaries and saved images were recovered from the previously verified archive; no fresh Haskell or ATS recompilation is claimed. Run with the paths to the prepared backend and verified restored Lisp core:

```sh
# Configure SBCL, SBCL_HOME, GST, and any required native library paths
# for the verified recovered binaries; PREPARED is the restored native CLI directory.
mkdir "$OUT"  # fresh output directory
taskset -c 0 node "$BENCH/startup.js" \
  "$REPO/runtime/orchestrator/frontend/host.js" "$PREPARED" "$OUT"
cc -std=c99 -pedantic -Wall -Wextra -Werror -O2 \
  -I "$REPO/runtime/orchestrator/ticks" \
  "$BENCH/world-tick-timing.c" \
  "$REPO/runtime/orchestrator/ticks/world_tick.c" \
  "$REPO/runtime/orchestrator/resonance/crypto/sha256.c" -o "$OUT/tick"
taskset -c 0 "$OUT/tick" "$PREPARED/world/world.core"
```

- CLI startup measures a fresh host process from spawn to first actual `λ> ` prompt, including initialization, image save and native agent inspection. One warm-up process; ten samples, separate session directories. Warm OS page cache, not cold disk. Termination after prompt is checked; its elapsed time is outside the measurement.
- World Tick digest uses the original `wt_digest` and original SHA-256 implementation, not a substitute hash. A nine-byte synthetic three-component fixture matches the original World Tick gate; ten batches of 1,000 calls each. A separate ten-sample case reuses the independently hash-verified 32,673,488-byte native Lisp core and two synthetic three-byte controller/lattice fixtures; reads complete memory buffers. Both digests are warmed once, compared for deterministic output, and SHA-256 identities retained separately. Snapshot load time, independent storage, signatures and publication are excluded; this is digest timing, not a whole-world seal.
- Median and nearest-rank p95 follow the existing native benchmark summarizer. No RSS measured in supplemental drivers.
