# SNAKLTALK checkpoint manifest — trusted anchors

Durable storage: `sedp-006-execution/errant-ggml/checkpoints/` (goal
workspace; survives VM replacement). The `.im` files are build
artifacts and are NOT committed to the repo; this manifest is the
trusted anchor for them (text, committed to draft PR #5 with the
consolidation evidence). Each entry's SHA-256 is the WORM seal of
that checkpoint image: the seal authenticates the saved image bytes
(`SealedImage sealImageTo:` hashes the file after saving).

Working copies live in `errant-ggml/` as `vortex-agent-2-epoch-1.im`
and `vortex-agent-2-epoch-2.im` and are overwritten by re-runs; the
preserved copies below are the durable record. Verify with:
`sha256sum -c checkpoint-manifest.sha256` from `errant-ggml/` (the
sidecar covers this file) and by comparing each preserved image
against its SHA-256 below.

## Entries

### vortex-agent-2-epoch-1-a6aeec7b.im
- SHA-256: `a6aeec7bb9ca1501b376d231092f2d82df4edadb75906a9fd69c8f1bbef05f81`
- Size: 3,088,312 bytes
- Epoch: 1, agent: agent-2
- Source run: 38/38 baseline + 54/54 restore, 2026-12-30 21:20–21:24 PST
  (the SNAKLTALK-IMAGE-RESTORATION-2026-12-30.md run; vortex file
  before the `stringOf` fix and before the #completed verdict)
- Trusted hash file at that run: `expected-image-hash.txt` = a6aeec7b…f81

### vortex-agent-2-epoch-2-7f7e180b.im
- SHA-256: `7f7e180b9f528c039e45485197604f5cef05dc826ea7038c4feb71baa833ff65`
- Size: 6,171,992 bytes
- Epoch: 2, agent: agent-2
- Source run: 54/54 restore, 2026-12-30 21:24 PST (second checkpoint
  of that run; previousSeal linked to the epoch-1 seal)
- Note: ~2× epoch-1 size. Investigated (see
  SNAKLTALK-VORTEX-CONSOLIDATION-2026-12-30.md §5): a dead 3.09 MB
  ByteArray (the epoch-1 image bytes read for hashing) was still
  uncollected when the explicit saveCheckpoint snapshotted. The
  growth does not compound — the next generation returns to ~3.07 MB.

### vortex-agent-2-epoch-1-88541d2c.im
- SHA-256: `88541d2c4c1392bf3e44351cd42ad9c9b9bd1c0c8c01dc337fe1e045007bd27a`
- Size: 3,088,384 bytes
- Epoch: 1, agent: agent-2
- Source run: 38/38 baseline re-run, 2026-12-30 21:38 PST (after the
  `stringOf` fix and the #completed state-machine correction)
- Trusted hash file at that run: `expected-image-hash.txt` = 88541d2c…

### vortex-agent-2-epoch-2-b2bde20e.im
- SHA-256: `b2bde20ef0c00eebe7341050058471af9a48b83484e99efa258b69d3eb828896`
- Size: 6,172,120 bytes
- Epoch: 2, agent: agent-2
- Source run: consolidated restore 58/59, 2026-12-30 21:39 PST
  (second checkpoint; previousSeal linked; the one failing check is
  the duplicate-vote uniqueness gap, recorded in the consolidation
  evidence — not a restore failure)
- Note: same ~2× size as the previous epoch-2 (dead ByteArray, same
  mechanism; see §5 of the consolidation evidence).

## How to re-verify
1. `sha256sum checkpoints/*.im` and compare each hash to the entry above.
2. Restore a preserved copy only through `snakltalk-restore.sh`
   (external hash authentication before loading); the driver takes
   the image path and a trusted hash file as arguments.
3. The working `expected-image-hash.txt` always holds the hash of
   the CURRENT working epoch-1 image; regenerate it with
   `sha256sum vortex-agent-2-epoch-1.im | awk '{print $1}' >
   expected-image-hash.txt` (no trailing newline) after any
   baseline re-run.
