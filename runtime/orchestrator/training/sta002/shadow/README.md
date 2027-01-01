# Exact Shadow time scaling

STA-001's unchanged `TemporalShadow.hs` provides matrix power, period
discovery, and the exact PUEIR/Shadow operator implementation. STA-002
benchmarks those functions; no new gate or matrix implementation.

The local three-gate Shadow operator has exact period 2, the full
five-gate reversible prefix exact period 24 (matrix equality, not
equality modulo global phase). The exponent n denotes U^n for that
specific operator. The full measured circuit is rejected. An exact
unitary rational-rotation control finds no period within the fixed
128-step search and receives no period reduction credit.

## Reproduce

From the repository root with the pinned GHC:

    sh runtime/orchestrator/training/sta002/shadow/check.sh /tmp/shadow-scale
    sh runtime/orchestrator/training/sta002/shadow/benchmark.sh /tmp/shadow-scale

32 cases: zero, one, and sparse 2^b or dense 2^b−1 for b = 8, 16, 32,
50, 64, 128, 256, across two fixed operators. Binary powering and
period-reduced powering must agree exactly. For n ≤ 256, sequential
primitive-gate replay on every basis vector independently reconstructs
the matrix; larger sequential cases are not executed. The sequential
steps column states required per-basis applications, not a measured
large replay. Each binary operation count is an exact matrix
multiplication count returned by STA-001, not a count of scalar
arithmetic, bit operations, or physical quantum gates.

For example, n=2^50 requires a 51-bit positive binary representation,
with 51 matrix multiplications in the binary implementation. For
the known local period, n mod 2 = 0 and reduction uses no matrix
multiplication; the full prefix needs five after n mod 24 = 16.
The dense n=2^50−1 uses 99 binary multiplications and respectively one
or seven after reduction. Integer remainder still reads the exponent.
For the fixed matrix dimensions and finite operator powers, binary
powering has logarithmic matrix operation count in n, linear in the
encoded bit length. No general unitary fast-forwarding theorem,
quantum computational speedup, or physical temporal model follows.

## Measurement

Each case/mode discards one warm-up invocation, then records seven
fresh processes. GHC monotonic clock covers the exact matrix
computation and explicit forcing of all rational components; process
startup, initial operator construction, period search, and output
formatting are excluded. Each timed result is checked against the
period-reduced reference outside the timed interval. Sequential
measurements include construction of the four basis vectors' results.
Median is the fourth ordered sample; nearest-rank p95 is the seventh
(maximum). No time is extrapolated for unexecuted sequential cases.
The separate records file is deterministic; timings are observations.

Symbolic predictions issue no leases, advance no World Ticks and
append no WORM entries.
