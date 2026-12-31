# SNAKLTALK — GNU Smalltalk Execution Evidence — 2026-12-30

## Result

**SNAKLTALK_CHECKS: 38/38 — all checks PASS, exit code 0.**
`== snakltalk test: DONE ==`

- Runtime: **GNU Smalltalk 3.2.5** (`gst --version` → `GNU Smalltalk version 3.2.5`).
  Installed 2026-12-30 20:22 PST from Ubuntu's own jammy .debs
  (gnu-smalltalk + gnu-smalltalk-common + libgst7, all 3.2.5-1.3ubuntu1);
  `apt-get update` could not supply it (noble universe has no gnu-smalltalk).
- Command (from the errant-ggml directory):
  `LANG=C.utf8 LC_ALL=C.utf8 gst snakltalk-gst-loader.st`
- Exit code: **0** (the test ends `ObjectMemory quit: 0` iff every check passes).
- Full log: `/tmp/gst-loader-run4.log`.
- Checkpoint image: `vortex-agent-2-epoch-1.im` created during the run
  (3,089,064 bytes); its SHA-256 was verified against the checkpoint's
  recorded imageHash by an independent probe (see §6).

## Files

| file | lines | SHA-256 | status |
|---|---|---|---|
| `snakltalk.st` | 647 | `80f38db7a4979ad1dde66e899b8477c512b7e002952c9529acf63651db9a034a` | SUPPLIED — byte-for-byte, never edited |
| `snakltalk-vortex.st` | 770 | `e8d3a8cb4061c19b7424fe4c6521b37e2ce7fc170366053c33cbb8b1b4b1301e` | corrections file, GST-dialect fixes applied (see §4) |
| `snakltalk-test.st` | 116 | `e27fe5bb82b3425432c13d3389d5a0faefa9b09b710a4905a8c8792df9677071` | test script, `#()` + counter fixes applied (see §4) |
| `snakltalk-gst-loader.st` | 132 | `37d58586a1ef73b17a77e2349bfb5b4c83c26bb20df9d57bed40f28e023067c4` | NEW — GST loader (see §3) |

The supplied `snakltalk.st` hash is unchanged from the received copy
(`80f38db7…034a`). No repo edits, no push, no merge, no Python, no
translation of the Smalltalk into any other language. All execution is
native GST 3.2.5.

## 1. First run failure (2026-12-30 20:23 PST, log `/tmp/gst-first-run.log`)

`LANG=C.utf8 gst snakltalk.st snakltalk-vortex.st snakltalk-test.st` failed:
classes were never defined. First errors: `Object: nil error: did not
understand #consumed` at snakltalk.st:18, `snakltalk.st:19: expected
expression`, `snakltalk-vortex.st:68: expected object`,
`snakltalk-test.st:49: expected true, false or nil`. gst exit code was 0
despite the errors — exit 0 alone means nothing; the PASS/FAIL counts decide.

## 2. Root causes (each proven by a minimal repro, not assumed)

### 2a. GST 3.2.5 does NOT treat `Class >> method` as a method definition

The sources use Squeak/Pharo fileout syntax (`Class >> header` + body).
GST 3.2.5 parses `>>` as the ordinary binary message (compiled-method
lookup, `Behavior>>>>`). Repro (`/tmp/gst-repro/probe1.st` etc.):
a class + `ReproFoo >> init` + body, filed in with or without `!`
separators, defines NO method (body runs as a do-it with self=nil).
GST's own format works: `!Class methodsFor: 'category'!` + bare method
header (no `Class >> ` prefix) + `!!`. Class-side
`!Class class methodsFor: 'category'!` also works. Class redefinition
preserves methods (extra ivars appended are safe).

### 2b. `#(bare symbols)` is a parse error in GST 3.2.5

`#(observe)` → `expected true, false or nil`. GST requires `#(#observe)`.
Numbers `#(1 2 3)`, strings `#('observe')`, `#(true false nil)`, nested
`#((1 2) (3 4))` are fine bare. Fixed in vortex/test files only.

### 2c. Missing selectors / dialect differences (all probed)

- No `DateAndTime` class (use `DateTime now printString`;
  `DateTime now asString` also fails). Fixed 6× in the vortex file.
- No `String>>subStrings:` (use `substrings:`), no `String>>trimSeparators`
  (new `ModelOps class >> trimValue:` helper), no `FileStream>>binary`
  (reads are raw bytes on Linux; `readBytes:` answers a ByteArray).
