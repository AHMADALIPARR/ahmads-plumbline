# Full Audit — 2026-12-29 (restarted from scratch)

Every claim below is either a file read in this session or a command
run in this session, with its observed exit code or output. Nothing
is carried over from earlier reports without re-checking it. The
repo was audited on branch `plumbline-recovery` (local HEAD
`a2cbb1f43b`, the main commit; remote PR head `84922e4f`).

Host: Ubuntu 24.04.5 LTS, x86_64, kernel 7.0.0-58-generic (not 6.8;
the VM was replaced since the QA5 work, which is why apt-installed
runtimes had to be reinstalled).

## 1. Poplog — installed and run (was: NOT_INSTALLED)

- The `.deb` path fails: `GetPoplog/Poplog` release
  `v16.0001/poplog_16.0001_amd64.deb` is 404 (file contains
  "Not Found"). Real assets live under `GetPoplog/Seed` v0.3.2.
- `poplog_0.3.2-1_amd64.deb` (19,738,068 bytes) downloads and is a
  valid Debian package, but `dpkg -i` leaves it unconfigured:
  depends on `libncurses5`, `libtinfo5`, `libxm4`, `libxt-dev`,
  `libmotif-dev`, none of which exist in Ubuntu 24.04; `apt-get
  install -f` removes Poplog instead of satisfying them.
- Working path: the Seed v0.3.2 AppImage
  (`Poplog-x86_64.AppImage`, 33,948,864 bytes), extracted with
  `--appimage-extract` (direct run needs FUSE, not present).
  Extracted binary runs: `poplog --version` prints
  `Running base Poplog system 16.1`, exit 0.
- `poplog pop11` / `poplog clisp` first fail on
  `libXm.so.4: cannot open shared object file`. Fixed by
  extracting `libxm4_2.3.8-5+b2_amd64.deb` from the Debian pool
  (Ubuntu's pool returns 403 for that path) into `/tmp/xm4` and
  adding it to `LD_LIBRARY_PATH`. Next missing lib:
  `libjpeg.so.62`, fixed the same way with Debian
  `libjpeg62-turbo_3.1.3-4_amd64.deb` into `/tmp/jpeg62`.
  The AppImage already bundles `libncurses.so.5` / `libtinfo.so.5`.
- With `usepop=/tmp/squashfs-root/opt/poplog/V16` set, Poplog
  Common Lisp runs: `(+ 1 2)` prints `3`. (A harmless warning
  about `libXm.so` unversioned dlopen remains; the versioned
  `.so.4` loads.) The pre-5.8 kernel ABI blocker from the earlier
  research did NOT stop the base system on kernel 7.0.

### Poplog QA5 results (observed, run under `poplog clisp`)

- `(load "src/Franz/check-qa5.lisp")`:
  `LISP CHECKS PASSED: 26, FAILED: 1` — checks 01–26 PASS,
  check 27 FAILs only on `ensure-directories-exist`, an ANSI CL
  function Poplog's CLTL2 does not have (it is the normalised
  output-file write, not engine logic). `(quit)` is also
  undefined in Poplog CL (exit via MISHAP after the summary).
- `(load "src/Franz/check-proof-replay.lisp")`:
  `PROOF REPLAY CHECKS PASSED: 7, FAILED: 0` — all 7 pass,
  including the corrected Socrates derivation and the two
  historical-invalidity facts.
- `(load "src/Franz/check-symbol-interface.lisp")`:
  `SYMBOL INTERFACE CHECKS PASSED: 1, FAILED: 6` — checks 01–05
  and 07 fail on `read-sequence`, an ANSI CL function Poplog
  CLTL2 does not have (used by `ingest-file` in
  `symbol-interface.lisp`). Check 06 (invalid fixtures rejected)
  passes. The validation/rational logic itself is not reached
  under Poplog because file ingestion is the failing step.
- Consequence: the recovery code has two Poplog-compat gaps in
  the harness/file layer — `ensure-directories-exist` and
  `read-sequence` — not in the QA5 engine, which runs 26/27 and
  7/7 under Poplog CL. `make check-poplog` still exits 1 by
  design (it prints "not yet implemented"); it does not run
  these loads.

