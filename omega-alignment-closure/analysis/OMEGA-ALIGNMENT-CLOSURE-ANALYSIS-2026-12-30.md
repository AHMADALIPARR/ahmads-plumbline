OMEGA ALIGNMENT CLOSURE — ANALYSIS EVIDENCE (items 1, 2, 3, 8, 10)
Date: 2026-12-30 (analysis run 2026-12-31 06:07–06:09 UTC / 22:07–22:09 PST)
Worker: ANALYSIS (read-only). No modification to omega-native-compiler/
or omega-acceptance/ (verified: nothing written in omega-native-compiler/
after 06:05; the omega-acceptance build/.liquid files timestamped
06:05:52–06:05:59 are concurrent work by another agent, before this
worker's first build at ~06:07; this worker's GHC outputs are all under
analysis/build/). No Python used (0 new violations; cumulative stays 6).
No new compiler, no new PUEIR version, no duplicate implementations.
No repo edits, no push, no merge, no PR creation.

Method: read the stage modules + NativeCompiler.hs + frozen
OmegaCompiler.hs, then ran a purpose-built read-only probe
(AnalysisProbe.hs, base-only Haskell, GHC 8.10.7, -Wall -O2,
0 warnings) that calls the existing exported stage/pipeline
functions and prints what they return. The probe was compiled
with -i include paths pointing at the read-only source dirs and
-hidir/-odir under analysis/build/, so no source dir was written.
Probe result: 6/6 sections PASS, exit 0 (analysis-probe.log).
All "verified by execution" claims below come from that probe run,
unless explicitly marked CITED (from the stage-completion record §n).

================================================================
ITEM 1 — PRECISE RELATIONSHIP: 148-GATE DEMONHOLE INPUT → 24-GATE OUTPUT
================================================================

INPUT ARTIFACT (executed, not assumed)
  Source: PUEIR native Circ, demonholeGates (1/2) 1 4 (HISTORICAL
  plain-reversal unscramble; DemonHoleCirc.hs in /home/hatch/tmp/pr5/
  pueir/native/circuit/, read-only). Gate-count recurrence
  G(4) = 148; demonholeCount 4 == 148 (probe-verified).
  Gate census (gateTypeCode, count) — probe-measured:
    Hadamard (0): 36, T (5): 36, Rz (10): 12, CNOT (11): 60, SWAP (13): 4.
    Total 148. Parameterized gates: 12 Rz, thetas
    [0.5,0.5,0.25,0.25,0.5,0.5,0.25,0.25,0.125,0.125,0.125,0.125]
    (base gjw 1/2, cross-couple 1/4 and 1/8; encoded at 1e6 scale as
    500000 / 250000 / 125000).
  Encoding (NativeCompiler.encodeGateRaw / encodeGatesRaw):
    per gate [typeCode, nControls, controls..., nTargets, targets...,
    hasParam, round(theta*1e6)]; concatenated as
    "D:952:<integers>", 2045 chars, 952 integers.
    First 14 ints: [0,0,1,1,0,0,11,1,1,1,2,0,0,5] (first gate H on
    wire 1). Last gate: H on wire 5 (typeCode 0, no param); last 8
    ints [...,0,0,0,0,1,5,0,0].

