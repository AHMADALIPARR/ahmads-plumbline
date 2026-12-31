# Native timing record

| Field | Value |
|---|---|
| Source revision | adf7f578c2f977abf75b7b9c3a3c42d363a041f0 |
| Native environment | [platform.tsv](platform.tsv), one logical CPU (0), warm cache |
| Restored compiler artifacts | GHC 8.10.7, ATS 0.4.2 |
| Native CLI checkpoint archive SHA-256 | b0a661d63a227cfa44445ec71bb99f7c475246aea5cd1dfb4178f499f29b37da |
| Tier 4 checkpoint archive SHA-256 | 0a21b08e654bf7dca8880a0271c5f3023743622e9af40f2dbdf05bfccaaa02f7 |
| Original generation replay archive SHA-256 | c88c334d004138c3450f521a2fc7a5d1ba4c76ca67a51b4b120212c55b482e63 |
| Native benchmark run | exit 0 |
| Tier 4 high-resolution clock rerun | exit 0; replaces coarse-clock measurements only |
| Raw observations | 1,318 |
| Median / p95 | Per-operation elapsed time; median of sample rates in time units, nearest-rank p95 |
| RSS | Maximum observed child-process RSS via wait4; NA where unmeasured |

Replay on Linux using the recovered compatible native artifacts, the prepared world/plasma directories from the native CLI gate, its exported component checkpoint and the Tier 4 checkpoint. No external service is used. The measurement harness compiles only its C99 measurement drivers.

```sh
taskset -c 0 sh runtime/orchestrator/frontend/benchmark/run.sh \
  PREPARED_NATIVE_DIR CHECKPOINT_DIR TIER4_DIR NEW_OUTPUT_DIR
```

The raw samples retain nanoseconds and operation counts. QA5 batches contain 120 checked queries; cellular batches contain 6,144 processed cells (1,024 cells × six signed generations, 32 logical workers). The cellular-only phase does not measure ATS; separate fresh fixture registries measure lease issue and commit. Tier 4 uses 1,000 insertions and 200 top-ten recalls, with native monotonic nanosecond timing. Checkpoint timing covers component export and readback, not atomic publication. Vortex timing covers fresh native image process and chain inspection with a warm page cache. No cold-storage, full-host RSS or browser rendering measurement is credited.

[Raw samples](samples.tsv) · [Summary](summary.tsv) · [Harness](../../../runtime/orchestrator/frontend/benchmark/)

Supplemental startup and native World Tick digest measurements are recorded separately in [supplemental-method.md](supplemental-method.md) and [supplemental-summary.tsv](supplemental-summary.tsv); their source baseline is `c2bb8f3`. The original 1,318 timing observations and summary remain byte-identical. [source-at-c2bb8f3.sha256](source-at-c2bb8f3.sha256) preserves the earlier documentation/harness identity; verify on that exact Git tree. The adjacent current manifest records new documentation and harness identities without changing previous timing samples.