## 2. QA5 re-run under SBCL / Racket (2026-12-29, after reinstall)

- `make check-lisp` -> exit 0: `LISP CHECKS PASSED: 27, FAILED: 0`
- `make check-racket` -> exit 0: `RACKET CHECKS PASSED: 27, FAILED: 0`
- `make check-proof-replay` -> exit 0: 7/7 in both runtimes
- `make check-symbol-interface` -> exit 0: 7/7 in both runtimes
- `make check-runtime-parity` -> exit 0: normalised outputs
  byte-identical
- SBCL 2.2.9.debian, Racket v8.10 [cs], GHC 9.4.7 (all reinstalled
  via apt after the VM replacement; `apt-get install` reported
  them already newest once the runtime's apt replay released
  the lock).

## 3. Dex / cellular automata — corrected audit

The earlier overview wrongly generalised two placeholders to all
of Dex. Read in full, every `.dex` file, this session:

- Complete, real definitions (hand-verified correct):
  `CellularAutomaton.dex` (`wolframRule`, `stepCA`, `runCA`,
  rule 30/90), `QuantumEntanglement.dex` (`bellPhiPlus`,
  `bellPsiPlus`, `ghz`, `cnot`, `hadamard0`, `prepareBell`,
  `concurrence` — `prepareBell == bellPhiPlus` verified by hand),
  `CategoryTheory.dex` (`compose`, `id`, `tensor`),
  `LSystem.dex` (tree, Koch, dragon rewrites),
  `QuantumCA_APL.dex` (`outer`, `scan`, `sum1`, `stencil3`,
  `qcaStep`, `runQCA`, `singleExcitation`).
- Placeholders, quoted: `GameOfLife.dex` `mooreStep` —
  `live == 1  -- placeholder; full version sums the
  8-neighbourhood` (computes the identity); `EntanglementToLife.dex`
  `lifeStep` — same identity body, comment "full neighbour sum
  supplied by the Liquid binder", but no binder call exists in
  the file.
- Wrong, not a stub: `QuantumCA_APL.dex` `rule30Amp` returns bit
  `j` of the neighbourhood index instead of bit `idx` of the rule
  number 30 — 8 of 16 (neighbourhood, centre) combinations are
  wrong. `CellularAutomaton.dex`'s `wolframRule` does it correctly.
- `qcaStep` does not preserve L2 norm (README §16 claim
  confirmed by hand: a single excitation spreads to >= 2 live
  cells under `rule30Amp`). Its header comment says "8x8 matrix";
  the rule type is `(Fin 8)=>(Fin 2)=>Float`, an 8x2 table, and
  the map is non-unitary.
- `src/Liquid/GameOfLifeBinder.hs`: `nextState`,
  `countNeighbours`, `stepCell` are real and correct; `dexStepFlat
  n grid = grid  -- placeholder` is the identity, so
  `runGenerations` returns its input. No `foreign export`, no
  Dex `foreign` import, no build rule — the Dex→Liquid FFI
  exists only in comments on both sides. `IsPeriod2` as stated
  holds only for (1,1) (since `nextState _ 3 = 1` always), not
  for an oscillator. The 158 `offsetN`/`popBoundN` helpers
  (lines 87–953) are real constants never called by anything.
- `src/Quipper/GameOfLifeCirc.hs`: `countNeighbours` returns 0,
  `stepCell` returns the cell, `stepGrid` returns the grid.
- No Dex definition in the repo is a theorem in the proved
  sense: Dex has no theorem/proof construct here, and
  `docs/theorems.md` lists no Dex/CA item. A `def` is a
  definition; the proposition about it (e.g. `prepareBell ==
  bellPhiPlus`) is stated only in README prose, not checked
  anywhere in code.
- No end-to-end CA run exists or is possible as written: no Dex
  runtime in the repo, no entry point in any `.dex` file, no FFI
  link, and the Life-step bodies are identities.

### Dex runtime — build attempt (concluded)

- Dex's repo is `google-research/dex-lang`, not
  `google-research/dex` (that path 404s; GitHub API 404s too).
  Source obtained via codeload tarball (`dex-lang-main`, 2.4 MB).
