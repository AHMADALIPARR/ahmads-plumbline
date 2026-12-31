# Repository map

Baseline: `526b2d179b0d0e5028eff5eef5873d91055ba142`
Git tree: `6a5b139cabd83ef94fc6675c45ffb3d5a73f6f35`

```text
PLUMBLINE
  src/ + cbits/ + app/      Root library and executable boundaries
  pueir/                    Expression, exact algebra, circuit and Go codecs
  omega-acceptance/         Acceptance predicates and typed stages
  omega-alignment-closure/ Active stage implementations and native replay
  ats/                      Linear ownership and wire boundary
  src/Franz/                QA5 deduction
  errant-ggml/              Tensor ownership, Smalltalk / Vortex, WORM
  poplog/world/             Native world lifecycle
  panic-mode-fsm/           Inhibition and recovery
  sovereign-utqc/           Preserved Haskell governance port
  research/                 Isolated experiments and independent references
  archive/                  Historical, explicitly excluded source
  docs/ + fixtures/         Navigation, evidence, source locks and inputs
```

## Frozen inventory

| Measure | Value |
|---|---:|
| Tracked files | 667 |
| Root directories | 21 |
| Unique Git blobs | 650 |
| Tracked file bytes | 3,460,361 |
| Duplicate blob groups | 14 |
| Additional identical paths | 17 |
| Repeated path bytes (not Git storage savings) | 90,481 |
| Root-relative source manifests | 16 |
| Verified source-lock entries | 313/313 |
| Distinct source-locked paths | 212 |
| Tracked compiled binary suffixes (.o/.hi/.a/.so/.bin/.im/.core/.exe/.vo) | 0 |

[Every tracked path, role, component, mode, blob and content SHA-256](evidence/repository-inventory.tsv) · [Source-lock verification](evidence/repository-source-locks.tsv) · [Duplicate groups and retention decisions](evidence/repository-duplicates.tsv).

Inventory roles describe file type and declared build scope; they do not establish theorem discharge or whole-program reachability. The inventory is frozen to the baseline, not a self-referential count of this index.

## Build and source boundaries

| Lane | Authoritative path | Entry point |
|---|---|---|
| Root library | [ahmads-plumbline.cabal](../ahmads-plumbline.cabal) | `cabal build all --offline` |
| Root native circuits | [pueir/native/circuit/](../pueir/native/circuit/) | `cabal test native-circuits --offline` |
| C runtime | [cbits/](../cbits/) | Root Cabal C sources |
| QA5 | [src/Franz/](../src/Franz/) | `make check-qa5 check-proof-replay check-symbol-interface` |
| PUEIR expression kernel | [pueir/kernel/](../pueir/kernel/) | `sh pueir/kernel/build.sh` |
| PUEIR closure | [pueir/closure/](../pueir/closure/) | `sh pueir/closure/build.sh` |
| PUEIR native circuits | [pueir/native/](../pueir/native/) | `sh pueir/native/replay.sh all` |
| Go canonical / Omega replay | [pueir/kernel/go/](../pueir/kernel/go/) | `make check-omega-go` |
| Go closure verifier | [pueir/closure/go/](../pueir/closure/go/) | Closure build, `go run go/Turing.go go/verify2.go ...` |
| Refinement layer | [pueir/refinement/](../pueir/refinement/) | `sh pueir/refinement/verify.sh liquid` |
| Omega native | [omega-alignment-closure/work/](../omega-alignment-closure/work/) | `make check-omega-native` |
| Omega formal acceptance | [omega-acceptance/](../omega-acceptance/) | `bash omega-acceptance/verify.sh` |
| Omega historical delegate | [omega-native-compiler/](../omega-native-compiler/) | Historic scripts delegate to active work |
| ATS | [ats/](../ats/) | `sh research/plumbline-004/check-ats.sh` |
| Smalltalk / Vortex | [errant-ggml/](../errant-ggml/) | PLUMBLINE-001 worlds, 002 FSM, 007–009 |
| Poplog | [poplog/world/](../poplog/world/) | PLUMBLINE-001 worlds and 004 reconstruction |
| Panic FSM | [panic-mode-fsm/](../panic-mode-fsm/) | `sh panic-mode-fsm/build.sh` |
| Sovereign governance | [sovereign-utqc/hs/](../sovereign-utqc/hs/) | `sh sovereign-utqc/hs/build.sh` |

