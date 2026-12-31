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