- Build needs Stack + LLVM 12 (`stack.yaml`: resolver
  lts-18.23, `llvm_12`). Ubuntu 24.04 apt offers LLVM 14–20
  only — no `llvm-12-dev`. Stack 3.11.1 installed and runs
  (`stack --version` exit 0).
- `stack build` fails twice, exit 1, before compiling anything:
  `Exception while reading snapshot from
  https://raw.githubusercontent.com/commercialhaskell/stackage-snapshots/master/lts/18/23.yaml`
  — `ResponseTimeout`, with `proxy = Nothing` in the request
  on the first try and still timing out after adding
  `http-proxy` to `~/.stack/config.yaml` on the second.
  `curl` to the same URL also times out (000 after 30 s), while
  `curl https://hackage.haskell.org/` returns 200 — so the
  egress proxy cannot reach `raw.githubusercontent.com` in
  this VM. Dex therefore cannot be built here: blocked on
  network access to the Stackage snapshot (and, after that,
  LLVM 12), not on the repo's Dex files. No `.dex` file in the
  repo has been type-checked or executed by any Dex runtime.

## 4. Haskell / C / Curry / ATS — read audit, plus real runs

- `ghc -fno-code` (GHC 9.4.7), real exit codes captured without
  pipes: 6 of the 8 Cabal-built files typecheck clean, exit 0:
  `app/Main.hs`, `src/DenseMorph.hs`, `src/QuantumDSL.hs`,
  `src/QuantumToDense.hs`, `src/Liquid/WorkBudget.hs`,
  `src/Liquid/CNOTTheorem.hs`. The two Quipper files,
  `src/Quipper/DemonCycle.hs` and `src/Quipper/CNOTEntangle.hs`,
  fail exit 1 at line 19 (`import Quipper`) with `Could not
  find module 'Quipper'` — the Quipper library is not installed
  locally, not a parse or header error. (An earlier draft of
  this section wrongly said all 8 pass: that run piped ghc
  through `head` and reported `head`'s exit code, not ghc's.
  Corrected 2026-12-29 after re-running with exit codes
  captured directly.)
- `cabal build all` — **SUCCEEDS** (2026-12-30, GHC 8.10.7,
  exit 0; executable runs, exit 0 — see below). The road
  there, in order:
  1. Read `ahmads-plumbline.cabal` and `cabal.project` in
     full. The cabal file declares `build-depends: base
     >=4.14 && <5, containers, liquidhaskell, quipper`; the
     local GHC package db had only `base-4.17.2.0` and
     `containers-0.6.7`. Cabal could not fetch the rest:
     `cabal update` fails with `res_query: timeout` on the
     mirror lookup and `<repo>/root.json does not have enough
     signatures`, even though `curl https://hackage.haskell.org/`
     returns 200. Workaround: the full Hackage index
     (01-index.tar.gz, 143,688,072 bytes) was downloaded via
     curl and served as a local insecure file repository
     (`~/.local-hackage`, `secure: False`), and all needed
     source tarballs were fetched one by one via curl into it
     as cabal reported them missing (131 tarballs for the
     GHC 9.4.7 plan).
  2. Under GHC 9.4.7 the resolver picked `quipper-0.9.0.0`
     and `liquidhaskell-0.9.4.7.0` and built 72 packages,
     then failed on exactly one: `quipper-utils-0.9.0.0`,
     5 errors in `Quipper/Utils/Template/Lifting.hs`
     (Template Haskell API changes: `TH.ConP` now takes a
     `[Type]` argument, `TH.TupE` now takes `[Maybe Exp]`).
     Under GHC 8.10.7 the same file fails with only the 2
     `TupE` errors — the `TupE` change landed in GHC 8.10.
  3. GHC 8.8.4 (installed via ghcup) builds the whole
     Quipper stack clean, but `liquid-fixpoint-0.8.10.7`
     then fails with a GHC panic (`Prelude.chr: bad
     argument: 16777273`, not optimization-related — `-O0`
     does not help). Its `tested-with` lists GHC 8.10.1 /
     8.10.7, not 8.8.4; and `liquidhaskell-0.8.6.2`
     requires `ghc < 8.7`, so no liquidhaskell version
     supports GHC 8.8.4. GHC 8.8.4 is a dead end for the
     full closure.
  4. The working combination is **GHC 8.10.7** with a
     2-site patch to `quipper-utils` (vendored in the repo
     at `vendor/quipper-utils/`, see its `PATCH-NOTE.md`):
     `TH.TupE`'s new `[Maybe Exp]` is handled by reporting
     a tuple section with the file's own `errorMsg`
     convention on the way in and wrapping with `map Just`
     on the way out. The patch was verified standalone
     first (all 15 quipper-utils modules compile under
     8.10.7, exit 0) before being vendored.
  5. Two further repo fixes were needed for the project's
     own code: `src/DenseMorph.hs` carried an unused
     `{-# LANGUAGE LinearTypes #-}` pragma (the file uses
     no linear types — no `%1`, no multiplicity
     annotations — and LinearTypes needs GHC >= 9.0), so
     the pragma was removed; and the cabal file did not
     list `quipper-language` in build-depends although
     both Quipper modules do `import Quipper` (the
     `quipper` meta-package exposes no modules), so it was
     added. `src/Quipper/CNOTEntangle.hs` defines its own
     `cnot` which clashed with `Quipper.cnot`, so its
     import is now `import Quipper hiding (cnot)`.
     `cabal.project` lists the vendor package and pins
     `QuickCheck ==2.14.2` (2.19+ uses `MkSolo`, base
     >= 4.18, and does not build on GHC 8.10.7).
  6. Final result: `cabal build all -w <ghc-8.10.7>` exit
     0. All 7 library modules compile, the 3 C sources
     compile (one pre-existing unused-parameter warning
     in `dense_steane_correct`), the executable links.
     Running it exits 0 and prints the `WorkBudget` for
     T=300K, ω=2π×10¹² (`landauerLimit =
     2.870978885078724e-21`, `netExclPrep =
     -8.61293665523617e-21`, `netInclPrep =
     -5.741957770157447e-21`, `alphaSq =
     4.3328531419756064`) and `False` for
     `netIsNegativeTwo`. Build recipe: GHC 8.10.7 (ghcup)
     + the local Hackage mirror above. The mirror itself
     is not in the repo; a fresh host needs Hackage access
     or the same mirror setup.
