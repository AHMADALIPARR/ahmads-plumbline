# GNU Smalltalk original-load audit and bounded tail derivative

Native runtime: GNU Smalltalk 3.2.5 (Debian archived binaries, privately extracted, not installed). Packages obtained from [Debian's official archive](https://archive.debian.org/debian/pool/main/), not vendored:

| Package | SHA-256 |
|---|---|
| gnu-smalltalk_3.2.5-1.3+b2_amd64.deb | b39305547cb05754aecd94adf683e92f907cbb9259fd667e851651d69d558f35 |
| gnu-smalltalk-common_3.2.5-1.3_all.deb | 24a86c61b9de359001729bf83600bb91eba1443dd114bd1eb8ba88167a641db4 |
| libgst7_3.2.5-1.3+b2_amd64.deb | 1e2973879aaf4a89555a10c7945b896348715c9c4b5da9cd10433c3ea8873af0 |
| libffi7_3.3-6_amd64.deb | 30ca89bfddae5fa6e0a2a044f22b6e50cd17c4bc6bc850c579819aeab7101f0f |
| libsigsegv2_2.13-1_amd64.deb | c56a7108e1c6dca27b4db9cce5c7c2b0c9d961b3572a1d1fe89058388401bd2b |

Positive native control: `(1+2) printNl.` printed 3.

| Input | Original GNU load exit | First relevant diagnostic |
|---|---:|---|
| BobQuantum.st | 0 | line 1: expected Eval, Namespace or class definition; line 927: Unterminated string |
| QuantumVortex.class.st | 0 | line 7: sending super, most likely forgot a period; missing messages #i, #now |
| VortexLattice.class.st | 0 | line 6: expected object |
| WatsonAgent.class.st | 0 | did not understand #WatsonAgent; line 7: expected expression |
| BobQuantum.st with inferred tail appended | 0 | lines 1, 10, 12 syntax diagnostics; line 932: Unterminated string |
| Pure GNU-compatible Complex/Matrix derivative | 0 | PURE_MATH_PASS 6/6; no diagnostics |

GNU Smalltalk exits zero even with the listed diagnostics; an exit code without an output check is not sufficient. All four original sources were independently checked using `git hash-object` before the native audit.

The exact original `BobQuantum.st` physically ends in an unfinished Matrix column accessor at byte 29,469. The inferred suffix completes this accessor by reading each row at the requested column, retaining original indexing semantics. It is **not recovered upstream text**. Tail completion alone is not sufficient to load the mixed-dialect original under GNU Smalltalk.

`BobQuantumMath.gst.st` is a bounded GNU syntax translation of only the original Complex and Matrix classes plus the inferred suffix. It also adds parentheses to squared magnitude: Smalltalk binary messages otherwise associate left-to-right. No BOB FFI functions, native quantum world calls, VM services, network calls, runtime dispatch or filesystem mutation by agent code were performed.

Six pure checks: complex magnitude, product, quotient, conjugation/addition, reconstructed matrix column, matrix row. Two fresh native executions produced six byte-identical output files (control, four original diagnostic streams, pure math). Tail diagnostic streams differ only by their output-directory prefixes; after stripping those exact prefixes they match. This qualifies the narrow tested mathematical slice and preserves negative load evidence, not the original full runtime or Vortex/Watson behaviors.

To reproduce with an existing GST 3.2.5 installation, set GST, GST_IMAGE, GST_KERNEL_DIR and run `sh derivative/replay.sh /tmp/sov-smalltalk-replay`. The isolated package layout also needs its libraries in LD_LIBRARY_PATH. The replay checks positive controls and expected negative diagnostics. Original licensing and attribution remain applicable. No new application runtime dependencies are introduced.

Next obligations: genuine BOB C ABI and dialect-compatible FFI, actual lattice dimensions and RNG selector mapping, state guards, deterministic seeded measurement, original primitive behavior, native panic and Vortex image integration. No authority commitment or training credit.
