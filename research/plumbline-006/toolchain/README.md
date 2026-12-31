# Compatible artifact checkpoint

The checkpoint reuses the estate's exact inventory/digest/native-smoke
retention contract and serialized toolchain replay lock. The GHC package DB
uses an absolute installation prefix. Preserve that prefix through a
checked link to persistent backing, not by rewriting compiler binaries or
package registrations.

The actual retained tree contained 8,311 regular files and six symlinks.
The verified GHC 8.10.7 bindist was separately retained. The backing contains
the three manifest files named in the restore script and the executable
directory. Copy `restore-ghc.sh` next to those manifest files and run:

```sh
sh restore-ghc.sh \
  8ae42cda98604c45c2e89d5f2533475c1e4986f8ad8b03ba4de075d9e1cb2254 \
  c0698e0747b60601f894a9cbed858f2daa2f4c8b462b3f087d367ff53cfc2400
```

These are independently recorded anchors for this checkpoint, not freshly
computed from the candidate being restored. Restore refuses another OS,
libc, architecture, prefix, unexpected path, hash, compiler/package DB or
existing regular installation. Native `ghc-pkg check` and a new base-only
smoke compile/run are required before reporting success.

Persistent Stack/Cabal stores must retain their original absolute roots and
compatible compiler/package databases. Snapshot a quiescent build; incomplete
dependency caches are resumable build state, not fresh proof/executable
credit. Never copy a live mutable package database as a READY checkpoint.
