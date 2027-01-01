# VASM-002: resident decoded-image execution

The recovered 39-image VASM-001 corpus and the 128-module bounded scale
corpus are retained as mathematical observations, not execution authority.
`vanish_resident_open` calls the original native ELF loader once (including
ABI and digest verification and decoding). The opaque handle holds sections,
instruction operands and symbols for repeated serial executions.
`vanish_resident_run` constructs a fresh 1024-entry execution stack and runs
the exact original dispatch extracted from the source at build time.
`vanish_resident_close` releases the original decoded image.

The original VM source and polynomial source hashes are pinned in build.sh.
`extract-dispatch.awk` changes only image access from local value to const
pointer, stack calls to use local context, trace streams, and removes freeing
the shared image at each return. A depth check at the dispatch boundary
converts historical terminating stack faults into local exit-1 results; all
valid opcode dispatch bodies and polynomial arithmetic are unchanged. Original
`VERIFY_PROOF` continues to rehash the complete specified sections each time;
successful verification is not proof discharge.

The original polynomial variable interner has static storage (256 names).
A build-only appended reset releases those names before/after each serial
execution, after all owned polynomial stack values are freed. A post-run check
requires both stack and interning counts to be zero. No parallel/reentrant
execution, arbitrary hostile input safety, checked arithmetic extension, or
new execution authority is claimed. In particular, the original signed integer
and polynomial domain limits remain, and the historical malformed ELF section
name table is not altered.

`vanish_resident_digest` hashes the decoded image's full section bytes and
metadata, symbols, instruction opcodes and operands with length delimiters,
not uninitialized padding. The gate checks digest equality after each run
and source-file byte identity separately. An opaque handle is not hardware
write protection. The API does not permit host-native jumps.

## Reproduce

```sh
sh build.sh ORIGINAL_VANISH_LISP OUTPUT_BUILD
sh check.sh ORIGINAL_VANISH_LISP QUALIFIED_VASM_OUTPUT QUALIFIED_SCALE_OUTPUT NEW_OUT
sh repeat.sh NEW_OUT/build/resident QUALIFIED_VASM_OUTPUT NEW_REPEAT_OUT
```

The qualification gate checks the original source manifest, recovered native
artifacts and independent PUEIR replay. It builds fresh native adapter code,
runs the same live handles in forward and reverse order, compares trace and
stderr bytes against the original process CLI, and checks image immutability
and fresh-call independence. The malformed underflow, empty halt, negative
exponent, no-halt and stack-overflow controls are explicitly unadmitted;
writer metadata carries only matching input digests, not a proof. The prior
tampered ELF fails loading. All VM failures remain failures.

CPU affinity defaults to 4; set CPU to another allowed CPU when required.
The benchmark records one actual open and close per resident process,
one excluded warm-up, five timed batches, and paired five CLI process
launches with identical image and trace formatting. CLI execution includes
process startup and full loading; resident runs do neither but retain
original per-operation trace formatting and verification. Peak RSS is
measured for the whole resident process. No claim of cached proof verification
or universal speedup follows. The repetition test uses the same single
component image for 256, 512, 1024, 4096 and 16384 independent calls per batch.
These are not linked images or one enlarged stack; each call creates fresh
state and each batch checks image identity. All results remain UNADMITTED.

To isolate the loading/decoding cost more closely, use:

```sh
sh compare-reentry.sh ORIGINAL_VANISH_LISP NEW_OUT/build QUALIFIED_VASM_OUTPUT QUALIFIED_SCALE_OUTPUT NEW_COMPARISON_OUT
```

This benchmark links the unmodified original VM main under a different
symbol and calls it afresh in one process for every invocation. Each call
opens, verifies, decodes, executes and frees the image. Interner cleanup
and one untimed warm-up match the resident path. Five paired timing batches
hold image, repetitions, CPU and sink constant. The original CLI's loaded
image banner is still formatted on re-entry; resident execution prints only
the instruction trace. Both retain full original VERIFY_PROOF work.