PER-STAGE TRACE (all payloads re-run by the probe; full payloads
dumped to analysis/payloads/; hashes in §ITEM 3 below)

  S0 Raw    "D:952:..." 2045 chars, 952 ints.
  S1 Field  "F:952:..." 2045 chars, 952 ints.
    fieldStage canonicalizes each int mod p (Goldilocks
    p = 18446744069414584321). All 952 ints are non-negative and
    < p (probe-verified), so S1 is VALUE-IDENTICAL here: only the
    prefix changes D: → F:. Nothing is aggregated or discarded.
    Survives: the complete flat integer list, in order.
  S2 Poly   "P:950:..." 2041 chars, 950 ints.
    polyStage normalizes (strips trailing fieldZero coefficients).
    Drops exactly the last two ints, both 0 (probe-verified:
    drop 950 == [0,0]) — the last gate's [hasParam=0,
    paramScaled=0]. Everything else survives in order.
  S3 Reson  "R:12201115129945927680:<a>/<b>:approx=1.325791367714839e199"
    455 chars. THE COLLAPSE. From 950 coefficients:
      word: class = e1 mod 96 = 0 (e1 = 0, first gate H);
        payload = Σ_{i>=2} |e_i| * 96^(i-2) mod 2^57
                = 95321211952702560; wordBits = 12201115129945927680.
        (wordFromCoefficients, OmegaResonance.hs.)
      PhiVal: P(φ) = Σ e_i φ^(i-1), exact rationals; a and b are
        ~200-digit integers over denominator 1 (full values in
        analysis-probe.log §2 and payloads/s3-Resonance.txt).
        The approx field is the Double rendering of the exact pair.
    What survives: ONE 64-bit word (7-bit class + 57-bit payload,
    both many-to-one reductions of the 950 coefficients) and ONE
    exact rational pair (a,b) = the polynomial evaluated at φ.
    What is lost: the individual coefficients — order beyond the
    weighted sum, the per-gate identities, the 12 Rz thetas as
    thetas (they survive only inside the two aggregates).
    NOTE: P(φ) is exact, but one rational pair cannot encode 950
    integers; the word is a mod-2^57 hash-like fold. There is no
    inverse from (word, a, b) back to the 950 coefficients.
  S4 PrimeMask  "PM:33554431:2,3,...,97:<ma>/1:<mb>/1" 486 chars.
    primeMaskStage masks the S3 rationals with the FIXED stageMask
    (OmegaPrimeMask.hs:298-299: bits 0..24 set, word 2^25-1 =
    33554431): maNum = numerator(a) XOR 33554431,
    mbNum = numerator(b) XOR 33554431; denominators unchanged (1,1).
    The mask word itself is a pipeline constant, NOT derived from
    the input. Survives: masked numerators + denominators.
    Lost to the pipeline here: nothing yet — but see S4→S5.
  S5 Boundary  "boundary:v1|seed=31,255|anchor=3|orbit=2047|total=12288|
    orbits=[2048,2048,2048,2048,2048,2048]|free=true" 104 chars.
    boundaryStage consumes ONLY the mask word (see ITEM 8).
    seedIndex = 33554431 mod 12288 = 8191; seed = latticeFromIndex
    8191 = (31,255); anchor 3 is the unique anchor whose orbit
    contains the seed; orbit 2047 is the unique mask with
    urefApply(anchor3, 2047) == seed; certificate is the fixed
    full-lattice certificate (total 12288, six orbits of 2048,
    free). Every S5 field is a function of the FIXED mask word
    33554431. NO input bit reaches S5 (proved by execution, §4).
  S6 PIRTM  "C3,11;C4,11;C0,11;C1,11;...;C10,11;C0,11" 145 chars,
    24 CNOT gates. boundaryToProgram (INTEGRATION-DEFINED, not
    Rust): 12 tensors; base MatMul 3 ((3+1) mod 6) 11; one MatMul
    i ((i+1) mod 11) 11 per set bit of orbit mask 2047 (all 11
    bits 0..10 set). Each MatMul lowers to exactly 2 CNOTs
    (lowerMatMul: [C(a,c), C(b,c)]). 12 ops × 2 = 24 gates.
    The base op duplicates bit-op i=3 (MatMul 3 4 11 appears
    twice), so the 24-gate list contains a repeated pair.
    Survives from S5: anchor (3) and orbit mask (2047) only,
    encoded as the op list. Nothing else.
  S7 BDD  1803 chars. bddEquivalence lowers each of the 24 CNOTs
    to a BDD node (gateToBdd); variables are the 0-based tensor
    ids 3..11. Survives: the 24 CNOTs as Boolean functions.
  S8 Quantum  2538 chars, native Circ S-expression, 24 gates,
    13 qubits. Wire ids are RE-INDEXED +1: S6 C3,11 becomes
    (gate (id 1) (type CNOT) (controls 4) (targets 12)) — native
    Circ wire ids start at 1. Survives: the 24 CNOTs, re-indexed.
  S9 Linear  2538 chars, payload unchanged (linearCheck allocates
    it; no gate content is read).
  S10 Sealed  2616 chars, "seal:32ee2d7316da7db7...|payload:<S8>".
    Frozen wormSeal embeds the S10 seal; payload unchanged.
  S11 Governed  2616 chars, payload unchanged (governance votes
    on the sealed payload; no gate content is read).
  S12 Exported  6791 chars, LaTeX paper. Release word NOT-ACCEPTED
    (CITED, record §8: OmegaPaper.stageFlags hardcodes S1–S8 False;
    S12 cannot verify S1–S8 from the Governed payload alone).
    Paper circuit counts verified from Circ: 13 qubits, 24 gates.

WHICH INPUT BITS DETERMINE THE 24 OUTPUT GATES: NONE.
  The 24 gates are a deterministic function of (anchor=3,
  orbit=2047), which are deterministic functions of the S4 mask
  word 33554431, which is a FIXED pipeline constant (stageMask,
  OmegaPrimeMask.hs:298-299). No DemonHole input bit — not a gate
  type, not a wire id, not a theta, not the gate count — reaches
  S5 or S6. PROOF BY EXECUTION (probe §4): the pipeline was run
  on three different real DemonHole frames — N=1 (4 gates),
  N=2 (26 gates), N=4 (148 gates). S1 payloads differ, S4
  payloads differ (masked values are input-dependent), but the
  S5 and S6 payloads are BYTE-IDENTICAL across all three frames.
  Any input dependence would have shown as a difference; none did.
WHICH INPUT BITS DO NOT REACH THE OUTPUT: all of them — every
  one of the 952 integers. The input reaches the pipeline only as
  far as S4, and reaches the seals only as payload bytes hashed
  into S1–S4 (and, by chaining, into S5–S12 seals).

================================================================
ITEM 2 — VERDICT: (c) A DISTINCT DERIVED COMPUTATION
================================================================

VERDICT: (c) — a distinct derived computation. It is NOT (a)
semantics-preserving lowering, and it is not even (b) a restricted
projection of the input, because the S5–S12 output does not depend
on the input at all (see the three-frame proof above). The pipeline
computes a derived artifact whose tail (S5–S12) is a constant of
the pipeline's own fixed mask, while its head (S1–S4) is a
many-to-one aggregate of the input.

