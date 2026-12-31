# S12 utqc-paper — Native Compiler Stage Completion (Ω-NONREC)

Date: 2026-12-30
Status: COMPLETE (verified tool; NOT acceptance — the paper is marked
RELEASE: NOT-ACCEPTED because the full 11-stage core is unestablished)
Workspace: `sedp-006-execution/omega-native-compiler/`
Files: `OmegaPaper.hs`, `OmegaPaperDriver.hs` (build in `build-s12/`)
Repo untouched: no push, no merge, no repo edits.

## 1. Rust audit (utqc-paper/src/lib.rs, 140 lines, pinned head 1071e10)

Read as plain text only. No cargo/rustc on the host; Rust NOT executed.
Public surface: `PaperError::Serialization(String)`;
`Theorem { name, statement, proof, circuit_hash }`;
`LatexDocument { title, authors: Vec<String>, theorems: Vec<Theorem>, seal: WormSeal }`;
`LatexDocument::new` (seal = `WormSeal::seal("PAPER", title, 0)`),
`add_theorem`, `to_latex()`, `export_circuit_theorem(circuit)`,
`PaperExport` (Pass `"paper-export"`).
One `#[test]`: `test_export` — Circuit::new(2,2), Hadamard on Qubit(0),
PauliX on Qubit(1); doc "Test"/["Author"]; asserts the LaTeX contains
`"\\title{Test}"` and `"Circuit Equivalence"`. No test of the seal, no
test of the circuit_hash value, no test of the statement text.

## 2. Defects found in the Rust paper semantics (documented, corrected)

- D1 (utqc-worm `WormSeal::verify`, governance C1): verify() computes
  the expected hash and NEVER compares it; returns `hash.len() == 64`.
  seal() hashes `label:payload:steps` while verify() recomputes over
  `label:artifact:steps` (a different string). seal() embeds a
  wall-clock timestamp (non-deterministic), and `LatexDocument::new`
  seals BEFORE any theorem is added, so the seal binds only the title.
  CORRECTION: `OmegaSeal.sealStage` (stage 12, canonical
  length-prefixed encoding, verified by recomputation, no timestamp),
  computed AFTER the document body is fixed, chained to the S10 seal.
- D2: `to_latex()` NEVER emits the seal — the exported document
  carries no seal, no vote, no verdict. CORRECTION: the Haskell paper
  carries a `\section*{Sealed Evidence}` block (S10 seal, paper seal,
  vote, circuit hash, policy, world digest, release verdict).
- D3: `export_circuit_theorem` asserts "compiles correctly" and
  "Verified by BDD equivalence check and WORM sealing", but the Rust
  BDD check is structural gate-sequence equality (C10) mapping
  Hadamard to constant-True (C11), and the seal is unverifiable (D1).
  CORRECTION: the statement CITES the evidence (S10 seal, S11 vote,
  S9 evidence bound into the S10 seal); the proof field states it is
  a citation, not a proof; the paper does NOT claim "compiles correctly".
- D4: `circuit_hash` is sha256 of the Rust Debug format (`{:?}`),
  Rust-specific and not reproducible outside Rust. CORRECTION:
  circuit_hash is the native SHA-256 of the canonical governed
  artifact payload bytes. Same role, different bytes; the Rust hash
  value is NOT comparable.
- D5: `PaperError::Serialization` exists but no serialization path can
  fail (`to_latex` is infallible string building). In Haskell,
  `paperEncode` is total; decode failures are `StageFailed`.

## 3. Paper format (Rust skeleton ported exactly + D2 evidence section)

Preamble/title/author/`\begin{document}\maketitle`, per theorem
`\begin{theorem}[Circuit Equivalence]` + statement + `\end{theorem}` +
`\begin{proof}` + proof + `\end{proof}`, then the Sealed Evidence
section, then `\end{document}`. Theorem name "Circuit Equivalence"
verbatim; Rust PaperExport title/authors verbatim
("sovereign-utqc: Non-Recursive Universal Trusted Quantum Compiler",
["SnapKitty Collective"]).

## 4. What the paper proves / does NOT prove

The paper is a SEALED EXPORT of the compiled artifact and its
evidence, NOT itself a proof of correctness. It proves (by
recomputation): the S10 seal verifies, the S11 vote re-verifies, the
paper seal verifies and chains to the S10 seal, and the release
verdict is core && paper. It does NOT prove: circuit correctness, BDD
semantic equivalence (structural lowering only), or the full 11-stage
core (S1–S6, S8 unimplemented; S7 evidence not carried in the Governed
payload) — so every paper produced here is marked NOT-ACCEPTED.

## 5. Input / output encodings

- Governed input (S11 output): `seal:<64 hex>|payload:<inner>` where
  the seal is `sealStage 10 genesisSeal <inner> "linearCheck:PASS" 1
  <world digest>`. Inner payload must be a single-line gate sequence
  (`X<n>`, `C<c>,<t>`, `;`/space separated); Hadamard and other
  non-Boolean gates are rejected.
- S11 does NOT persist the vote in the payload. The paper
  reconstructs the canonical S11 vote deterministically from the
  payload and RE-VERIFIES it via `Governance.castVote` (no
  auto-generated approval, governance C2).
- Exported output: the LaTeX paper text. `paperEncode`/`paperDecode`
  round-trip (verified by test B4/B5).
- Paper seal: `sealStage 12`, prev = S10 seal hash, artifact =
  canonical length-prefixed encoding of (title, authors, theorem
  name/statement/proof/circuit-hash, artifact payload, S10 seal,
  vote, release word, release reason, scope), evidence =
  `paperExport:PASS;governance:omega-governor;release:<word>`,
  policy 1, world digest. Binds paper content + S10 seal + vote.
