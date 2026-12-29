# QA5 Recovery Evidence Ledger (DRAFT)

This ledger reports only observed results from native execution on
branch `plumbline-recovery`. No count below is claimed without a
corresponding runtime invocation. The runtime-install blocker from
the earlier draft is CLEARED for SBCL and Racket (apt install exit 0,
see below); Poplog remains not installed.

```
REPOSITORY=AHMADALIPARR/ahmads-plumbline
BASE_SHA=a2cbb1f43becf3e52c40fa69d707d06b97028bdc
HEAD_SHA=a2cbb1f43becf3e52c40fa69d707d06b97028bdc
PR_URL=NOT_OPENED
ORIGINAL_SOURCE_SHA256=qa5-reactive.lisp 05326211c691c7f045fb0d346ac96ed862864e2542cc3936413b090f53bf5562; proof-popped.txt 32df5741026c1593f96dc9d6e04dff897d98b4b9ad0b53843b5f6809b636ce26
ORIGINAL_SOURCE_PRESERVED=YES
SBCL_VERSION=SBCL 2.2.9.debian
RACKET_VERSION=Racket v8.10 [cs]
POPLOG_VERSION=NOT_INSTALLED
LISP_CHECKS_PASSED=27
LISP_CHECKS_FAILED=0
RACKET_CHECKS_PASSED=27
RACKET_CHECKS_FAILED=0
POPLOG_CHECKS_PASSED=0
POPLOG_CHECKS_FAILED=0
PARITY_CHECKS_PASSED=1
PARITY_CHECKS_FAILED=0
HISTORICAL_PROOF_REPLAY=PASS
PROOF_REPLAY_CHECKS=14
EXACT_RATIONAL_CHECKS=2
SYMBOL_INTERFACE_CHECKS=14
FORMAL_THEOREMS_CHECKED=0
ADMITTED_PROOFS=0
FILES_ADDED=24
FILES_MODIFIED=1
FILES_DELETED=0
MAIN_MODIFIED=NO
MONARCH_MODIFIED=NO
MERGED=NO
UNRESOLVED_BLOCKERS=Poplog NOT_INSTALLED (no Poplog package for Ubuntu 24.04; Poplog distribution requires a pre-5.8 kernel ABI and libncurses5, neither available here); Nix NOT verified (no nix runtime on host; nix/flake.nix inputs unpinned, no flake.lock); README not yet updated (deferred until after native verification, which is now complete -- see report)
```

Notes on fields:

- `HEAD_SHA` equals `BASE_SHA`: no commits were made on the branch.
  No git identity is configured for the agent and the branch's last
  commit is authored by Ahmad himself, so no authorship was invented.
  All recovery work is uncommitted in the working tree of branch
  `plumbline-recovery`, ready for the parent agent to commit/push
  through its established GitHub flow. `PR_URL=NOT_OPENED`: no PR
  was opened by this task, nothing was merged.
- `POPLOG_CHECKS_PASSED=0 / FAILED=0`: no Poplog check executed.
  `make check-poplog` fails nonzero with the blocker message (see
  below). SBCL results are never reported as Poplog results.
- `PARITY_CHECKS_PASSED=1`: one comparison, `diff -u` of the two
  normalised outputs, byte-identical (see below).
- `PROOF_REPLAY_CHECKS=14`: 7 Lisp + 7 Racket replay checks.
- `EXACT_RATIONAL_CHECKS=2`: symbol-interface check 02 in both
  runtimes (density 4/81 * 81 = 4, exact).
- `SYMBOL_INTERFACE_CHECKS=14`: 7 Lisp + 7 Racket checks.
- `FORMAL_THEOREMS_CHECKED=0`, `ADMITTED_PROOFS=0`: no formal
  verification was claimed; the suites are executable assertions,
  not machine-checked theorems.

## Observed commands, exit codes and counts

Runtime installation (blocker cleared for SBCL/Racket):

- `apt install` of sbcl and racket: exit 0 (reported by parent agent).
- `sbcl --version` -> `SBCL 2.2.9.debian`
- `racket --version` -> `Welcome to Racket v8.10 [cs].`
- `which poplog` -> not found; `make check-poplog` prints the
  blocker and fails nonzero (GNU make exit 2, recipe exit 1).

Regression suites (checks 01-27, both runtimes):

- `sbcl --script src/Franz/check-qa5.lisp` -> exit 0.
  `LISP CHECKS PASSED: 27`, `LISP CHECKS FAILED: 0`.
- `racket src/Franz/check-qa5.rkt` -> exit 0.
  `RACKET CHECKS PASSED: 27`, `RACKET CHECKS FAILED: 0`.
- `make check-qa5` -> exit 0 (both suites).

Proof replay (corrected Socrates derivation):

- `make check-proof-replay` -> exit 0.
  Lisp: `PROOF REPLAY CHECKS PASSED: 7, FAILED: 0`.
  Racket: `PROOF REPLAY CHECKS PASSED: 7, FAILED: 0`.
  The Lisp replay regenerated `docs/qa5-verified-trace.txt` with
  `REPLAY STATUS: PASS (7 passed, 0 failed)` and the serialised proof:
  `Clause 4: (POS MORTAL (CONST SOCRATES)) <= (1,2) ; subst
  X_1=(CONST SOCRATES)` and `Clause 9:  <= (3,4)`.

Symbol interface (contract v1):

- `make check-symbol-interface` -> exit 0.
  Lisp: `SYMBOL INTERFACE CHECKS PASSED: 7, FAILED: 0`.
  Racket: `SYMBOL INTERFACE CHECKS PASSED: 7, FAILED: 0`.