EVIDENCE AGAINST (a) — no semantics is preserved:
  * No step performs gate-by-gate lowering of the DemonHole
    circuit. encodeGateRaw flattens gates to integers; S3 folds
    950 integers into one word + one rational pair (class =
    e1 mod 96; payload = weighted sum mod 2^57) — a lossy,
    many-to-one collapse with no inverse. The DemonHole gates'
    unitaries are never evaluated, never simulated, never
    compared; no state vector, no measurement, no gate identity
    survives past S2.
  * The S6 program is built from (anchor, orbit) only, by an
    INTEGRATION-DEFINED mapping (NativeCompiler.boundaryToProgram),
    not from any Rust lowering of the input and not from the
    input's gates. The 24 CNOTs are MatMul lowerings of a
    12-tensor program invented from the lattice certificate,
    not lowerings of the 148 DemonHole gates (which include 36 H,
    36 T, 12 Rz and 4 SWAP — none of which appear in the output).
  * The output gate count (24) is 2×(1 + popcount(2047)) = 24,
    a function of the fixed orbit mask, not of the input's 148.
  * No equivalence proof exists or is claimed. None is fabricated
    here: there is no theorem, lemma, or check in this analysis
    stating the 24 CNOTs are equivalent to the 148-gate DemonHole
    circuit, in any semantics. They are not.

EVIDENCE AGAINST (b) — not even a projection:
  * A restricted projection would still be a function of the
    input, preserving some selected input property. The S5/S6
    payloads are byte-identical for N=1, N=2 and N=4 frames, so
    they preserve no input property at all — not the gate count,
    not any theta, not any wire. The projection, if any, is
    taken at S3/S4 (word + masked rationals) and then DISCARDED
    at the S4→S5 boundary (see ITEM 8).

WHAT IS PRESERVED (exactly, and no more):
  * Determinism: the same input gives the same 12 payloads and
    the same 12 chained seals (CITED: two clean runs bit-identical
    in the integration driver; re-confirmed by this probe's
    repeated runs inside one process).
  * The input artifact itself, byte-for-byte, in the provenance
    record below (payload file + SHA-256).
  * The integer list through S1 (value-identical mod-p here) and
    S2 (minus two trailing zeros).
  * The S3 exact rationals, recoverably: unmask(S4) == S3 (a,b)
    exactly (probe-verified). They are preserved INSIDE the sealed
    S4 payload, not in any downstream stage's input.
  * The seal chain: every stage payload is bound to its
    predecessor's seal (ITEM 3), so any tampering with any stage
    payload breaks the chain (CITED: failure injection 12/12,
    record §6).
  * The 24-gate output is a deterministic function of
    (anchor, orbit), which are deterministic functions of the
    fixed stageMask. That determinism — not any semantic
    equivalence — is what the pipeline establishes.

WHAT IS LOST (exactly):
  * All 148 individual gate identities after S2 (they survive
    only as the flat integer list through S2, then as aggregates).
  * Gate order beyond the S3 weighted sum; the 12 Rz thetas as
    thetas; the distinction between H/T/Rz/CNOT/SWAP after S3.
  * The S3 word's information beyond (class mod 96, payload
    mod 2^57) and the S3 rationals beyond what the masked S4
    payload retains.
  * The S4 masked resonance values as COMPUTED data: sealed in
    the S4 output but NOT consumed by S5 (information loss,
    ITEM 8). They survive only as sealed evidence, not as live
    pipeline data.
  * The S5 seed and lattice certificate as computed data: validated
    by S6's decoder but NOT carried into the PIRTM program (ITEM 8).
  * Any quantum semantics of the DemonHole circuit (unitaries,
    entanglement, measurement). The pipeline never claims them.
  * The paper release word: NOT-ACCEPTED (record §8) — the
    pipeline does not establish final acceptance.

================================================================
ITEM 3 — PROVENANCE AND BINDING RECORD
================================================================

INPUT ARTIFACT
  What: DemonHole N=4 frame, demonholeGates (1/2) 1 4, HISTORICAL
    plain-reversal unscramble (DemonHoleCirc.hs).
  Encoding: "D:952:<integers>", 2045 chars, 952 integers, 148 gates.
  SHA-256 of the exact payload bytes:
    5af99bd89f0714f615b107ce427769ef1fb6fe3a1b0ff467beb60cb37151ae2c
    (computed twice, independently: Haskell Sha256.sha256Hex on
    the payload string in the probe, and sha256sum on the dumped
    file payloads/input-raw.txt — identical).
  Source file: /home/hatch/tmp/pr5/pueir/native/circuit/DemonHoleCirc.hs
    (PUEIR native Circ, read-only; the repo's pueir/native/circuit/
    on main 8b4eada0 holds the same module — the pipeline was built
    against the /home/hatch/tmp/pr5 copy per verify.sh include paths).

BINDING RULE (OmegaSeal.sealStage, omega-acceptance/OmegaSeal.hs):
  h_i = SHA256( encode(i, h_{i-1}, A_i, E_i, C_i, W_i) ), where
  encode is the canonical LENGTH-PREFIXED framing
  <decimal length>:<bytes> per field, in the fixed order
  (stage id, previous seal, artifact payload, evidence string,
  policy version, world digest). Genesis prev for S1 is
  sha256Hex [] (the SHA-256 of the empty encoding). Policy C_i = 1
  for all stages. World digest W_i =
  c3e78ce0205adc2dbdcf715d16d8c0d60ace6232035403c14fea9636d5607834
  (SHA-256 of the saved Poplog world image poplog/world/world.img).
  No timestamp is hashed. Evidence strings E_i are
  NativeCompiler.stageEvidenceStrings:
    S1 fieldStage:PASS, S2 polyStage:PASS, S3 resonanceStage:PASS,
    S4 primeMask:PASS, S5 boundaryLattice:certificate-verified,
    S6 pirtmCompile:PASS, S7 bddEquivalence:PASS,
    S8 quantumStage:PASS, S9 linearCheck:PASS, S10 linearCheck:PASS,
    S11 agentGovernance:PASS, S12 paperExport:PASS.
  Each derived artifact's seal chains to the previous stage's seal
  (genesis prev for S1). A derived artifact is bound to its source
  by this chain: changing any stage payload changes its seal and
  every later seal.