- LIMITATION: `OmegaCompiler` keeps `MkArtifact` private, so
  `paperStage` manufactures the Exported artifact via
  `unsafeTestArtifact` (test-only escape hatch). The paper's evidence
  is the document itself, not the Artifact constructor; integration
  should move `paperStage` into `OmegaCompiler` (replacing
  `paperExport`) so the constructor authority holds.

## 6. Results (actually run)

- GHC 8.10.7, `--make -Wall -O2 -hide-all-packages -package base`,
  0 warnings, exit 0.
- Driver: 31/31 PASS, exit 0 (re-run identical, same seals).
  Differential A1–A6 (Rust test_export assertions + format skeleton,
  source only — Rust NOT executed): 6/6. Handoff B1–B6 (real S11
  output fed into `paperStage`): 6/6. Release verdict C1–C6: 6/6.
  Determinism D1–D2: 2/2. Seal E1–E3: 3/3. Negative controls
  N1–N8 (malformed payload, corrupted S10 hash, tampered paper seal,
  tampered S10 seal, RELEASE flipped to ACCEPTED, non-Boolean gate
  payload, empty inner payload, tampered vote): 8/8 rejected by real
  failure paths.
- Liquid: SAFE (114 constraints checked), exit 0, on `OmegaPaper.hs`
  (refinements: `stageEvidenceOK` iff, `releaseVerdict` iff,
  `notAcceptedWhenCoreFails`).
- Seals (handoff payload `X0;C0,1`):
  PAPER-SEAL `86034416bc35ff81266942fcdf47a3f46972df5a6a445df2b23df97c0dc2e47f`,
  S10-SEAL `1ea83d367b210e87a2e6b2b06a26c922f4a0963877f01974cceda6f3463f8cf6`.
- Recursion audit (OmegaPaper.hs only): DIRECT_RECURSION = 0
  (verified per-function: every apparent self-mention is the
  definition line or a string literal in an error message).
  TRANSITIVE_RECURSION: YES — `Governance.lookupAgent`
  (directly recursive; reached via `registerAgent`/`castVote`) and
  `Sha256.chunksOf` (directly recursive; reached via `sha256Hex`).
  `OmegaSeal`, `OmegaCompiler` (functions used), and
  `OmegaNonRecursive` contribute no recursion.

## 7. Per-stage fields

- SOURCE_PROVENANCE=sovereign-utqc crates/utqc-paper/src/lib.rs (140 lines), pinned head 1071e10357339c28f8443c98d6c456a7d1715812, read as plain text only; Rust NOT executed (no cargo/rustc); governance corrections SOVEREIGN-UTQC-governance-port-2026-12-30.txt §2 applied (C1, C2, C6, C10, C11, C14); defects D1–D5 documented above
- TYPED_INPUT=Artifact 'Governed, payload "seal:<64 hex>|payload:<inner gate-sequence>"; S10 seal verified by recomputation; S11 vote reconstructed and re-verified via Governance.castVote
- TYPED_OUTPUT=Artifact 'Exported, payload = LaTeX paper document in the Rust format + Sealed Evidence section (seal, vote, release verdict); paperEncode/paperDecode round-trip verified
- NATIVE_EXECUTION=GHC 8.10.7 --make -Wall -O2 -hide-all-packages -package base, 0 warnings, exit 0; driver 31/31 PASS, exit 0 (re-run 31/31, same seals)
- DIFFERENTIAL_TESTS=Rust test_export vectors (source only, Rust NOT executed): 6/6 — latex contains "\title{Test}" and "Circuit Equivalence", preamble exact, PaperExport title/authors, statement cites evidence without claiming "compiles correctly", circuit_hash 64 hex = sha256 of canonical payload (Rust Debug-format hash NOT comparable, D4)
- LIQUID_REFINEMENTS=SAFE (114 constraints checked), exit 0; stageEvidenceOK / releaseVerdict / notAcceptedWhenCoreFails; omegaRelease itself not re-proved (frozen OmegaNonRecursive reused)
- DETERMINISM_CHECKS=2/2 — paperStage twice on same Governed input bit-identical; full S9–S11→S12 chain run twice bit-identical (same PAPER-SEAL 86034416… across runs)
- SHA256_SEAL=PAPER-SEAL 86034416bc35ff81266942fcdf47a3f46972df5a6a445df2b23df97c0dc2e47f (stage 12, prev = S10 seal, binds paper content + S10 seal + vote, verified by recomputation); S10-SEAL 1ea83d367b210e87a2e6b2b06a26c922f4a0963877f01974cceda6f3463f8cf6 (verified by recomputation from the artifact payload)
- NEGATIVE_CONTROLS=8/8 rejected by real failure paths: malformed payload, corrupted S10 hash, tampered PAPER-SEAL, tampered S10-SEAL, RELEASE flipped to ACCEPTED, non-Boolean gate payload (H0;X1), empty inner payload, tampered vote
- DIRECT_RECURSION=0
- TRANSITIVE_RECURSION=YES — Governance.lookupAgent (via registerAgent/castVote), Sha256.chunksOf (via sha256Hex); no other workspace recursion reached
- BENCHMARK_RESULTS=NOT_RUN

## 8. Handoff result

S11→S12 handoff SUCCEEDED: real `agentGovernance` output for payload
`X0;C0,1` (2 qubits, 2 gates) fed into `paperStage` returns Right; the
paper verifies end to end (`verifyPaperText` True); the paper is
marked RELEASE: NOT-ACCEPTED (full core unestablished — S1–S6, S8
unimplemented, S7 evidence not carried), which is the honest verdict,
not a failure of the handoff. A paper from a failed core is therefore
produced but EXPLICITLY MARKED as not-accepted (the second of the two
allowed outcomes); a paper from failed S10/S11 evidence is not
produced at all (Left).
