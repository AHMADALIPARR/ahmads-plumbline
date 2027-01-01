# T4A · Exact symbolic reduction and finite-ring periodicity

Uses the pinned T3 native learned/reference signature catalog and its
414-file replay manifest. This is a bounded operator algebra lane, not
a replacement CAS, new learning engine or new authority gate.

```sh
runtime/orchestrator/training/t4a/check.sh /path/to/t3-shard /tmp/t4a
```

Set `GHC` (8.10.7) and `SBCL` (2.5.2) to the recovered toolchain
executables. The gate verifies the original memory source hashes
and all 414 T3 archived artifacts before producing new results.
Only aggregate evidence and digests may be published; the raw catalog
and periodicity records remain in the private archive.

## Minimum length

The expression domain is identity (zero operators), any of the 256
ECA rules (one operator), or an ordered pair (two operators).
The signature of each term is the central output on all 32 five-bit
neighborhoods, in the established T3 order. Exact equality forms
the equivalence relation. Choose the shortest term, then the
numerically lexicographically smallest ordered operand list.
A pair is `(compose (eca A) (eca B))`, applying B first, not a
commutative sort. Identity can be expressed without an operation.
Since the input expression contains two operations, terms longer
than two cannot furnish a shorter representative.

Native AWK lookup, independent base-only Haskell sorted signature
classes, and native SBCL reverse-order insertion/minimum search
must agree on every representative. Each output record contains
outer rule, inner rule, minimum length, canonical outer/only rule
(or "-"), canonical inner rule (or "-"), and the exact signature.

| Result | Count |
|---|---:|
| Ordered inputs | 65,536 |
| Exact minimum-term parity | 65,536/65,536 |
| Reduced to identity | 6 |
| Reduced to one operator | 4,122 |
| Canonical two-operator term | 61,408 |
| Signature classes | 22,426 |
| Input operand occurrences | 131,072 |
| Reduced operand occurrences | 126,938 |

This counts symbolic operand occurrences, not execution speed.
Rules 30 and 90 retain genuinely different order-sensitive
representatives. Qualified FALSE facts and historical T3 witnesses
remain unchanged. This does not assert commutativity or equivalence
outside the exact local-function contract.

## Finite-ring orbits

Both original native engines evaluate all 62 states across widths
1 through 5 for each of 256 ECA rules. Every deterministic orbit is
followed until the first repeated state; the first occurrence gives
the exact transient, and the difference between occurrence indices
gives its period. For finite-ring reduction checks, test the
deduplicated ordered pairs (r,r), (r,204), (204,r), and
(r,(73r+19) mod 256) for every r. Both engines execute the original
pair and its reduced form directly on every state of those widths.

| Result | Count |
|---|---:|
| Exact finite-ring orbit records | 15,872/15,872 |
| Bounded direct reduction records | 63,240/63,240 |
| Recurrent initial states | 7,316 |
| Fixed initial states | 2,320 |
| Longest observed transient | 6 |
| Longest observed period | 30 |

These are exact width-specific observations, not a classification of
infinite-lattice attractors. No new formal proof or Go-admission
credit is claimed; the original admitted T3 catalog is the verified
input to this experiment.