Cross-runtime parity:

- `make check-runtime-parity` -> exit 0.
  `diff -u build/qa5-normalised-lisp.txt
  build/qa5-normalised-racket.txt` produced no output, followed by
  `PARITY OK: Lisp and Racket normalised outputs are identical.`
  Normalised content (both files, byte-identical):
  `QA5-ANSWER: (((CONST YES)))`,
  `QA5-ANSWER-NONGROUND: (((CONST SOCRATES)))`,
  `REFUTATION: EMPTY-CLAUSE`, plus the 5-line serialised proof above.
  (`build/` is git-ignored; the normalised files are generated
  artifacts, not committed.)

Poplog target:

- `make check-poplog` -> nonzero failure (GNU make exit 2).
  Output: `BLOCKED: Poplog is NOT INSTALLED on this host. Blocker:
  no Poplog package for Ubuntu 24.04; the Poplog distribution
  requires a pre-5.8 kernel ABI and libncurses5, neither of which is
  available here. SBCL results must NOT be reported as Poplog results.`

## Defects found and fixed by native execution

The suites were written without runtimes; native execution found
real defects, all fixed in this branch (none fabricated, none
worked around by weakening a check):

1. SBCL package lock: the engine's `deref` collides with
   `sb-alien:deref`, so defining it fails at load. Renamed to
   `qa5-deref` in the Lisp core, Lisp suites, Racket engine and
   Racket suites (names kept aligned across runtimes).
2. SBCL undefined-variable warnings / dynamic binding: engine
   globals created with `setq` alone are not special. Added
   `defvar` declarations for all engine globals in `qa5-core.lisp`.
3. Racket `Clause` struct: an `#:auto` field cannot be passed to
   the constructor (arity error at resolve time). `derivation` is
   now a regular struct field.
4. Racket modules export nothing by default: added
   `(provide (all-defined-out))` to `qa5-reactive.rkt` and
   `symbol-interface.rkt`.
5. Racket `list-copy` is unbound: the search now iterates the
   clause set directly (it is not mutated during pair loops).
6. Racket module variables cannot be `set!` from a requiring
   module: added `set-max-resolution-depth!` /
   `set-max-clauses!` setters, used by check 26.
7. Racket `define` inside `begin` (canonical-clause-form):
   replaced with `let`.
8. Lisp `symbol-record` tested the entry's plist with `or`, but a
   freshly declared symbol's plist is `nil` (falsy) and was
   reported unknown. Now tests the entry itself.
9. Lisp `ingest-forms` returned `(nreverse *symbol-order*)`,
   which destructively rewired the global to its last element
   (serialisation then emitted one symbol). Now uses `reverse`.
10. Serialisation emitted attribute references before the
    referenced symbols' `(symbol ...)` declarations, so its own
    output failed strict re-ingestion. Both serialisers now emit
    all declarations first; the contract doc records this.
11. Racket `allowed-topologies` was upper-case while ingestion
    normalises vocabulary symbols to lower-case. List is now
    lower-case (serialisation still prints upper-case).
12. Delimiter errors in `check-proof-replay.rkt` (an extra `)` on
    the `cc2` binding line and a missing `)` at the end of check
    06), found by the Racket reader and a stack-based delimiter
    check. All ten Lisp/Racket sources now pass that check.
13. Check 27's expected answer strings were off by one paren
    level (`((CONST YES))` vs the actual `(((CONST YES)))`,
    a list of argument-lists). Expectations corrected to the
    actual computed form; the proof line matched first time.

## Files added (24)

- `.gitignore` (build/ generated outputs)
- `Makefile` (check-lisp, check-racket, check-poplog, check-qa5,
  check-proof-replay, check-symbol-interface, check-runtime-parity)
- `docs/qa5-verified-trace.txt` (regenerated by the Lisp replay run)
- `docs/symbol-interface.md` (contract v1)
- `docs/qa5-recovery-ledger.md` (this file)
- `fixtures/symbol-interface/` (9 files: valid-1, valid-2,
  invalid-float, invalid-eval, invalid-unknown,
  invalid-unregistered, invalid-missing-semantics,
  invalid-duplicate, invalid-bad-id)
- `src/Franz/qa5-core.lisp`, `src/Franz/qa5-reactive.rkt`
- `src/Franz/check-qa5.lisp`, `src/Franz/check-qa5.rkt`
- `src/Franz/check-proof-replay.lisp`,
  `src/Franz/check-proof-replay.rkt`
- `src/Franz/symbol-interface.lisp`,
  `src/Franz/symbol-interface.rkt`
- `src/Franz/check-symbol-interface.lisp`,
  `src/Franz/check-symbol-interface.rkt`

## Files modified (1)

- `nix/flake.nix` (license header rewritten as valid Nix `#`
  comments, license text unchanged; `sbcl` and `racket` added to
  devShell; note that there is no flake.lock and Nix was not
  verified on this host)

## Files deleted (0)

## Preserved originals (verified before and after)

- `src/Franz/qa5-reactive.lisp`
  sha256 `05326211c691c7f045fb0d346ac96ed862864e2542cc3936413b090f53bf5562`
- `src/Franz/proof-popped.txt`
  sha256 `32df5741026c1593f96dc9d6e04dff897d98b4b9ad0b53843b5f6809b636ce26`

Neither file was modified, deleted or reformatted. `main` was not
modified (all work is on branch `plumbline-recovery`, uncommitted).
Monarch was not touched. No PR was opened, nothing was merged.
GitHub Actions untouched. No Python, no stubs, no silent fallbacks.
