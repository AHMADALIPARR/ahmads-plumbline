# MQS-INTEGRATION-001 — integral lift of the exact Fibonacci braid model

Stacked on BOBS-SYMBOLIC-001 (#51 at 2f99ad69f2072b170cab8f1ede6452d59fd31393).
MQS-TERNARY-001 (#50 at d008f89726c53730bdfe0cee332f9d155c098a94)
remains independent: no copied phase source, merge, or changes to either parent.
The caller supplies its pinned phase.f90. All original source notices remain.

## Mathematical join

Reuse the 4D companion matrices from #50 for multiplication in
Z[z]/(z^4-z^3+z^2-z+1). With a=z+z^-1-1, the exact #51
basis has F=[[a,a],[1,-a]], R=diag(z^4,z^7), and G=diag(1,a).
Replace each ring entry with its 4x4 multiplication matrix; this gives
8x8 integer matrices for the two fusion channels.
Use sigma1=R and sigma2=F R F, with inverse generators separately.
The ring adjoint conjugates coefficients and transposes the 2x2 block
indices, not the plain real transpose of an 8x8 regular representation.

The phase matrices are ternary, but sums and braid products need wider
integer accumulators. Do not clamp to trits, reduce modulo 3, or mistake
a signed graph transpose for a non-Abelian inverse.
No quantum gate opcode is redefined. The Go polynomial oracle is a test
reference, not a new runtime authority or dispatcher.

## Native replay

Obtain phase.f90 from the pinned #50 checkout (do not merge it merely
to run this gate). From the integration checkout:

    sh research/mqs-integration/replay.sh /absolute/path/to/phase.f90

The default full gate requires GHC and the two pinned #51 Haskell files;
it compares every record directly with ExactAnyon.compile. The optional
--native-only mode runs Fortran and the independent Go polynomial oracle,
and explicitly reports HASKELL_DIRECT_PARITY=NOT_RUN.

Executed locally: GNU Fortran 14.2.0 and Go 1.23.2, Linux x86_64.
Optimized and checked/UBSan native outputs match byte-for-byte.
The initial native-only script completed successfully; GHC was unavailable in that run;
the subsequent independent full replay is recorded below.

| Check | Native result |
|---|---:|
| F involution, braid relation, distinct generators | PASS |
| Inverse words, lengths 0 through 6 | 5461/5461 |
| Ring-weighted metric preservation | 5461/5461 |
| Go/Fortran exact coefficient comparisons | 87376/87376 |
| Optimized vs bounds/UBSan canonical replay | byte-identical |
| Direct #51 Haskell replay (GHC 9.6.6) | 87,376/87,376 PASS |

Every canonical row contains word length, base-four code (One, Two,
OneInv, TwoInv in lexical order), and 16 coefficients in 2x2 row-major
order. The canonical records (excluding the final diagnostics) have SHA256
37526f4cf7cebe2edb0bdb5a53eba8bfa96ac1ef193b3c87134e695e8fe47f19.
The maximum absolute ring coefficient observed is 9; maximum absolute
entry of the compiled regular matrices is 11. They are distinct metrics.
The finite word domain is fixed; no arbitrary-length int64 safety claim.

Native optimized output including summary SHA256:
39e643d0b19767ac4150a1f3ac7922e075fc9443cb8ed6b3fb111381d83879ce.
No performance ranking is claimed: these are verification loops plus
record serialization, not comparable backend throughput workloads.

## Remaining integration boundaries

Original private MUTMAL GEMV linkage with
checked ternary weight decomposition and activation bounds, and
typed braid-to-Go JCL dispatch remain unqualified. Do not map braid
generators onto qubit gates or use the test oracle as another semantic
engine. Keep the #51 symbolic Guppy/Quipper/Yao path unchanged. No
ATS, WORM, World Tick, physical ER=EPR, or biological claims.

## Independent full replay — direct Haskell parity closed

On the pinned integration revision `d0ca32b52163e262e609f0c4673e8f5164132e3c`,
the existing `replay.sh` **full** mode was executed twice from fresh
processes with recovered GHC 9.6.6, GNU Fortran 14.2.0 and Go 1.24.4.
Both exits were 0. An additional retained run compared the actual
native Fortran optimized and checked/UBSan executables, independent Go
oracle and the original `ExactAnyon.compile` Haskell module through
`ExportExact.hs`, unchanged. The 5,461 canonical records (87,376 ring
coefficients per backend) matched byte for byte with SHA-256
`37526f4cf7cebe2edb0bdb5a53eba8bfa96ac1ef193b3c87134e695e8fe47f19`.

The earlier NOT_RUN entry is historical; the appended results in
`qualification.tsv` and `direct-evidence/` close the direct parity
obligation within the specified finite word domain. The private archive
was read back, all 34 file hashes verified, and the restored Haskell
executable independently reproduced the canonical rows. No source
changes to either parent or to the integration algorithms. MUTMAL
linkage and typed braid-to-JCL dispatch remain outstanding.
