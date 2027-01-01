# VASM-001 — Original Vanish VM artifact qualification

Uses original Vanish-LISP sources in Plumbline's source-locked upstream
archive. Original revision `fcb8413ac38b1e39f91d3b95e6731fb11b061325`.
No original writer, loader, linker or VM source is changed. No new
binary format, evaluator or runtime dependency is introduced.

## Executable representation

The writer emits ELF64 little-endian relocatable objects (ET_REL,
EM_X86_64 tag) with zero entry point, no program headers and non-executable
`.vanish.text` PROGBITS containing fixed 9-byte **Vanish VM bytecode**
records. Its private symbol section is PROGBITS, with NUL-separated
first-use names; it is not an ordinary ELF symbol table. ELF packaging
does not produce CPU-native instructions or confer execution authority.

The original writer combines lowered instruction XML parsing and ELF
serialization. The four historical XML inputs are tied to archived
certificates and the previous original Lean compiler correspondence
replay. Added deterministic XML fixtures are bounded hand-specified
test programs, not a replacement source-to-assembly compiler.
Fresh original XSLT lowering remains unqualified.

## Artifact verification

39/39 objects, including original archive cases, bounded univariate
polynomial cases, DUP, consistent alpha-renaming and linked x/y modules.
733/733 instruction records are independently checked against expected
opcode/operand sequences, including remapped symbol indices. Each full
ELF artifact is encoded in lowercase hex (two characters per byte plus
one trailing newline); restored ELF bytes, loader result, VM output and
independently checked PUEIR classification match. The x-y negative case
uses a specified nonzero evaluation witness, not a universal multivariate
normalizer. Linked results are scoped to the independently qualified
components. 165/165 canonical artifacts match fresh replay.

Hex is a lossless representation, not compression. The original VM has
1024 stack slots and finite coefficient/symbol bounds. Larger bytecode
objects do not change these limits.

GNU objcopy exit 0 independently extracts matching `.vanish.text` bytes
but emits `string table [1] is corrupt` on 39/39 original writer objects.
The declared `.shstrtab` final byte is 0x68 (the 'h' of the last section
name); a NUL is present just outside the section in alignment padding.
This authentic interoperability limitation is preserved, not silently
repaired. Readelf and the original loader interpret the current files;
strict general ELF conformance is not established.

## Measured lifecycle

Fixed `poly01` workload, 21 VM instructions, 2064 ELF bytes and four
relaunch samples per run. Separate first observed process measurement
is retained, not represented as a disk-cold controlled benchmark.
Median relaunch times in the first run: writer 2.042 ms, original
loader 1.395 ms, VM 2.460 ms, hex encoding 7.175 ms, hex restoration
3.569 ms. See the fresh-run timings and measured RSS in evidence.

Five batches of 100 calls to the original loader/free routine and a
separate in-process wrapper re-entering the original VM main (compile
symbol renamed only). First-run median per call 27.10 µs loader/free
and 59.80 µs original VM reentry; fresh 25.65 µs and 84.43 µs.
Both wrappers include reload and digest checking. Warm VM reentry is
not a resident decoded-image execution API; the latter is not measured
because the original VM does not expose one.

## Qualified evidence and authority

The original Go typed serializer records each independently checked
zero-result artifact as a bounded exact observation: instruction count,
ELF byte count, VM exit and three 32-byte SHA-256 vectors (ELF, text,
hex), with the checked reference and source manifests bound by policy.
21 zero-result observations; 18 verified residual witnesses kept
separately. One deliberate changed hex digest is retained as a Go
counterexample; no altered artifact is executed. Canonical Go streams
read back and reproduce identically. This is evidence retention, not
the grant of a lease or the proof that arbitrary input is sound.

The original ATS authority and World Tick regression runs independently.
Artifact-only issue and commit attempts using actual checked ELF bytes
and the Go evidence stream both exit nonzero, with the synthetic
registry journal byte-identical. No VASM execution lease or World Tick
is committed. G7 remains UNSEALED.

## Reproduction

```sh
make check-vasm001 VASM_OUT=/tmp/vasm-qualification
```

Requires the existing GHC, Go, ATS, C toolchain, readelf and objcopy.
Use `GHC`, `OMEGA_GO`, `PATSCC`, `PATSOPT`, and `CC` overrides
as needed. No tool installation is performed. Outputs are isolated.
The original 39-object native path, separate interoperability control,
Go typed evidence and ATS negative authorization gate can also be
invoked separately. Timing records vary; mathematical artifact hashes
and canonical observations must not.

Evidence: [VASM-001 ledger](../../../../evidence/vanishing/vasm001).

## Bounded linked scale

`make check-vasm001-scale VASM_NATIVE=/tmp/vasm-qualification/native VASM_SCALE_OUT=/tmp/vasm-scale`
reuses the original linker to concatenate 1, 2, 4, 8, 16, 32, 64 and 128
copies of the independently qualified `poly01` component. The body
repeats exactly and exactly one HALT remains. This is bounded repeated
composition of an already checked component, not arbitrary program
equivalence or compiler scaling proof. All eight images, up to 2561 VM
instructions and 131096 ELF bytes, are independently inspected, restored
from hex and executed by the existing loader and VM. The linked 64-zero
component sequence followed by a nonzero component correctly terminates
with residual -1 and exit 1. Fresh replay: 55/55 canonical scale artifacts.

Five process relaunches per stage: at 128 components the first observed
median link/load/VM times were 6.732/2.732/296.841 ms, with peak
1024/896/896 KiB. The one-component VM median was 2.196 ms.
These are measured bounded workloads, not a million-instruction capacity
or speedup claim. Repeated VERIFY_PROOF recomputes section digests in the
original VM; no alternate execution engine or optimization is substituted.

Scaled images are research fixtures. Their full binary and hex identities
are retained in the private archive; they do not automatically enter the
Go zero-artifact catalog or obtain an ATS lease.