DERIVED ARTIFACTS (payload files under analysis/payloads/;
payload SHA-256 = sha256sum of the exact payload bytes;
chained seal = buildSealChain hash for that stage, VERIFIED BY
RECOMPUTATION in the probe: verifyChain == True AND every hash
matches record §5 exactly):

  Stage  Payload file              Payload SHA-256 (first 16…)   Chained seal (full, verified)
  S1  s1-Field.txt     (2045 ch)  cb71257e837e3e0f…  20c94d29470a8225e9cb93d06d8aa1f32b2ab895565c1de7e73ffead5658bb83
  S2  s2-Polynomial.txt (2041 ch) 5ee420b339c5fb3ef…  cd68e5527626e4967ac9a48dff18fb578124e8e087de8043f788f6c5093233ab
  S3  s3-Resonance.txt  (455 ch)  a00be2507d6499c6…  988063e1cecb663a313315cee133996e105d82c4f05ad299f167eaad0dbf39e3
  S4  s4-PrimeMask.txt  (486 ch)  991e147ec9b5a1df…  5e6eb9ba147512b09e0d0c448544e737da227f8644e9eadebad0df4ce418836c
  S5  s5-Boundary.txt   (104 ch)  811979dfa267f0c5…  45a8106d6465c9b7153ecab3ccb01f61e06f97d52b610a9bc2f131a39a485be8
  S6  s6-PIRTM.txt      (145 ch)  635bbb95e40990c7…  36702c1554938fd16f1badffa00a2b0c6161afcb2c7f31734ca56bd8656d098c
  S7  s7-BDD.txt       (1803 ch)  acc0d0abfda58021…  0726337054e1e82aecbdf9597ae082ed99a02429d0c2415f194096199a45d725
  S8  s8-Quantum.txt   (2538 ch)  10c0d93e54de0e75…  a7848d791ea9dd9138c4c31960c64d1d6546d0567ffc113bfbcc38e03a7ffe6f
  S9  s9-Linear.txt    (2538 ch)  10c0d93e54de0e75…  282b76a74551383449a39af4dc95a555909aba6752cde9a41b03b1c794062fa2
  S10 s10-Sealed.txt   (2616 ch)  4a66cf0dde17fd0b…  562f707fee2b5d602946cd6b8ab21059244a0c1124c1b012d044582116a74a2f
  S11 s11-Governed.txt (2616 ch)  4a66cf0dde17fd0b…  cf90b59814a5c8244fc9a4431ebfc64723fe74909e3775a1be8ee9b165498eb0
  S12 s12-Exported.txt (6791 ch)  f999d351ce39d24b…  9aef4df90a1fe00416cd02ea9fccdf86986e5b8e523c9d1184c753f08a661f9c
  (Full payload SHA-256 values are in analysis/payload-hashes.txt.
  S9 payload == S8 payload (linearCheck is pass-through);
  S11 payload == S10 payload (governance is pass-through).)

PER-STAGE OWN SEALS (genesis prev, stage modules' own seal
functions — VERIFIED BY RECOMPUTATION in the probe, matching
record §5 exactly):
  S4  primeMaskSeal:  7f44bcabd44a3d236ae9faa16122c6acb410af4858ca2f0eca7596ec356706bd
  S5  boundarySeal:   138071dde846bc8f417aa09b2a6f89ee2dcd2e37ebad5d246231136e3a7d2053
  S6  pirtmSeal:      756b97a9de88bbb6a6aa8cd249c95f32348af4e07f46f7c99286a333176e5bea
  S8  quantumSeal:    cbb0f7b73a7159a8d358caf8abd548e259d0f47d31d82554861cf571154f4d9e
  S10 embedded seal (frozen wormSeal, genesis prev, inside the
      Sealed payload): 32ee2d7316da7db7db74928cdcf4389ff97aadaeaa55971bd397e68c5fbba616
      (prefix verified by the probe; full value CITED from record §5).
  S12 paper seal (frozen OmegaPaper, prev == S10 hash):
      20ca4ce2c66d5129e2f921fbb5026092fba2bce7c0d4ee5e17044b3e7bcc2f2c
      (CITED from record §5 — NOT re-verified by recomputation in
      this probe; see "Could not verify".)
  S1/S2/S3/S7/S9/S11 have no separate own-seal functions in the
  record; they are bound only by the chained seals above.

================================================================
ITEM 8 — DATA CONTRACTS BY EXECUTION (S4→S5 AND S5→S6)
================================================================
Method: the probe called the real decoders/adapters
(maskDecode, adaptPrimeMask, unmaskResonance,
decodeBoundaryPayload, boundaryToProgram, adaptBoundary) on the
actual N=4 pipeline payloads, plus tamper tests (a tampered field
must be rejected by the decoder) and the three-frame test (§ITEM 1).
No silent drops: every dropped field is named below with its seal
as retained evidence, or flagged as lost.