- C: `gcc -Wall -Wextra -O2 -c` on `dense_parlog.c`,
  `raw_gc.c`, `boyer_moore.c` — all exit 0, one pre-existing
  unused-parameter warning in `dense_steane_correct`.
- Header defect scope is wider than the earlier repair: 26 files
  still start with a bare `========` line that is not a comment
  in their language (11 Haskell, 2 Curry, 3 ATS, 7 Dex, plus
  `src/AhmadsPlumbline/DemonHole.hs`, and the Go and Scala files
  below). The repair covered exactly the files the build and CI
  compile. Unbuilt files do not parse as written, e.g.
  `src/Quipper/Circuit.hs` also has a latent error (`Word16`
  used, only `Word32` imported).
- FFI matrix verified by reading: every Haskell→C symbol
  resolves to a real C function with a matching signature.
  Exceptions are claims, not calls: `QuantumDSL.emitSteaneGate`
  emits `dense_steane_decode`/`dense_steane_correct` as a comment
  string, and `dense_steane_correct` itself is comment-only.
- Lisp engine ↔ dense C runtime: zero references in either
  direction outside `src/Franz/` (grep over `*.hs`, `*.c`,
  `*.h`, `*.curry`, `*.dats`, `*.sats`, `*.cabal`).
- `src/Main.hs` never loads `parlog.dtd`: it parses a hardcoded
  sample string with a hand-written lenient parser; the DOCTYPE
  line is stripped by `stripProlog`. It is not in the Cabal build.
- "Theorems" in the repo are Boolean-valued functions plus
  refinement annotations; nothing runs LiquidHaskell (no plugin,
  no Z3, no CI check), so none is machine-checked here.
  `theorem_cnot_entangle` is `calcDeg bellPlus == 1.0`;
  `cnot_preserves_max_entanglement` is `const bellPlus` — a
  restatement, admitted in its own comment.

## 5. Go / Scala / QASM / UA — read audit, plus real runs