Root Cabal declares 11 exposed library modules from search roots `pueir/native/circuit src`, three C translation units, two executables and one test suite. Its only external Haskell package dependency is `base`. The local `Quipper.Circuit` and `Quipper.Gates` selected by this order are the PUEIR native versions; the original same-named files in `src/Quipper/` are not selected by this build. `Quipper.Turing` also has distinct original and native Haskell sources. Original Dex files, upstream Quipper drafts, Curry, UA, QASM, Scala and the DTD are preserved source/support rather than root-Cabal dependencies.

### Go lanes

| Source | Role |
|---|---|
| `src/Quipper/Turing.go` | Original source, preserved; first-line comment differs from native copies |
| `pueir/closure/go/Turing.go` | Closure-stage codec; `verify2.go` driver |
| `pueir/kernel/go/Turing.go` | Kernel codec shared with v2 framing, canonical validation, Omega replay and tests |

The latter two Turing files are byte-identical, but the Go build paths and executable contracts are distinct. Retain both. Matching intermediate stage payloads and initial/restored outputs are separate observation records, not redundant mathematics. Historical logs remain indexed by content; no copy is removed.

## Research lanes

| Package | Scope | Native entry point |
|---|---|---|
| [governance-fidelity](../research/governance-fidelity/) | Original Rust versus Haskell | `sh research/governance-fidelity/check.sh` |
| [001](../research/plumbline-001/) | Knowledge density and symmetry | `make check-plumbline-001` |
| [001 worlds](../research/plumbline-001/world-restoration/) | Native SBCL/Smalltalk/Poplog restoration | `make check-plumbline-001-worlds` |
| [002](../research/plumbline-002/) | Epistemic inhibition | `sh research/plumbline-002/check.sh` |
| [003](../research/plumbline-003/) | Fitness versus truth | `sh research/plumbline-003/check.sh` |
| [004](../research/plumbline-004/) | Linear proofs and composition | `sh research/plumbline-004/check.sh` |
| [004 world reconstruction](../research/plumbline-004/world-reconstruction/) | Checkpoint/journal equivalence | `sh research/plumbline-004/world-reconstruction/check-poplog.sh` |
| [005 draft PR](https://github.com/AHMADALIPARR/ahmads-plumbline/pull/14) | Persistent authority and fresh Liquid verification | Separate unmerged lane; not included in baseline |
| [006](../research/plumbline-006/) | Dex qualification and source coverage | [Recovery/qualification commands](../research/plumbline-006/recovery/README.md) |
| [007](../research/plumbline-007/) | Persistent symbolic kernel | `sh research/plumbline-007/check.sh NEW-OUTPUT-DIR` |
| [008](../research/plumbline-008/) | Unified symbolic evaluation | `sh research/plumbline-008/check.sh NEW-OUTPUT-DIR` |
| [009](../research/plumbline-009/) | Polynomial calculus | `sh research/plumbline-009/check.sh NEW-OUTPUT-DIR` |

## Organization constraints

- Production, standalone native replay, historical sources and research lanes remain separate.
- `make check-poplog` is the legacy always-nonzero compatibility target; the native restoration entry points are 001 worlds and 004 world reconstruction. This is an entry-point distinction, not a Poplog runtime defect.
- Source locks bind 212 distinct paths. Relocation requires path-aware manifest and import checks, pinned source verification and native regression, not just matching file hashes.
- Existing checkpoints, original upstream archives and external toolchain digests are separate from tracked source-lock entries.
- Existing [Omega audit](evidence/omega-audit.tsv) preserves the S3 constructor counterexample and S4 projection obligation separately.
- No physical source or evidence relocation is credited by this catalog. The organizing index is nonsemantic; compiler, licenses, refinements, fixtures, verification scripts and PR #14 remain unchanged.

## Audit execution

| Check | Result |
|---|---|
| Frozen tree inventory and content hashes | 667/667 |
| Root-relative source-lock entries | 313/313 |
| Local checkpoint/annotation records | 3/3 |
| Shell syntax | 42/42 |
| C compiler, Debian GCC 14.2.0 | 3/3 translation units, existing unused parameter warning |
| Go gate | BLOCKED: host `go` is not the Go compiler |
| GHC, SBCL, GNU Smalltalk, ATS, Poplog, Racket, Liquid | Not installed in this audit environment |
| Fresh mathematical proof credit | 0 |