--- CONTRACT S4 → S5 ---
Source stage output (S4, 486 chars):
  PM:33554431:2,3,5,7,11,13,17,19,23,29,31,37,41,43,47,53,59,61,67,71,73,79,83,89,97:<maNum>/1:<mbNum>/1
  where maNum = 5929119244385599893239167812149507896711684595006548558771127567424280497822230411126202952710862971671489302729388738651020570531044047025977264648847501042185472337864761938384251321107506936590426
        mbNum = 3664397216381394887546411142858631349385514228185171326637050046648722253921006831145613414251737286159650888926757266401788920231768146046168891612668600295166035542533794339114943599821580925729501
  (maNum/mbNum are the S3 numerators XOR 33554431; denominators 1,1.)
Target stage input contract (S5): "primemask:<decimal u64>"
  (OmegaBoundary.decodePrimeMaskPayload). Adapter:
  NativeCompiler.adaptPrimeMask (validates with S4's own
  maskDecode, emits "primemask:<maskBits>").

  Field               Value          Disposition
  ─────────────────   ─────────────   ─────────────────────────────────────────
  maskBits            33554431       CONSUMED — the sole S5 input.
                                     adaptPrimeMask emits
                                     "primemask:33554431" (probe-verified).
                                     It is a pipeline constant
                                     (stageMask), not input-derived.
  primeCSV            2,3,…,97       DROPPED — REDUNDANT, retained as evidence.
    (25 primes <100)                 maskDecode REJECTS a payload whose
                                     CSV does not match the mask bits
                                     (probe tamper test: CSV replaced
                                     with "2,3,5" → maskDecode == Nothing).
                                     The CSV is a pure function of
                                     maskBits, so no information is
                                     lost; it is retained in the S4
                                     payload + S4 chain seal
                                     5e6eb9ba… + S4 own seal 7f44bcab….
  maNum / maDen       (see above)    DROPPED — NOT CONSUMED, retained as
    (masked a)                       evidence only. S5 never sees these
                                     values. They are NOT lost as data:
                                     unmaskResonance(S4) recovers the
                                     S3 rationals (a,b) EXACTLY
                                     (probe-verified against resDecode
                                     of the S3 payload). Retained in
                                     the S4 payload + S4 chain seal
                                     5e6eb9ba… + S4 own seal 7f44bcab….
                                     LOST to downstream computation:
                                     no stage after S4 can use them
                                     except by reading the sealed S4
                                     payload out-of-band.
  mbNum / mbDen       (see above)    DROPPED — same as maNum/maDen.
    (masked b)

  Contract verdict S4→S5: S5 consumes exactly 1 of 4 S4 fields
  (maskBits). The other 3 are dropped from the live pipeline; 2 of
  them (the masked resonance values) are retained as sealed evidence
  and are exactly recoverable by unmasking; 1 (primeCSV) is redundant.
  The information loss is REAL and is the cut point where the input
  stops reaching the output (three-frame proof, ITEM 1).

--- CONTRACT S5 → S6 ---
Source stage output (S5, 104 chars):
  boundary:v1|seed=31,255|anchor=3|orbit=2047|total=12288|
  orbits=[2048,2048,2048,2048,2048,2048]|free=true
Target stage input contract (S6): PIRTM tensor program
  "PIRTMv1|n=<num_tensors>|<ops>" (OmegaPirtm.decodeBoundary).
  Adapter: NativeCompiler.adaptBoundary (validates with S5's own
  decodeBoundaryPayload, emits encodeBoundary(boundaryToProgram bp)).
  Program produced (probe-verified):
  PIRTMv1|n=12|MUL 3 4 11;MUL 0 1 11;MUL 1 2 11;MUL 2 3 11;
  MUL 3 4 11;MUL 4 5 11;MUL 5 6 11;MUL 6 7 11;MUL 7 8 11;
  MUL 8 9 11;MUL 9 10 11;MUL 10 0 11
  (12 MatMul ops; each lowers to 2 CNOTs → 24 gates.)

  Field               Value          Disposition
  ─────────────────   ─────────────   ─────────────────────────────────────────
  anchor              3              CONSUMED — base op
                                     MatMul 3 ((3+1) mod 6) 11
                                     = MatMul 3 4 11 (probe-verified).
  orbitMask           2047           CONSUMED — one MatMul
                                     i ((i+1) mod 11) 11 per set bit,
                                     i = 0..10 (all 11 bits set;
                                     popcount 2047 == 11,
                                     probe-verified). Bit-op list
                                     == expected list exactly.
  seed                (31,255)       VALIDATED, NOT CARRIED — retained
                                     as evidence. decodeBoundaryPayload
                                     re-verifies urefApply(anchor,
                                     orbit) == seed and rejects any
                                     mismatch; the seed itself is not
                                     an input to boundaryToProgram.
                                     Retained in the S5 payload + S5
                                     chain seal 45a8106d… + S5 own
                                     seal 138071dd….
  certificate.total   12288          VALIDATED, NOT CARRIED — retained
                                     as evidence. decodeBoundaryPayload
                                     recomputes the lattice certificate
                                     and rejects a mismatch (probe
                                     tamper test: total=12287 →
                                     decode == Left). Retained in the
                                     S5 payload + S5 seals.
  certificate.orbits  [2048×6]      VALIDATED, NOT CARRIED — retained
                                     as evidence (same as total).
  certificate.free    true           VALIDATED, NOT CARRIED — retained
                                     as evidence (same as total).
  (program constant)  n = 12 tensors NOT FROM S5 — a constant of
                                     boundaryToProgram (PirtnProgram 12 …).
                                     All ops are MatMul by construction
                                     (integration-defined, so S7 can
                                     lower them to CNOTs only).

  Contract verdict S5→S6: S6 consumes exactly 2 of 6 S5 fields
  (anchor, orbitMask). The seed and the 3 certificate fields are
  validated by the decoder but not carried into the program; they
  are retained as sealed evidence (S5 payload + S5 chain seal
  45a8106d… + S5 own seal 138071dd…), not as live data.
  The mapping itself (base op + one MatMul per set orbit bit) is
  INTEGRATION-DEFINED (NativeCompiler.boundaryToProgram), not Rust:
  (anchor, mask) determines the seed (urefApply mask anchor ==
  seed), so encoding (anchor, mask) encodes the orbit path — but
  it does not encode the seed or the certificate.

