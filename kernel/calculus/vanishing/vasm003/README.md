# VASM-003 — Bounded compositional executable memory

Baseline: VASM-002 revision `125cb273ebd8be6da6708bb161b3f1d13d1918af`.
The original Vanish-LISP assembly, loader, VM dispatch and polynomial
algebra remain unchanged. The prior resident adapter supplies execution;
the build adds only a mechanical high-water observation of its existing
local stack and a bounded serial composition driver.

The verified component is the original VASM-001 `poly01` zero
polynomial. Its actual instruction and stack-effect sequence is
independently checked. Each component has no lower-stack inputs,
returns one local result, and needs four local slots at peak.
Consequently, for this independent repeated-component workload, the
observed sequence of per-component assertion outcomes is preserved
under partitioning. Nothing here proves general program splitting,
dependent-state transfer, equality of complete monolithic VM stacks,
or equivalence after discarding meaningful outputs.

Each partition is a previously qualified exact linked artifact.
Partitions are opened and decoded once, executed serially with
fresh stack and interner state, compared against the original
native CLI trace byte-for-byte, and checked for decoded image identity.
The original VERIFY_PROOF digest operations still run for every
component; their success is not formal proof discharge.
The partition-local stack is cleaned after each execution.

## Measured observations

Three partition sizes independently execute the same 16,384-component
workload. Per-component ASSERT_ZERO and VERIFY_PROOF observations are
parsed from actual execution traces. All three canonical result sequences
match; across each run 49,152 successful components are checked.
The late nonzero control runs the first 16-component zero partition,
then a 65-component partition containing 64 zeros and one nonzero
residual. The failing partition exits 1 after 80 total prior zero
observations, and the third planned partition is not executed.
No intermediate committed world states or proof credit are invented.

| Chunk | Executions | Observed max stack slots | First total elapsed | Fresh total elapsed | Peak RSS |
|---:|---:|---:|---:|---:|---:|
| 1 | 16384 | 4 | 0.960 s | 1.301 s | 768 KiB |
| 16 | 1024 | 19 | 3.334 s | 3.664 s | 768 KiB |
| 64 | 256 | 67 | 11.851 s | 12.676 s | 1024 KiB |

Whole-process elapsed times on pinned CPU4, including observed trace
capture, comparisons and decoded image checks. One full sample per
size in each independent run; neither these timings nor a sample
ranking are universal cost laws. Chunk 1 was fastest in these runs;
larger chunks repeatedly rehash larger ELF sections under the
original VERIFY_PROOF implementation. The measured data are kept apart
from immutable mathematical qualification. No learned selector,
generalization or optimization-regret result is credited.

## Existing admission and authority

The original PUEIR executable re-evaluates the existing fixed component
references. The Go typed serializer compares three exact component-count
and stack observations against the bounded independence contract;
the actual late-residual is retained as negative evidence. An explicitly
labeled false all-zero hypothesis is rejected to the Go counterexample
stream. The prior native ATS authority rejects both composition-only
issue and commit operations with the actual observation bytes and Go
stream; the disposable registry journal stays byte-identical.
No lease, World Tick or G7 seal is granted.

## Reproduction

```sh
make check-vasm003 VASM001_ARCHIVE=/path/verified-vasm001-archive VASM003_OUT=/tmp/vasm003
```

The verified VASM-001 archive contains its existing native corpus,
scale artifacts, independent PUEIR executable, previously qualified
Go serializer and native ATS registry tools. They are rechecked by
SHA-256 before use, not replaced. The original C toolchain and
taskset are used for the native adapter. Set CPU to an allowed
processor if needed. No dependencies are installed.

See [qualification and measured evidence](../../../../evidence/vanishing/vasm003).