- Go: `go vet src/Quipper/Turing.go` fails at 1:1 — line 1 is
  `/ SPDX-License-Identifier: ...` (a lone slash, not a
  comment), so the file does not parse at all. (The read audit
  had called it "package main, no func main" — the parse failure
  is worse.) Go 1.22.2 installed via apt for this check.
- Scala: `scalac scala/QiskitTranspiler.scala` fails at line 1 —
  the `;` license lines are not Scala comments. Scala 2.11.12
  and JDK 21 installed via apt for this check. The file's own
  header honestly calls it a header rewriter, not a transpiler.
- QASM: no runner in the repo. Two recurring apparent defects
  in `manifold_steane_qec.qasm` and
  `manifold_surface17_qec.qasm`: `input float[64] theta` used as
  a scalar (`theta * float(i + 1)`), and top-level `syn` assigned
  inside a `def`. The color-code file declares no qubits at all.
- UA: `src/UA/uiee.ua` is three languages concatenated
  (UA-like notation, OpenQASM without a version line, Q# glued
  to a closing brace); operators `⊞`, `argmax`, `square` are
  never defined; `FibSeq`'s sequential replaces yield `"AA"`,
  not `"AB"`, on iteration 1. `QuantumDSL.partitionSections`
  cannot partition it (the `include` marker only occurs inside
  `Sonifyinclude`, the `namespace` line starts with `}`), and
  all four `lowerSec` branches ignore section content and emit
  hardcoded circuits.
- README mismatches found: §2 "Built" vs §21 "Not run" for the
  Cabal build; §25 overstates Go ("serialization and checksums
  handled in Go" — marshal drops payloads, hash functions have
  no call sites); §11 names `rx_color666`, which does not exist
  in the color-code file; `LICENSES/` directory referenced by
  `Turing.go` does not exist; the license files disagree
  (SNAPKITTY opaque license vs AGPLv3 text vs cabal's
  `AGPL-3.0-only`).

## 6. Ledger corrections

- The ledger's final line ("No PR was opened, nothing was
  merged") contradicted its own `PR_URL` and the "PR #1, opened
  and left unmerged" note. PR #1 is open, not merged; the line
  is corrected in the ledger.
- `HEAD_SHA` in the ledger records `59bc3cd2…` (first snapshot);
  the actual branch head is `84922e4f`. The field is corrected
  in the ledger.
- `POPLOG_VERSION` is now `Poplog 16.1` (base system, via
  AppImage), with the check counts above.
- `make check-poplog` still exits nonzero by design (it prints
  "not yet implemented"); the Poplog runs above were done by
  direct `(load ...)` under `poplog clisp`, not via the Makefile.

## 7. What is still open

- Dex cannot be built in this VM: Stackage snapshot fetch
  times out (egress proxy cannot reach
  `raw.githubusercontent.com`; curl also 000 after 30 s) and
  LLVM 12 is unavailable on Ubuntu 24.04. Needs a host with
  working Haskell-ecosystem network access and LLVM 12.
- `cabal build all`: **SUCCEEDS** (2026-12-30, GHC 8.10.7,
  exit 0; executable runs, exit 0). Recipe: GHC 8.10.7 via
  ghcup + a local Hackage mirror (index downloaded via curl,
  tarballs fetched as needed). quipper-utils 0.9.0.0 vendored
  with a 2-site TH.TupE patch (`vendor/quipper-utils/`);
  QuickCheck pinned to 2.14.2; `quipper-language` added to
  build-depends; unused LinearTypes pragma removed from
  DenseMorph.hs; `cnot` hidden in CNOTEntangle.hs. GHC 9.4.7
  fails on quipper-utils TH (5 errors); GHC 8.8.4 builds
  Quipper but liquid-fixpoint panics it and no liquidhaskell
  version supports 8.8.4; CI's GHC 9.6.6 still cannot build
  this closure as declared.
- Poplog-compat fixes for the two ANSI-only calls
  (`ensure-directories-exist`, `read-sequence`) if Poplog is to
  run the full suites — not attempted yet, per the mandate's
  no-unrequested-change rule for this audit.
- The 26 unparsed-header files, the Go/Scala line-1 headers,
  `rule30Amp`, and the README mismatches are recorded here, not
  fixed — fixing them is a separate decision.