--- ADJACENT CONTRACTS (read + executed, for the trace) ---
  S3→S4 (adaptResonance): validates the full S3 encoding with
    resDecode (word + approx checked against the exact value),
    emits the short "R:<a>/<b>". The exact (a,b) is preserved;
    the word and approx are validated, then dropped from the S4
    payload (retained in the S3 payload + S3 chain seal 988063e1…).
  S6→S7: the gate sequence is consumed wholesale (24 CNOTs → 24
    BDD nodes). No field is dropped.
  S7→S8: the BDD list is consumed wholesale; wire ids are
    re-indexed +1 (0-based tensor ids → 1-based Circ wires).
  S9/S10/S11: pass-through for payload content (S9 allocates,
    S10 seals, S11 votes); no gate content is read.

================================================================
ITEM 10 — QUIPPER MIGRATION, SIMD EXECUTION, WHOLE-STACK RECURSION
================================================================

--- 10a. EXTERNAL QUIPPER DEPENDENCIES: re-confirmed, unchanged ---
  Method: read-only grep over the main-8b4eada0 clone at
  omega-native-compiler/main-8b4eada0/ (text inspection only; NO
  git or package-manager commands were run inside it, per the
  task constraint). Counting rule (as in record §7): an import
  line counts as EXTERNAL when it names the external Quipper
  package — bare `import Quipper` (incl. `hiding` variants) or
  `import Quipper.Libraries.*` — i.e. imports that do NOT resolve
  to a repo-local module. Repo-local Quipper modules
  (src/Quipper/*.hs, pueir/native/circuit/Quipper/*.hs) and their
  imports (Quipper.Circuit, Quipper.Gates, Quipper.Turing,
  Quipper.SYK.*) are NOT counted; vendor/quipper-utils internal
  imports are NOT counted (they are inside the vendored copy).
  Result — 12 external import lines across 10 modules, identical
  to record §7:
    src/AhmadsPlumbline/DemonHole.hs:22  import Quipper
    src/AhmadsPlumbline/DemonHole.hs:23  import Quipper.Libraries.Matrix
    src/AhmadsPlumbline/DemonHole.hs:24  import Quipper.Libraries.Arith
    src/Quipper/CNOTEntangle.hs:19       import Quipper hiding (cnot)
    src/Quipper/DemonCycle.hs:19         import Quipper
    src/Quipper/GameOfLifeCirc.hs:22     import Quipper
    src/Quipper/SYK/Hamiltonian.hs:19    import Quipper
    src/Quipper/SYK/Majorana.hs:22       import Quipper
    src/Quipper/SYK/Scrambling.hs:19     import Quipper
    src/Quipper/SYK/ThermofieldDouble.hs:19  import Quipper
    src/Quipper/SYK/TimeEvolution.hs:19  import Quipper
    src/Quipper/SYK/WormholeCoupling.hs:19   import Quipper
  EXTERNAL_QUIPPER_DEPENDENCIES = 12 (unchanged). Repo imports
  discharged by this work: 0. Cross-checks (same grep run):
    * No repo code outside vendor/ imports Quipper.Utils (0 lines).
    * ahmads-plumbline.cabal still lists quipper and
      quipper-language in build-depends (lines 27–28).
    * cabal.project still lists vendor/quipper-utils (line 2)
      and the QuickCheck ==2.14.2 pin (line 8).
  Consumer status (CITED from record §7, not re-run): DemonHole
  WIRED (drives this pipeline), CNOTEntangle PARTIALLY WIRED,
  the other 8 OUTSTANDING. The compiler-replacement worktree
  (main chat's work) is untouched by this analysis.

--- 10b. SIMD EXECUTION: NOT_RUN (unchanged) ---
  What would be needed to run it (not claimed, not done):
  an actual SIMD execution path — vector instructions executed
  and measured on a SIMD-capable target — or execution of the
  Rust batch paths. Neither exists here: GHC 8.10.7 does not
  auto-vectorize this Integer arithmetic; the Rust "SIMD" batch
  paths are scalar u128 arithmetic in pairs (S1 evidence D2:
  batch_mul_sse2 processes 2 elements at a time, batch_mul_avx2
  4 at a time, both plain (u128*u128) % p, no SSE2/AVX2
  intrinsics); and no cargo/rustc is installed, so Rust was NOT
  RUN. S1 reports scalar field-arithmetic correctness only
  (driver 82/82, CITED). No SIMD performance is claimed.

--- 10c. WHOLE-STACK RECURSION ACCOUNTING (re-run read-only) ---
  Direct-recursion audit — frozen omega-audit-direct.awk, re-run
  by this worker over the integration module + all stage modules
  (audit-direct.log). Result, per module (directly-recursive
  top-level functions only):
    NativeCompiler.hs:        0 (all top-level functions non-recursive)
    NativeCompilerDriver.hs:  0 (countSub rewritten non-recursively)
    OmegaField.hs (S1):       1 — powGo (line 189, binary square-and-multiply)
    OmegaPoly.hs (S2):        0
    OmegaResonance.hs (S3):   0
    OmegaPrimeMask.hs (S4):   0
    OmegaBoundary.hs (S5):    0
    OmegaPirtm.hs (S6):       0
    OmegaQuantum.hs (S8):     6 — tokenizeBdd (338), parseBddNode
                              (360, 373), parseBddItems (389),
                              nodeVars (488), bddNodeCount (493),
                              pow2 (686) — the BDD parser.
    OmegaPaper.hs (S12):      0
  Matches record §10 exactly.
  Call graph — frozen omega-callgraph2.awk + tsort over
  NativeCompiler.hs, re-run (callgraph-nativecompiler.txt):
  12 edges; tsort exit 0, no cycle. Re-ran with the awk output's
  leading-dot artifact stripped (see FSM note below): still
  tsort exit 0, no cycle (tsort-nc-clean.txt).
  Transitive verdict: TRANSITIVE_CALL_GRAPH_ACYCLIC = NO
  (unchanged). The transitive closure contains directly-recursive
  functions (each a self-loop = a cycle): S1 powGo; S8 parser
  functions above; Sha256.chunksOf and the schedule go (via
  sha256Hex); LinearObject lookupRecord/replaceRecord/removeRecord;
  Governance.lookupAgent (via registerAgent/castVote); base-library
  combinators (map/foldl'/foldr/words/intercalate/tails/reads/show)
  whose library definitions are recursive. The frozen Omega modules
  themselves had 0 direct recursion and 0 mutual components (84-node
  call graph, no cycle) — CITED from record §10; that result is
  about the frozen modules only, not the transitive closure.
  OUTSTANDING (not run, same as record §10): a full mechanical
  tsort over the entire transitive closure. This worker did NOT
  run it either. The NO verdict follows from the direct-recursion
  findings (a self-recursive function is a cycle), not from a
  completed whole-stack tsort.

--- 10d. ARCHITECTURAL BOUNDARY — PANIC-MODE FSM IS NOT IN THE Ω DAG ---
  Ruling (Ahmad, 2026-12-30 22:04 PST): the panic-mode FSM's
  step/drain mutual recursion belongs in the persistent world
  controller, OUTSIDE the nonrecursive Ω compiler DAG. The Lisp
  world can undergo repeated recovery cycles; each individual
  compiler transaction must still satisfy its acyclic stage
  contract. Ω determines whether computation is lawful; the
  Plumbline FSM determines whether the world is stable enough to
  continue computing.
  Source facts (read directly from the file, then confirmed
  mechanically — see below):
    ~/workspace/ahmads-plumbline-panic-pr6/panic-mode-fsm/StateMachine.hs
      line 181: drain m = foldl step (m { machineBuffer = [] }) (machineBuffer m)
                  — drain invokes step through a fold.
      line 201: then drain m'
                  — step calls drain (inside step, on (RECOVERY, SYNC)).
      line 206: runEvents = foldl step
                  — runEvents invokes step through a fold.
    So step → drain → step is a genuine 2-cycle (mutual recursion),
    even though normal buffer replay is constrained (the buffer
    holds no SYNC, so a drain cannot re-enter itself).
  Mechanical confirmation — SEPARATE audit, world-controller only
  (fsm-boundary-audit.log, callgraph-fsm.txt; kept in separate
  files from the Ω audit; NOT merged into any Ω accounting):
    * Direct audit (omega-audit-direct.awk) on StateMachine.hs:
      neither step nor drain is DIRECTLY (self-) recursive —
      nextState, drain, step, runEvents all non-recursive. The
      recursion is MUTUAL, not self-recursion, so the direct
      audit correctly reports 0 for both.
    * Call-graph extraction (omega-callgraph2.awk) on
      StateMachine.hs: 16 edges, including
        drain -> step
        step -> drain
        runEvents -> step
      (plus step -> nextState/definedTransition/bufferLog/
      transitionLog).
    * tsort on the cleaned FSM graph (leading-dot artifact
      stripped): exit 1, "input contains a loop: drain, step".
      The 2-cycle is mechanically confirmed.
  Tsort artifact note (matters for reading the Ω result too):
  the frozen omega-callgraph2.awk prefixes some caller names
  with "." (e.g. ".drain -> step"), which splits one function
  into two tsort nodes (".step" vs "step") and MASKS a cycle in
  a naive tsort — the raw FSM tsort exited 0 for that reason.
  After stripping the leading dots, the FSM tsort fails with the
  loop above, while the Ω NativeCompiler tsort still exits 0.
  Both results are reported with this caveat stated.
  BOUNDARY ENFORCED in this analysis:
    * No FSM function (step, drain, runEvents, nextState) appears
      in the Ω direct-recursion audit, the Ω call graph, or the Ω
      transitive-closure accounting above.
    * No shared driver and no combined recursion audit was built
      or run. The FSM audit ran on StateMachine.hs alone, with its
      own names file (names-fsm.txt), and its outputs are separate
      files. Nothing in the FSM audit feeds the Ω verdicts.
    * The Ω DAG's acyclicity claim covers the compiler stages
      only (S1–S12 + integration module). The FSM's step/drain
      cycle is NOT counted for or against Ω acceptance, and it is
      NOT smuggled into the Ω accounting.
    * The FSM was not changed and no Liquid refinements were added
      for it (that is separate pre-merge work for PR #6 in the main
      chat, not this closure). PR #6 is draft, head 0a4a7de1
      (CITED from MEMORY.md, updated 2026-12-30 22:04 PST).

================================================================
ACCEPTANCE ACCOUNTING (from this analysis; unchanged from record §12)
================================================================
  OMEGA_CORE_THEOREM=SAFE (CITED, record §9 — not re-run here)
  OMEGA_RELEASE_THEOREM=SAFE (CITED, record §9 — not re-run here)
  NATIVE_STAGES_EXECUTED=S1,S2,S3,S4,S5,S6,S7,S8,S9,S10,S11,S12
  END_TO_END_COMPILER_EXIT=0 (re-run by this probe: 6/6 sections PASS)
  EXTERNAL_QUIPPER_DEPENDENCIES=12 (re-grepped, unchanged)
  TRANSITIVE_CALL_GRAPH_ACYCLIC=NO (re-audited, unchanged)
  HISTORICAL_DEBT=156 (unchanged)
  INDEPENDENT_AUTHORITY_VERIFIED=NO (unchanged)
  ACCEPTANCE_STATUS=DEADLOCK (unchanged)
  DUPLICATE_KERNELS=0 (unchanged)
  NEW_APPLICATION_DEPENDENCIES=0 (unchanged)
  UNAUTHORIZED_SOURCE_SUBSTITUTIONS=0 (unchanged)
  CUMULATIVE_PROTOCOL_VIOLATIONS=6 (unchanged; this work added 0 —
    no Python anywhere in this analysis)

================================================================
WHAT THIS ANALYSIS COULD NOT VERIFY (stated plainly)
================================================================
  * The S12 paper seal 20ca4ce2… and S10-SEAL 1ea83d36… (record §5)
    were NOT re-verified by recomputation in this probe; they are
    CITED from the record. (The integration driver's sectionSeals
    does verifyPaper; this worker ran its own probe instead of
    re-running the integration driver, to avoid writing into the
    omega-native-compiler workspace. The chained S12 seal
    9aef4df9… WAS verified by recomputation here.)
  * The whole-stack transitive call-graph tsort is OUTSTANDING as
    a mechanical check (same as record §10); the NO verdict rests
    on the direct-recursion findings.
  * Rust was NOT RUN (no cargo/rustc); all differential claims
    rest on Rust source/test vectors, as in the record.
  * S3 Liquid ERROR (Rational-sort limitation) and S4 Liquid
    UNSAFE (imported Sha256.hs constraints only) were CITED from
    the record, not re-run; Liquid re-verification was not in
    this worker's items.
  * SIMD execution NOT_RUN (see §10b); no SIMD claim is made.
  * The frozen omega-acceptance verify.sh and the integration
    verify.sh were NOT re-run by this worker (they write build
    outputs into those workspaces). The pipeline + seals were
    re-run independently from the analysis workspace instead.
  * Geometry obligations (b(r), Phi(r), throat, embedding),
    Bell/concurrence/Clifford+T formal discharge, and CNOT
    entanglement preservation remain outstanding (CITED, record §14);
    this analysis does not touch them.
  * The S3→S4 word/approx drop and the S6→S7/S7→S8 handoffs were
    verified by reading the code and by the probe's end-to-end run;
    no separate per-adapter tamper test was run for S3→S4 (the
    resDecode validation path was exercised via the unmask check).

================================================================
EVIDENCE FILES (all under omega-alignment-closure/analysis/)
================================================================
  OMEGA-ALIGNMENT-CLOSURE-ANALYSIS-2026-12-30.md (this file)
  AnalysisProbe.hs — the read-only probe (base-only Haskell)
  analysis-probe.log — probe output, 6/6 sections PASS, exit 0
  payloads/input-raw.txt — the DemonHole N=4 Raw artifact (2045 ch)
  payloads/s1-Field.txt … payloads/s12-Exported.txt — all 12 stage payloads
  payload-hashes.txt — SHA-256 of every payload file
  audit-direct.log — frozen direct-recursion audit, re-run (10 files)
  callgraph-nativecompiler.txt — Ω call graph, 12 edges
  tsort-nativecompiler.txt / tsort-nc-clean.txt — Ω tsort, exit 0
  names-nativecompiler.txt — names file for the Ω call-graph run
  fsm-boundary-audit.log — SEPARATE FSM audit (world-controller only)
  callgraph-fsm.txt / callgraph-fsm-clean.txt — FSM call graph, 16 edges
  tsort-fsm-clean.txt / tsort-fsm-clean.err — FSM tsort, exit 1, loop drain/step
  names-fsm.txt — names file for the FSM call-graph run
  build/ — probe build outputs (.hi/.o/binary; no source dir was written)
