# Fresh native documentation replay

Source revision: `c2bb8f3140ac4d4b78f97decf6ad93043cb6603a`. Reused independently hash-verified native binaries and saved images from the existing CLI and Tier 4 archives. The original native World Tick and resonance gates were compiled/run on current unchanged source before the supplemental timing drivers. No fresh GHC or ATS recompilation, native Dex rebuild, or new proof discharge is claimed.

| Record | Scope |
|---|---|
| native-cli-input.txt / native-cli-stdout.txt | Exact stdin/stdout of fresh direct native host CLI, exit 0 |
| native-cli-replay.txt | Fresh native host replay, HTTP and restored component check, exit 0 |
| world-ticks-native.txt | Native C99 34/34 checks and independent SHA-256, exit 0 |
| resonance-native.txt | Native original gate, 84,443 assertions, 15,380,937 histograms, exit 0 |
| vortex-restore-fresh.txt | Original GNU Smalltalk native restore 58/59, epoch 2, exit 1; preserved counterexample |
| tier4-restored-fresh.tsv | Native restored SBCL, 53 checks; identical canonical state |
| ca-memory-source-lock.txt | Both original CA memory source identities verified |
| fresh-records.sha256.tsv | Native Lisp 2,048 CA records and 9,797 decay records; the latter compared byte-for-byte to already independently matched archive |
| identity.tsv | Actual fresh gate results |

The prior complete independent Haskell and Dex comparisons remain recorded in the committed qualification ledgers; fresh Lisp runs do not imply a fresh Haskell/Dex rebuild. The direct CLI and HTTP host replay use actual prepared native components, not simulation; component export remains UNSEALED. The original Vortex restored-image SHA256 was independently checked against its second seal. No browser rendering credit.
