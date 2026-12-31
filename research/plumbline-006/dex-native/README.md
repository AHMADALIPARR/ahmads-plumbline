# Native Dex oracle replay

```sh
DEX=/path/to/qualified/dex DEX_ROOT=/path/to/dex-source/data DEX_SHA256=... \
  sh research/plumbline-006/dex-native/check.sh /tmp/native-dex-output
```

Source lock covers the twelve archived translated and native extension
fixtures, their recorded output, and the historical Pueir3.Dex translation.
The original compiler was reported as Dex 0.1.0.0 at upstream
`25e2e389b90403ae2f8d67fb6d52f47d23c439ee`, historical binary SHA-256
`f3a8a88e1b087bbe4046928e72e699cf8b6ad2d358a1ea0e03fdb735d55d491a`.
A fresh build of the same source is not the historical binary.

Trace reproduction measures matching output values and complete trace
bytes separately. Independent numeric qualification must inspect the preserved
fresh values; trace-byte equality is not the sole criterion. Native Dex can
return zero after a parse error: exit code alone does
not pass a fixture. Original source scripts remain unchanged; independent
numeric tolerance checks are separate from exact archive trace reproduction.

Input controls modify only matrix A00 (1 to 2), ring seed (0 to 5),
and alive input to local Life with two neighbors. Expected new values are
checked, not merely differences from old output. The original mooreStep
identity mismatch remains explicit; Life2D and Life512 are distinct later
implementations.

Compiler command selects CPU LLVM, authentic source lib/prelude, and
DEX_ALLOW_CONTRACTIONS=0; no generated web asset placeholder is used.

## Observed build status

The pinned bounded build stopped with exit 124 during dependency compilation.
39 registered packages, 1,126 registered config/library file hashes and 260
upstream source file hashes were verified after quiescence. No fresh Dex
executable was linked, and the native replay gate was not executed.
The historical recorded traces are not fresh native evidence.
