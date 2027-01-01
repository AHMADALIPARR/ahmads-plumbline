# DREAMPLANET-GD-001 — Godot observation host

Godot is an optional visualization and evaluation host; the primary
boundary is local process IPC to the original Go Turing/PUEIR executable.
The GDScript scene does not execute JCL opcodes, perform mathematical
evaluation, sign leases or commit World Ticks. No engine dependency is
added to the standalone Plumbline runtime.

```text
Godot / GDScript (display index, input, scenario controls)
  |  direct process argv, no shell or network
  +-- existing Go Turing/PUEIR --tensor-check / --omega-trace
  +-- bounded native fixture host
       ParrMath static ABI / original C99 generation / original Vanish VM
  |
  +-- optional Godot GDExtension (ParrMath timing only)
```

The native host selects eight fixed scenarios from verified original
STA-001 Lisp/Haskell trajectory records. The table is derived from eight
previous Go-admitted native training observations. Every 12-step trace
uses the unchanged C99 orchestrator and checks both the independent
reference and its ephemeral simulation log. Nothing calls an operational
ATS lease-commit or World Tick path. The actual trusted-host generation
boundary rejects a missing gate without publication.

The original Vanish resident adapter is built from its pinned extraction;
the two fixed byte-identical artifacts are hash-checked before loading.
Both native traces match the original VASM-001 canonical digests,
including the nonzero residual and exit 1. The existing PUEIR executable
replays the archived independent reference. No executable is loaded
from a user-provided script or arbitrary path.

## Qualification

| Native / Godot host observation | Result |
|---|---:|
| Original Go tensor stream | 480 accepted / 1 refuted read back |
| New C99 generation observations | 96 accepted / 1 deliberate false control |
| Go Ω stage transitions | 8/8, historical BDD truth-table false retained |
| Native and optional GDExtension GF multiply values | 65,536/65,536 |
| Vanish zero and residual traces | 2/2 |
| Missing authority and tampered evidence | Rejected |
| Interactive scene state/control checks (headless) | 9/9 |
| Independent replay | 5 top-level and 13 evidence artifact hashes match |

The Godot script explicitly calls the existing Go verifier before
visualizing any trajectory. Both the prior and new streams have canonical
counterexamples; a tampered binary and a modified Omega stage are rejected.
The eight-stage result does not establish original circuit semantic
equivalence, and the current Go regression is not a JCL interpreter.

Source and replay fixtures for the older native Dex lane are retained and
matched (six Dex/Haskell records); no fresh Dex runtime invocation or
Godot-to-Dex adapter is credited here.

## Optional extension and measured boundary cost

The extension uses the generated official Godot 4.8 GDExtension C ABI
header (64-bit single-precision layout verified), C++ glue and the
already-qualified ParrMath static archive only. Godot-cpp and a new
binding generator are unnecessary for these two integer methods. It
does not contain the C99, Vanish, Go or operational authority systems.
Its native library is 22,224 bytes in the observed build.

Five process-IPC and in-process extension calls per workload, pinned
CPU 2, after one warm-up per workload. The same existing C++ checksum
function operates on the same 65,536 multiplication pairs per repeat.
The extension returns only the scalar checksum for timing; all 65,536
individual bytes are separately compared before any measurements.

| Repeats per call | Extension median run 1 / 2 | IPC median run 1 / 2 |
|---:|---:|---:|
| 1 | 0.414 / 0.442 ms | 4.717 / 4.434 ms |
| 16 | 10.925 / 10.604 ms | 15.390 / 15.616 ms |
| 64 | 44.547 / 44.708 ms | 53.984 / 47.948 ms |

The small-batch extension reduces observed boundary overhead on this
host; the difference narrows for large batches. It remains optional.
No universal speedup, physical ARM benchmark or quantum advantage.

## Interactive project and reproduction

The Godot scene displays the periodic ring and the verified trajectory
with explicit simulation indices. Left/right changes scenario; up/down
changes displayed index; space toggles playback. Nine headless tests
exercise the actual scene controls. The separate capture script is for
a host with a genuine graphical display. The cloud Xvfb attempt could
not establish local display sockets; rendered pixels and interactive
physical-display behavior are not qualified. The headless editor import
attempt terminated with exit 134; subsequent direct runtime extension
registration and both clean headless runs passed. Diagnostic logs remain
in the private archive. Physical Jetson/AArch64 Godot execution is pending.

Restore the verified private archive directories named `sta001`,
`vasm001`, `parr` and `oneiric` under one directory.
Use the original native Godot binary (version and hash in evidence),
and pinned Go 1.24.4 with its standard-library cache. C/C++, jq, and
taskset are qualification-time tools only.

```sh
GODOT=/path/to/godot OMEGA_GO=/path/to/go \
  make check-dreamplanet-gd DREAMPLANET_ARCHIVES=/private/verified \
                            DREAMPLANET_OUT=/private/new-run
make check-dreamplanet-scene DREAMPLANET_RUN=/private/new-run \
                            DREAMPLANET_SCENE_OUT=/private/new-scene-check
```

To open the primary project on a physical graphical host, set the
trusted local environment variables DREAMPLANET_NATIVE, DREAMPLANET_GO,
DREAMPLANET_FIXTURE_DIR and DREAMPLANET_EVIDENCE to the verified run's
native binary, Go binary, fixture directory and evidence directory.
Then run Godot against `project/`. The primary scene has no
GDExtension dependency. G7 remains UNSEALED.
