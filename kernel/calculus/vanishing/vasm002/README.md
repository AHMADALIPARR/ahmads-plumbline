# VASM-002 — Resident decoded-image execution and measured linked scale

Baseline is VASM-001 in PR #46, revision
`7cd57f3286c8325a703992804b4fb08607d00ab0`. The original Vanish-LISP
123-file snapshot, writer, loader, linker, VM and polynomial algebra
remain unchanged. VASM-002 uses a bounded serial resident adapter, not
another interpreter or a CPU-native code generator.

The build extracts the exact original dispatch from the source-locked
VM. The adapter passes a const decoded handle, fresh local execution
stack and explicit trace/error streams; it avoids freeing the shared
image during each run. Because the original stack helpers terminate
the host process on faults, the adapter checks the original depth
conditions before dispatch, reports a local failure and frees owned
execution state. It frees original static interned variable names
after stack cleanup, preserving fresh-process symbol semantics across
serial invocations. It does not establish thread safety, arbitrary
input safety or checked signed integer arithmetic.

Each resident load invokes the original loader and validates original
sections. Every original VERIFY_PROOF operation still rehashes its
sections. Image identity hashes the exact section bytes, metadata,
decoded symbol names and opcode operands. The handle is immutable to
clients; the adapter checks identity before/after the observed runs.
Independent PUEIR references and full original native CLI traces and
exit outcomes qualify the bounded corpus. This gives no universal
formal correspondence theorem or operational authority.

## Composition versus reuse

| Execution lane | Qualified behavior |
|---|---|
| Monolithic linked program | A single original 1024-slot stack; each repeated poly01 component leaves one zero and needs peak four slots. |
| Resident repeated execution | Load the original image once; each independent call uses fresh stack and interner state. No retained execution stack or silent HALT removal. |
| Artifact transport | Original ELF bytes, fixed-width Vanish bytecode, canonical full hex, original loader. Hex increases byte count, not compute capacity. |

The calculated linked boundary is 1024−4+1 = 1021 components. Original
VM execution of 1021 components exits 0; 1022 and 1024 reach 1021 successful
assertions and then the original stack overflow diagnostic. No stack
limit or integer range was raised.

For 4096 and 16384 modules the original linker, full hex round-trip and
loader succeed. The VM encounters a declared 10-second bounded run
limit, returning 124. These are incomplete executions, not a qualified
large monolithic computation or an observed stack-overflow exit.

The serial resident lane executes 256, 512, 1024, 4096 and 16384
independent calls per batch using a single previously qualified
21-instruction image. Five batches at each size give 111,360 successful
timed calls per fresh run. This is executable reuse rather than linked
monolithic scale. It never raises the VM's stack limit.

## Measured matched reuse

Actual paired benchmark, CPU 4, same batch repetitions, output sink
and interner cleanup in original main reentry and resident adapter.
Medians per call:

| Linked components | Resident | Original reentry |
|---:|---:|---:|
| 1 | 15.673 µs | 28.318 µs |
| 16 | 3.392 ms | 3.232 ms |
| 64 | 47.698 ms | 51.322 ms |
| 128 | 230.170 ms | 251.478 ms |

Five observed batches per workload, no universal speedup. Original
reentry includes loader/decoder each time; the resident path still
performs every original VERIFY_PROOF digest check. The 16-component
case was slower resident. Original main also formats its load banner.

At 16,384 independent calls, measured first-run median batch
509.744 ms and process peak 640 KiB. This is a bounded replay of a
known zero polynomial, not a million-instruction monolith or a
prediction of general program throughput. Timings vary; canonical
artifact parity is checked separately.

## Knowledge versus authority

The prior 21 exact Go artifact observations are read back through the
retained original serializer binary. Their checked ELF SHA-256
identities map to the newly observed immutable resident decoded-image
digests after full native trace parity. This read-only catalog does
not claim the older Go record already contained decoded-image identity.
Original ATS authority denies artifact/catalog-only issue and commit
requests in a disposable synthetic registry, with journal unchanged.
No operational execution lease or World Tick is granted; G7 UNSEALED.

## Reproduction

Requires verified VASM-001 native and scale outputs (from
`make check-vasm001` and `make check-vasm001-scale`) and original C
toolchain, readelf, od, awk, timeout and taskset. No dependency installs.

```sh
make check-vasm002-resident VASM_NATIVE=/path/native VASM_SCALE=/path/scale VASM002_OUT=/tmp/vasm002-resident
make check-vasm002-scale VASM_NATIVE=/path/native VASM_SCALE=/path/scale VASM002_OUT=/tmp/vasm002-scale
make check-vasm002-catalog VASM001_ARCHIVE=/path/verified-vasm001-archive VASM002_RESIDENT=/tmp/vasm002-resident/core VASM002_OUT=/tmp/vasm002-catalog
```

Set CPU for the serial resident timing and SCALE_CPU for extended scale
timing to an allowed processor ID. Original archive/toolchain inputs may
be restored from authorized persistent storage; no private raw archive is
required to be committed to Git.

Evidence: [VASM-002](../../../../evidence/vanishing/vasm002).