- `GST new` does NOT send `initialize` (proven: `ProbeInit new flag = nil`).
  Squeak/Pharo `new` does. Every bare `WormChain new` therefore left the
  `chain` ivar nil (see §4, fix 3).
- `SHA256 hashBytes:` had a Smalltalk-precedence bug (see §4, fix 4):
  `(bi - 1) * 64 + (i - 1) * 4` parses as
  `((((bi - 1) * 64) + (i - 1)) * 4)` — binary messages share precedence.
  Single-block inputs hashed correctly by accident (`bi = 1` zeroes the
  term); every multi-block input failed at index 257/513/1025.
- `consumed` is shadowed: every `LinearObject` subclass redeclares a
  `consumed` ivar, so GST keeps two slots
  (`Tensor allInstVarNames = (#consumed #shape #dtype #seal #size #offset
  #consumed)`). `initialize:`/`consume` maintain the subclass slot;
  `LinearObject>>isConsumed` reads the never-set superclass slot and
  answers nil. Proven by slot probe (`instVarAt: 1 = nil`,
  `instVarAt: 7 = false`, after `consume` still `isConsumed = nil`).
- `Collection>>asString` on an Array of SmallIntegers raises
  (`Invalid argument 0: must be a Character` — it copies elements as
  characters). The supplied `VortexCivilization>>vote:` passes the tally
  `{for. against}` as a WORM payload; under GST that raises (see §4, fix 6).
- `TensorOps>>verifySeal:` recomputed `SHA256(canonicalEncoding)` but
  compared it to the seal's hash, which `sealTensor:` computed as
  `SHA256(canonicalFullEncoding)` — two different inputs, so it could
  never accept a genuine seal (see §4, fix 5).
- GST 3.2.5 block-temp quirk (see §4, fix 7): a block that assigns to a
  captured do-it temp stops persisting the assignment after the SHA256 +
  WormChain workload — temp counters froze at 14 after check 15 (repros in
  `/tmp/gst-repro/probe-freeze*.st`, `probe-count.st`, `probe-holder.st`).
  Mutating a heap object (`Array at:put:`) survives; temp assignment does not.

## 3. Loader — `snakltalk-gst-loader.st` (new file)

Pure do-it Smalltalk, GST-compatible only. It converts each source file
line-by-line into GST `methodsFor` chunks in `/tmp` (`/tmp/snakltalk-gst.st`,
`/tmp/snakltalk-vortex-gst.st`), then `FileStream fileIn:`s the converted
copies and the test file. The supplied file is never modified.

- Method header (`Class >> name` / `Class class >> name`, detected by
  `' >> '` + head-word validation) → emits `!Class methodsFor: 'snakltalk'!`
  (or `!Class class methodsFor: 'snakltalk'!`) followed by the method source
  with the `Class >> ` prefix STRIPPED (GST chunk methods carry no prefix);
  closes the chunk with `!!`. A non-blank column-0 line ends a method.
- Class definition (`X subclass: #Y`, copied until the line ending `.`) →
  closes with `!`. Everything else is copied verbatim (comments, the
  `SealedImage genesis:` tail, blank lines).
- After filing in, it reports per-class instance/class methodDictionary sizes.
- Run from the errant-ggml directory: `gst snakltalk-gst-loader.st`.

Note: `snakltalk-loader.st` in the same directory is a DIFFERENT file — a
Pharo loader written in the parallel chat (Pharo syntax: `package:`,
`asFileReference`, `Smalltalk compiler evaluate:`). It is not used here and
was not overwritten. The other chat also installed Pharo under `runtime/`;
this execution is GST only, as tasked.

