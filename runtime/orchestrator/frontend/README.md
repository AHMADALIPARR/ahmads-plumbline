# SnapKitty LISP Machine frontend

Recovered user-supplied CRT terminal, attached to the orchestrator
qualification branch.

| File | Purpose |
|---|---|
| `reference.html` | Original supplied xterm/Tauri frontend, preserved for provenance; contains CDN references and historical boot/status assertions |
| `index.html` | Local HTML/CSS CRT terminal, no CDN or external JavaScript package |
| `terminal.js` | Native host command adapter, bounded command history and text-only output |

Open the local host URL printed by `node host.js serve PREPARED_DIR NEW_SESSION`.
The frontend accepts an existing Tauri bridge or the same-origin loopback
bridge; without either it reports an unverified backend. No simulated
responses or new computational runtime are introduced.

The recovered frontend expects the following existing Tauri command contract:

| Command | Arguments | Expected response |
|---|---|---|
| `lisp_eval` | `{expr: string}` | Native evaluation result string |
| `lisp_stats` | none | String containing tick, bindings, chain_len, optionally hash |
| `lisp_checkpoint` | none | Native checkpoint result string |

The original Tauri host definitions remain unavailable. The local native
adapter implements the three-command contract by dispatching to the
existing bounded Lisp evaluator, native QA5/Vortex world, and C99/ATS
research fixture. It does not substitute generic Common Lisp eval, mint
worker authority, or duplicate the evaluator.

The local frontend preserves the CRT/REPL presentation and original
command names, not the xterm terminal emulation implementation. It does
not claim a connected machine, seeded world, initialized binding count,
verified seal, or live runtime until actual native results are available.
A reported hash is not treated as a verified WORM seal.
The local UI serializes command submission and uses textContent rather
than interpreting native output as HTML. Ctrl+C clears the input only.
The loopback host validates command shape, verifies native image hashes,
and independently replays committed ATS receipts. Production authorization
and crash-atomic world publication remain outstanding.

The reference file is archival and is not the air-gapped entry point.
No Tauri dependency, external service, new interpreter or remote execution
is introduced. The local Node standard-library adapter binds only a
loopback port. Native CLI and HTTP command replay passed; the cloud browser
could not reach the loopback server, so visual GUI replay is not credited.

## Native replay

```sh
make check-native-cli CLI_OUT=/tmp/plumbline-native-cli
node runtime/orchestrator/frontend/host.js cli /tmp/plumbline-native-cli /tmp/plumbline-terminal
node runtime/orchestrator/frontend/host.js serve /tmp/plumbline-native-cli /tmp/plumbline-web
```

The preparation gate builds and verifies the original world and ATS lease
fixtures. Use a fresh session directory. For an already qualified world
and plasma build, run `host.js replay PREPARED_DIR NEW_SESSION` without
recompiling the native backends.

| Input | Native behavior |
|---|---|
| `(define x 3/4)`, `(eval (add x 1/4))` | Existing symbolic kernel and hash-pinned local SBCL snapshots |
| `(user sum 1/3 1/6)`, `(user ask LIVING SOCRATES)` | Existing world evaluator and QA5 |
| `(agent knowledge 1)`, `(agent status)` | Read-only existing Vortex image and verified chain |
| `(orchestrator replay)` | One isolated Rule 30 generation, actual C99 scheduler and two ATS fixture leases |
| `stats` | Actual generation count, Lisp definitions, Vortex chain and ATS journal count |
| `seal!` | Content-hashed component checkpoint bundle; **UNSEALED** |

The fixture deed provider is synthetic; Vortex status is a readiness
observation, not an authorization to compute. The existing C99 arena
owns execution data. The adapter uses a bounded streaming buffer for
snapshot hashes; it does not bring large cellular arrays into Lisp
stack frames. A production arena descriptor interface, persistent
controller image and crash-atomic World Tick publication remain open.

The checkpoint copies the actual Lisp and Vortex images, authority
journal, and content-addressed registry objects. It independently
replays the copied journal and verifies fresh Lisp continuation. The
original native Vortex restore check remains 58/59 (duplicate-member
vote uniqueness is the sole runtime counterexample).
