# Native world restoration

Frozen source: `1af27f826a13345517fe83e395ff43a319c7cc2d`.

```sh
sh research/plumbline-001/world-restoration/check-worlds.sh all
# Or independently: smalltalk / poplog
# POPLOG=/path/to/poplog-launcher if native installation has a custom launcher
```

The probe executes the original GNU Smalltalk loader, native image save and
pre-load authenticator in isolated temporary directories. The new `-f` script
examines the restored agent, its actual knowledge, evidence, completed goals and
reasoning trace. The native Poplog path executes the existing world save,
restore and end-world routines; the restored state must match the frozen state
byte-for-byte. A copy of each new image is modified and must be refused before
restoration. Missing runtimes are failures, not simulated passes.

`source.sha256` pins the originals, including the historical image manifests.
Historical binaries themselves are not in the frozen tree; this check creates
fresh images without altering the historical manifests. Their content identities
are run-specific. The Poplog launcher warns that run-time actions during save
may compromise the image; successful replay here is not a general guarantee
of arbitrary image integrity. Full logs are written to a fresh directory.
