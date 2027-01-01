# MUTMAL-GRAPH-001 — signed and reverse graph traversal

Bounded native research experiment, not a production JCL handler.
The existing private MUTMAL Fortran 2018 routines are reused through
their original C ABI. The private contraction source and executable remain unpublished.
The harness is Go standard library + cgo. No Python or new tensor engine.

## Source provenance and replay

The owner supplies the original contraction.f90 from their MUTMAL
estate at commit be38c003d7e37092146a93dc6f4a1ac3a0e2fee4, blob
87daa93eb369d69ee39b257a5944d9d60d56d557. The five unchanged routines
(dot, GEMV, GEMM and the GEMV/GEMM C bindings) were retrieved and
transcribed into an isolated build; the entire extracted module SHA-256
was matched to an independently constructed extraction from the
retrieved source:
747c657675b610b1135ef18e5ce4c6e79499069597cba56c31fc332d011fbdf9.
The module wrapper is new. No full upstream module build or upstream
test suite credit. The script reproduces this extraction given the
owner's source and fails closed on hash mismatches.

    MUTMAL_CPU=0 sh research/mutmal-graph/replay.sh /path/to/contraction.f90
    MUTMAL_CHECKED=1 sh research/mutmal-graph/replay.sh /path/to/contraction.f90 --check

The replay script was authored after the measured local run; the
end-to-end script against a full original file remains unexecuted here.
The tested Go harness SHA-256:
ead5745ee686532b91facdd08f51b425fe56040e9f56a4e4be1fb35d7b858f0c.

## Semantics

Rows are destinations and columns are sources, stored row-major.
For signed propagation use A*x; for one-step predecessor scoring use
transpose(A)*y. Transpose is not an inverse in general. For exact
k-step reachability use the 0/1 support matrix of A or transpose(A),
multiply by a binary frontier, and threshold positive counts to one.
Signed cancellation must never be used as a reachability predicate.
This is fixed-length walk reachability, not shortest path, path
enumeration or an accumulated visited-set search. GEMM checks A*A^T,
not a general modular inverse. The signed integer accumulators are
int32, checked by the original Fortran int64 accumulation. Multi-step
signed propagation beyond the int8 activation contract is not credited.
The GF(3) remainder check is redundant after integer equality; no
independent finite-field inverse or proof credit.

## Native measurements

Linux x86_64 VM, AMD EPYC 9V74, gfortran 14.2.0, Go 1.23.2.
Optimized build -O3 -std=f2018; two fresh executions on CPU 0,
GOMAXPROCS=1. Deterministic synthetic 64/256/1024 vertex matrices
at nominal 6% and 67% edge probability, eight trit vectors per matrix.
Forward and reverse matrix and edge representations are prebuilt,
outside timing. Five sequential batches per workload and backend.
Wall-clock batch latency includes cgo and checksum or Go edge loop
and checksum; no startup, packing, transpose or edge-list preparation
inside timed batches. No forced GC or isolated machine guarantee,
no order randomization. See benchmarks.tsv for all 240 batch timings,
medians and modulo-2^64 checksums. Exact vector comparisons precede
timing; timed checksum alone is not a full equality proof.

Each process passed 215040 graph output-cell comparisons (43008 signed,
172032 support-count outputs over four hops) and 5184 GEMM cells
against independent Go edge accumulation. The diamond fixture
demonstrates exact cancellation with preserved support, backward
reachability, and rejects malformed shape and nontrit weight.
A separate -O0 -g -fcheck=all -fsanitize=undefined build passed
the same correctness-only run. No formal proof or PUEIR replay credit.
Process RSS includes Go, both representations and reference allocations:
run 1 99316 KiB; run 2 90616 KiB; wall 14.48 s and 11.49 s.

At 1024 vertices and 67% nominal density forward MUTMAL was faster
than the edge baseline in both processes (1.18x and 1.03x); reverse
ranking changed between processes. For sparse graphs Go edges won
every comparison. These are representations and implementations,
not language-only comparisons or universal hardware performance.
GEMM correctness is measured but GEMM latency is not benchmarked.

## Integration boundary

Keep Go JCL routing, SIA and ONEIRIC as clients of a future qualified
adapter. The experimental Go program is separate from the existing
Go verifier. Do not admit speculative graph paths as facts or lease
authority. No ATS, QA5, WORM, PUEIR, JCL or original source changes.
No physical retrocausation claim. Follow-on: independent Haskell/CBQN
parity, actual dispatcher binding, held-out fitness, sparse storage
and separate GF(3) inverse qualification.

## Owner-supplied MUSE Fortran kernel

`original/muse_f90_kernel.f90` is the byte-identical file supplied by
Ahmad Ali Parr for inclusion in this PR (10,141 bytes; 278 lines).
No license header or provenance date was invented. Its SHA-256 is
`cd84646c92e18cd0af9e83dd2ddb92ebe241f8ff2b132b72aa85083493a48202`.
The separate private `contraction.f90` is not included, and the graph
extraction hash, harness and benchmarks above are unchanged.

The MUSE file contains the original module and its original standalone
verification program. It covers 32-lane ternary packing/unpacking,
scaled Q4 packing/unpacking, dot products, 128-dimensional matrix-vector
fixtures, rotary pair rotations, argmax, token transitions and symbolic
reductions. It is not the five-routine MUTMAL graph C ABI and does not
replace that source; no C ABI or JCL dispatch is inferred from this file.

    sh research/mutmal-graph/replay-muse.sh /tmp/muse-native-replay

Two fresh runs compiled the **whole unchanged file** using GNU Fortran
14.2.0 and executed both the checked (-O0 -fcheck=all -fsanitize=undefined
with floating-point traps) and optimized (-O3) builds. All four compile
and run pairs returned exit 0. The original verification program
reported zero L2 and maximum residuals for ternary, Q4 and RoPE on its
128-dimensional fixture, and passed its three reduction checks.
Both compiler modes and fresh runs produced identical stdout bytes.
`muse-evidence/` retains the stdout, compiler version, source digest,
exit records and replay manifest. Raw stdout preserves the original
Fortran formatting, including trailing blanks.

These are native original-program self-checks, not independent proof of
all inputs. The source uses floating-point arithmetic, including RoPE
trigonometry; no exact field-algebra or arbitrary-input safety credit
is assigned. The historical graph measurements remain a separate lane.
