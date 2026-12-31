# SnapKitty LISP Machine frontend

Recovered user-supplied CRT terminal, attached to the orchestrator
qualification branch.

| File | Purpose |
|---|---|
| `reference.html` | Original supplied xterm/Tauri frontend, preserved for provenance; contains CDN references and historical boot/status assertions |
| `index.html` | Local HTML/CSS CRT terminal, no CDN or external JavaScript package |
| `terminal.js` | Native host command adapter, bounded command history and text-only output |

Open `index.html` in the local frontend host. Without a registered Tauri
bridge it reports an unverified backend; no Lisp evaluation or checkpoint
is simulated. This is frontend integration, not a bundled desktop runtime.

The recovered frontend expects the following existing Tauri command contract:

| Command | Arguments | Expected response |
|---|---|---|
| `lisp_eval` | `{expr: string}` | Native evaluation result string |
| `lisp_stats` | none | String containing tick, bindings, chain_len, optionally hash |
| `lisp_checkpoint` | none | Native checkpoint result string |

The original native host definitions were not located during this import.
Plumbline's existing symbolic Lisp kernel and world snapshot scripts are
not evidence of the missing Tauri command implementations. Recover and
qualify those handlers before binding them. Do not substitute a generic
Common Lisp eval, mint authority, or duplicate the evaluator.

The local frontend preserves the CRT/REPL presentation and original
command names, not the xterm terminal emulation implementation. It does
not claim a connected machine, seeded world, initialized binding count,
verified seal, or live runtime until actual native results are available.
A reported hash is not treated as a verified WORM seal.
The local UI serializes command submission and uses textContent rather
than interpreting native output as HTML. Ctrl+C clears the input only.
Host authorization, input validation, bounds, and checkpoint verification
remain obligations of the native implementation.

The reference file is archival and is not the air-gapped entry point.
No Tauri dependency, new interpreter, network service or OS process
control is introduced. No native GUI/IPC replay is credited by this import.