Conversion counts (run4): snakltalk.st 97 methods, snakltalk-vortex.st
74 methods. Method report (run4): LinearObject 4/0, KernelCap 10/0,
Tensor 10/0, Seal 6/0, Verdict 3/2, WormChain 5/1, Expert 6/0, Router 5/0,
Model 8/0, VortexAgent 37/0, VortexCivilization 10/1, SealedImage 5/4,
TensorOps 0/11, MoEOps 0/4, ModelOps 0/8, SnaklCanonical 0/3, SHA256 0/9.
Genesis phrases print from the supplied tail
("Forth is the metal. / Prolog is the law. / Linear types are the vow. /
WORM is the memory. / Objects are linear. Messages are capabilities. The
image is WORM-sealed. / Ω / Ω").

## 4. File changes (vortex + test only; supplied file untouched)

### snakltalk-vortex.st (708 → 770 lines)

1. 6× `DateAndTime now asString` → `DateTime now printString` (WormChain
   append:, VortexAgent seal, VortexCivilization seal, TensorOps sealTensor:,
   MoEOps sealMoE:, ModelOps sealModel:).
2. `#(observe sealState reportStatus actSeal actVerifyChain)` →
   `#(#observe #sealState #reportStatus #actSeal #actVerifyChain)`.
3. `subStrings: Character nl` → `substrings: Character nl` (readMetadata:).
4. Deleted 2× ` stream binary.`; 2× `^ bytes.` → `^ bytes asByteArray.`
   (readBytes:count:, readImageBytes:).
5. `trimSeparators` → new `ModelOps class >> trimValue:` helper.
6. SHA256 precedence fix:
   before: `base := (bi - 1) * 64 + (i - 1) * 4.`
   after:  `base := ((bi - 1) * 64) + ((i - 1) * 4).`
   (comment records that Smalltalk binary messages share precedence.)
7. `WormChain class >> new` added:
   `^ super new initialize.` — GST `new` does not initialize; bare
   `WormChain new` (supplied initializers + test) left `chain` nil.
8. `isConsumed` overrides added for Tensor, KernelCap, VortexAgent
   (`^ consumed.` — answers the subclass slot that `initialize:`/`consume`
   maintain, instead of the never-set `LinearObject` slot).
9. `TensorOps class >> verifySeal:expected:` fixed: recomputes
   `SHA256(anInput canonicalFullEncoding)` — the input `sealTensor:`
   actually sealed — and checks `expectedSeal artifact =
   ('tensor_' , anInput seal)`. Before, it recomputed the allocation
   encoding and could never accept a genuine seal.
10. `VortexCivilization >> vote:` override added: same vote/count/return as
    the supplied method, but the WORM payload is the string
    `for asString , ':' , against asString` instead of the integer Array
    `{for. against}`, whose `asString` raises under GST.

Known latent defect, NOT changed (not exercised by the test): Expert,
Router and Model also redeclare `consumed`, so their `isConsumed`
(`LinearObject>>isConsumed`) reads the never-set superclass slot. Their
own `consume` methods maintain their own slots, so double-consume is
still caught by their own `consume`; only the `isConsumed` predicate is
untruthful for them. No test exercises Expert/Router/Model; left untouched
(minimal scope).

### snakltalk-test.st (112 → 116 lines)

1. 6× `#(symbol)` → `#(#symbol)` (lines 49, 59, 61, 89, 90, 91).
2. Counters moved from do-it temps to a holder Array `counts`
   (`counts := Array with: 0 with: 0`; `counts at: 1/2 put: ...`;
   summary and `quit:` read `(counts at: 1/2)`). The check block's
   temp assignments stop persisting after the SHA256 + WormChain workload
   (see §2c); the holder is not affected. No check was weakened or removed;
   the test still has all 38 checks and still exits 0 only if all pass.

### snakltalk-gst-loader.st (new, 132 lines)

See §3. One fix during debugging: the converter first emitted the method
header verbatim (`LinearObject >> initialize` after the `methodsFor:` line),
which GST parses as a message send ("parse error, expected '!'"). Fixed to
strip the `Class >> ` prefix and emit only the source after ` >> `, and to
close chunks with `!!` (the form proven by repro4).
## 5. Full test output (run4, 38/38, exit 0)

```
SNAKLTALK — vortex corrections test
  PASS  SHA256 empty
  PASS  SHA256 abc
  PASS  SHA256 abc is 64 hex
  PASS  Tensor seal = SHA256([2,3]|f32) = 4b101ed0...
  PASS  Tensor size = 6
  PASS  Tensor not consumed at alloc
  PASS  WormChain length = 3
  PASS  WormChain lastSeal = third seal
  PASS  WormChain verify untampered
  PASS  WormChain verify rejects tampered payload
  PASS  cap authorizes observe
  PASS  cap does not authorize sealState
  PASS  execute observe with authorized cap
  PASS  execute sealState with unauthorized cap rejected
  PASS  execute with cap the agent does not hold rejected
  PASS  addCapability: by the agent itself rejected
  PASS  grant with disallowed operation rejected
  PASS  grant to non-member rejected
  PASS  vote for authorized proposal
  PASS  vote against unauthorized proposal
  PASS  civilization vote collects agent votes
  PASS  matmul [2,3]x[3,4] -> [2,4]
  PASS  matmul incompatible inner dims rejected
  PASS  sealTensor returns evidence
  PASS  verifySeal accepts the real seal
  PASS  verifySeal rejects a forged seal
  PASS  inference cycle 1 continues
  PASS  inference cycle 2 continues
  PASS  inference cycle 3 deadlocks (goals exhausted)
  PASS  checkpoint has worldImage
  PASS  checkpoint imageHash is 64 hex
  PASS  checkpoint agentIdentity
  PASS  checkpoint worldEpoch = 1
  PASS  checkpoint outstandingGoals = 0
  PASS  checkpoint outstandingDebt = 156
  PASS  checkpoint previousSeal is 64 hex
  PASS  checkpoint reasoningTrace non-empty
  PASS  checkpoint executionEvidence non-empty
SNAKLTALK_CHECKS: 38/38
== snakltalk test: DONE ==
```

(GC notices `"Global garbage collection... done"` appear between sections;
they are GST's own progress messages, not failures.)

## 6. Checkpoint / image verification

- `vortex-agent-2-epoch-1.im` was created in the errant-ggml directory
  during run4 (3,089,064 bytes). The run4 test asserts the checkpoint
  fields (worldImage, imageHash 64 hex, agentIdentity agent-2, worldEpoch 1,
  outstandingGoals 0, outstandingDebt 156, previousSeal 64 hex,
  reasoningTrace/evidence non-empty) — all PASS.
- Independent probe (replicating the test's §8 exactly — same agent,
  same epoch, same filename; `/tmp/gst-repro/probe-checkpoint.st`):
  cycles `#continue #continue #deadlock`; checkpoint imageHash
  `d68beb206e62673b098f669bdd83173954ac84bad8fd086690e0954250ec99a4`;
  `sha256sum vortex-agent-2-epoch-1.im` =
  `d68beb206e62673b098f669bdd83173954ac84bad8fd086690e0954250ec99a4`
  (3,066,904 bytes in the probe run) — EXACT MATCH. The checkpoint's
  imageHash is the SHA-256 of the saved image bytes. (Image byte sizes
  vary slightly run to run with heap/GC state; each run's hash matches
  its own file.)
- Restore check: attempted `gst -I vortex-agent-2-epoch-1.im`; it did NOT
  complete within 150 s (timeout exit 124; gst sat reading stdin, output
  `stdin:1: Terminated`). The image's restorability is therefore NOT
  established — recorded as unrun, not as passed. (Note: `gst -i`
  lowercase is the wrong flag — it parses the binary as source and emits
  "Invalid character" per byte; killed, 47 MB log discarded.)
- SHA256 multi-block correctness, verified separately against `sha256sum`
  for 23 input lengths (0, 1, 3, 10, 14, 55, 56, 57, 63, 64, 65, 78, 119,
  120, 121, 127, 128, 129, 173, 200, 311, 312, 1000 bytes of `x`):
  every GST digest matches `sha256sum` exactly, including all lengths
  that failed before the precedence fix (probe
  `/tmp/gst-repro/probe-sha-boundary.st`).

## 7. Status fields

- SMALLTALK_NATIVE_EXECUTION = PASS (38/38 under GNU Smalltalk 3.2.5).
- SHA256_VECTORS = PASS (standard vectors + 23 lengths vs `sha256sum`).
- TENSOR_SEAL_HASKELL_AGREEMENT = PASS (`4b101ed0…`).
- WORM_CHAIN_VERIFIED = PASS (append/verify/tamper rejection).
- LINEAR_OBJECT_CHECKS = PASS (capability authorization, self-grant
  rejection, vote, inference cycles #continue/#continue/#deadlock).
- CHECKPOINT_IMAGE_VERIFIED = PASS (imageHash == sha256sum of saved bytes).
- IMAGE_RESTORE = UNRUN (see §6; not claimed).
- HISTORICAL_DEBT = 156; CUMULATIVE_PROTOCOL_VIOLATIONS = 5;
  NEW_DEPENDENCIES = 0 (GST 3.2.5 was installed under Ahmad's 2026-12-30
  20:12 PST authorization and is a toolchain/runtime, recorded as such).
- ACCEPTANCE_STATUS = DEADLOCK (unchanged; this execution does not lift it).
