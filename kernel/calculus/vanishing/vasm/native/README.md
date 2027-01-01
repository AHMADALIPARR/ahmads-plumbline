# VASM-001 — original VANISH ELF/hex audit

Research-only lane at Plumbline PR46 revision
`08c70c206bf9fee0b21d421e04078bc01da1d501`, containing the original
vanishing-calculator `fcb8413ac38b1e39f91d3b95e6731fb11b061325`.
All 123 original files remain under the original provenance lock.
The original writer, linker, loader and VM are compiled unchanged.
No new evaluator, instruction set, execution authority or runtime is added.

## Reproduction

`sh check.sh PR46_TREE NEW_OUTPUT_DIRECTORY`

`sh interoperability.sh NATIVE_REPLAY_OUTPUT NEW_OUTPUT_DIRECTORY`

Use existing GCC-compatible compiler (CC), GHC (GHC) and system readelf,
od, objcopy, awk, standard shell tools. The checker invokes the existing
base-only Plumbline vanishing PUEIR reference unchanged. It emits actual
ELF binaries, canonical lowercase full-file hex (one newline-terminated
line), extracted custom bytecode, verified roundtrip ELF, source/semantic/
instruction/exit manifests and timing measurements.

## Meaning of the ELF

Readelf confirms ELF64 little-endian ET_REL with EM_X86_64 tag, zero entry
point, zero program headers, and non-ALLOC/non-EXEC `.vanish.text`.
That custom section holds fixed nine-byte records: opcode followed by an
int64 little-endian operand. PUSH_SYMBOL uses a zero-based first-use index
into the original custom symbol payload; PUSH_INT has a signed integer
operand. This is original **VM bytecode**, not x86-64 machine instructions.
The generated object is not executed by the host kernel. Each actual
record is inspected from readelf section offsets and od bytes, independently
matched to expected opcode names and first-use symbol mapping from the
fixed lowered XML fixtures, and replayed using only the original
vanish-load and vanish-vm. Linked x and y modules exercise symbol remapping.

The existing four archived certificate target/program XML byte sequences
are assembled as original artifacts. Each new fixed benign fixture has
explicit UNADMITTED_DIAGNOSTIC metadata and correct source digests, not
a theorem or certified proof. New inputs are limited to the enumerated
small polynomial cases; there is no general source-to-assembly compiler
here. Original XSLT/Lean lowering runtimes are not available in this
execution environment, so the archived lowered XML and fixed static
instruction corpus are not evidence of fresh source-to-XSLT compilation.

The independent PUEIR reference uses exact arithmetic on 33 distinct
integer points for bounded univariate degree <=32 (the tested new
polynomials have degree <=2), a nonzero witness for the archived x-y
case, alpha-renaming for y-y, and separately qualified components for
linked modules. NOT_IDENTICALLY_ZERO means a polynomial is not
identically zero, not nonzero at every environment. The archived
conditional x^4-1 witness is unchanged and does not make the unconditional
VM residual vanish.

All 39 images and 733 instructions (all eleven opcodes) are
computationally classified, 21 identically zero and 18 nonidentically
zero, 80,184 ELF bytes total. Exact byte restoration and original
loader/VM replay are compared for every image. Bad hex and single-byte
AST tampering are separate negative controls. The loader's section
digests do not establish mathematical proof validity; no result receives
authority or a release seal.

## GNU interoperability boundary

The original writer's declared .shstrtab section begins with NUL but
ends at byte 0x68 ('h' of .note.vanish), with the NUL in following
padding outside the declared section. The original writer allocates
strlen(".shstrtab")+1 for the string but advances the insertion cursor
by 11 instead of 10. GNU readelf displays the full section name and
GNU objcopy extracts .vanish.text correctly, but objcopy emits the
real warning "string table [1] is corrupt". .vanish.sym is custom
PROGBITS, not conventional ELF SYMTAB; no standard symbol table is
reported. Do not claim general ELF conformance from successful original
loader replay. The diagnostic uses disposable copies and explicit GNU
objcopy output files; GNU objcopy without an explicit output may modify
its input and must not be used on the original evidence bytes.
No original source or object-layout repair is performed here.

## Lifecycle timings

The fixed positive workload poly01 uses actual original C compiler/build,
then original writer parsing lowered XML and serializing the complete ELF
(the original CLI exposes these together), canonical hex encoding and
decoding, original load/verify, and original VM execution. There are five
measured process launches per stage. Each includes process startup;
the first measured process is not controlled disk-cold and the following
four are relaunches with uncontrolled warm page/cache conditions.
Timing includes normal command I/O, suppressed to /dev/null or checked
output files as applicable.

The separate warm-load and warm-vm drivers call the actual existing
vanish_image_load/free and original VM main respectively 100 times per
batch, five measured batches after one excluded warmup. The VM original
main symbol is renamed only when compiling the translation unit; the
source is not changed. The reused process still re-loads the object and
verifies it each time; it is **not** a benchmark of retained parsed-image
execution or a native CPU jump. No stable public interface for executing
an already-parsed resident VM is present in the historical CLI. Whole
process elapsed ns and peak RSS are recorded with the existing wait4
measurement utility, and inner batch elapsed ns with CLOCK_MONOTONIC.
Measurements report this environment only. No throughput extrapolation.

Canonical evidence omits timing, absolute paths in traces, and GNU
objcopy's transformed disposable output objects. All original and
restored authoritative input bytes remain unchanged.
