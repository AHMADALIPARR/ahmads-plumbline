# Recovery ledger

The historical build records at `75410e6` are preserved. The old VM's
installed GHC and registered Stack package state were absent; a new GHC
installation is not credited as the old binary tree.

| State | Meaning |
|---|---|
| PRESENT_VERIFIED | Present, independently checked bytes or exact source. |
| RECOVERABLE | Identified input with an independently anchored recovery source. |
| LOST_REBUILD_REQUIRED | Old recorded artifact unavailable; rebuild is required. |
| NEVER_COMPLETED | No prior completed compiler/qualification artifact. |

All four original upstream archives were retrieved with their pinned SHA-256
and saved outside the VM in the private Library. The new GHC 8.10.7 tree
(8,320 regular files, six symlinks) and three system packages are also
retained there. All fourteen input and checkpoint files were rematerialized
to an empty directory; the archive checks and restored GHC tree checks
passed. No old GHC file count or digest was attributed to the replacement.

```sh
# Retrieve the files named in upstream-archives.sha256 and
# installed-checkpoint.sha256, including the two manifest files.
# On a compatible fresh Linux x86-64 environment, with /tmp/plumb006-tools absent:
sh research/plumbline-006/recovery/restore-inputs.sh RETENTION_DIR NEW_DEX_ROOT
# NEW_DEX_ROOT/build-native.sh uses the original flags and absolute GHC prefix.
```

The restore script is fail-closed against an existing prefix and validates
the independently recorded manifest digests. Stack registered package
checkpoints must additionally preserve the exact build roots. Native
execution of the restored compiler and complete Dex qualification remain
separate gates. The independent mathematical coverage lane does not
grant native Dex execution credit.

The previous 39 registered package identities have been rebuilt with the
same configuration filenames. Their own 1,168 regular files were checked
against the running source tree, copied and restored from the Library
bundle. The old 1,126-file historical manifest is still unavailable; do not
claim that these new bytes reproduce it.

The package escrow omits the live `package.cache`. The separate Pantry
index snapshot uses a consistent SQLite online backup, with
`PRAGMA quick_check` passing, and signed-index input hashes stable across
the copy. Neither is a quiescent full Stack checkpoint.

```sh
# After restore-inputs.sh, with exact original DEX_ROOT and no existing Stack root:
# Retain the Pantry part and two manifests, and prior39-bundle.tar.
sh research/plumbline-006/recovery/restore-index-prior39.sh RETENTION_DIR DEX_ROOT
```

Regenerate the package registry cache and check it before use. Full native
Dex qualification remains uncredited until the executable runs the gate.

The second bounded build reached 121/121 Stack dependencies, 61/61 Dex
library modules, and Main. Exit 124 interrupted final linking. The zero-byte
file is INCOMPLETE_OUTPUT, not an executable. No previous peak RSS
measurement exists and no out-of-memory event has been established.
The full quiescent build state (3,769 files, package registry check exit 0)
is retained outside the VM; restore parts and manifests from the Library
before resuming. See `link-stage.tsv` and `dependency-inventory.tsv`.

```sh
# In a verified retention directory, extract plumbline-006-stack-quiescent-meta-124.tar.
# Restore into the original absolute build root after the pinned tools and source.
sh research/plumbline-006/recovery/restore-quiescent.sh RETENTION_DIR \
  eb239f53f60055a565ff2ceeda44f533b3401e4fe68f0bf36add809a76c7b992 DEX_ROOT
```

## Linked compiler and qualification

The complete quiescent checkpoint was retrieved from Library and reconstructed
into an absent local package registry/build directory and restored GHC prefix.
3,769/3,769 file hashes, 121/121 registrations and the native GHC smoke passed.
The measured subsequent link reused 121 precompiled packages and rebuilt only
generated `Paths_dex`. The executable linked (134,410,944 bytes); the later
Cabal asset copy failed on the historical missing `static/index.js`.
The compiler and sanitized link log are retained in Library archive
`plumbline-006-linked-dex-a00c6e98.tar.zst` and verified on readback.

The full native qualification gate exited 0: 12/12 trace matches, three
input perturbations, strict comparison, Main5 13/13, Main6 37/37, and
11 accepted/one rejected local ATS verdicts. The restored executable
also reproduced the perturbed matrix result with a fresh prelude cache.
The original identity Life implementation remains explicitly rejected
as true Life. No production authority was granted.

See `native-evidence/qualification.tsv`, `coverage-boundary.tsv`, and
the existing `../coverage/operations.tsv` for the separation of fresh
native translations (10 of 37 original definitions) from independently
reproduced mathematics (all 37). The remaining 27 are independent-only;
no universal source equivalence or quantum hardware claim.
