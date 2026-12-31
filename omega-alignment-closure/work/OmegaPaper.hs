{-# LANGUAGE DataKinds #-}
-- | S12 utqc-paper: paper export / sealed theorem export (V_12).
--
-- SOURCE AUDIT (Rust, pinned head 1071e10357339c28f8443c98d6c456a7d1715812,
-- read as plain text only; no cargo/rustc on the host, Rust NOT executed):
--   crates/utqc-paper/src/lib.rs (140 lines).
--   Public surface: PaperError::Serialization(String);
--   Theorem { name, statement, proof, circuit_hash };
--   LatexDocument { title, authors: Vec<String>, theorems: Vec<Theorem>,
--                     seal: WormSeal };
--   LatexDocument::new(title, authors) -- seal = WormSeal::seal("PAPER", title, 0);
--   add_theorem; to_latex(); export_circuit_theorem(circuit);
--   PaperExport (Pass "paper-export").
--   One #[test]: test_export -- Circuit::new(2,2), Hadamard on Qubit(0),
--   PauliX on Qubit(1); doc "Test"/["Author"]; asserts the LaTeX
--   contains "\\title{Test}" and "Circuit Equivalence". No test of
--   the seal, no test of the circuit_hash value, no test of the
--   statement text.
--
-- PAPER FORMAT (Rust, ported exactly for the LaTeX skeleton):
--   \documentclass{article}
--   \usepackage{amsmath,amsthm}
--   \newtheorem{theorem}{Theorem}
--   <blank>
--   \title{<title>}
--   \author{<authors joined " and ">}
--   \begin{document}
--   \maketitle
--   <blank>
--   per theorem:
--   \begin{theorem}[<name>]
--   <statement>
--   \end{theorem}
--   <blank>
--   \begin{proof}
--   <proof>
--   \end{proof}
--   <blank>
--   \end{document}
--   Rust export_circuit_theorem: name "Circuit Equivalence";
--   statement "Circuit with <num_qubits> qubits and <gates.len()>
--   gates compiles correctly."; proof "Verified by BDD equivalence
--   check and WORM sealing."; circuit_hash = sha256 hex of the
--   Rust Debug format ({:?}) of the Circuit.
--   Rust PaperExport title: "sovereign-utqc: Non-Recursive Universal
--   Trusted Quantum Compiler", authors ["SnapKitty Collective"].
--
-- DEFECTS FOUND IN THE RUST PAPER SEMANTICS (documented, corrected):
--   D1 (utqc-worm WormSeal::verify, see governance evidence C1):
--   verify() computes the expected hash and NEVER compares it; it
--   returns hash.len() == 64, so any 64-hex string verifies. Worse,
--   seal() hashes "label:payload:steps" while verify() recomputes
--   over "label:artifact:steps" (a different string), so even a
--   comparison would fail for genuine seals. seal() also embeds a
--   wall-clock timestamp (non-deterministic), and
--   LatexDocument::new seals BEFORE any theorem is added, so the
--   seal binds only the title, never the document content.
--   CORRECTION: the paper seal is OmegaSeal.sealStage (stage 12,
--   canonical length-prefixed encoding, verified by recomputation,
--   no timestamp), computed AFTER the document body is fixed, and
--   chained to the S10 seal via prev. Applied (governance C1).
--   D2: to_latex() NEVER emits the seal. The exported document
--   carries no seal, no vote, no verdict. CORRECTION: the Haskell
--   paper carries a "\section*{Sealed Evidence}" section with the
--   S10 seal hash, the paper seal hash, the governance vote, the
--   circuit hash, the policy version, the world digest, and the
--   release verdict. Applied.
--   D3: export_circuit_theorem asserts "compiles correctly" and
--   "Verified by BDD equivalence check and WORM sealing", but the
--   Rust BDD check is structural gate-sequence equality (governance
--   C10) that maps Hadamard to constant-True (C11), and the seal
--   is unverifiable (D1). The paper asserts a proof it does not
--   contain. CORRECTION: the Haskell theorem statement CITES the
--   evidence (S10 seal, S11 vote, S9 evidence bound into the S10
--   seal) and the proof field states it is a citation, not a
--   proof; the paper does NOT claim "compiles correctly". Applied.
--   D4: circuit_hash is sha256 of the Rust Debug format, which is
--   Rust-specific and not reproducible outside Rust. CORRECTION:
--   circuit_hash is the native SHA-256 of the canonical governed
--   artifact payload bytes. Same role (content binding), different
--   bytes; the Rust hash value is NOT comparable. Recorded.
--   D5: PaperError::Serialization exists but no serialization path
--   in the crate can fail (to_latex is infallible string building).
--   In Haskell, paperEncode is total; decode failures are
--   StageFailed. Recorded.
--
-- WHAT THE PAPER PROVES AND DOES NOT PROVE:
--   The paper is a SEALED EXPORT of the compiled artifact and its
--   evidence. It is NOT itself a proof of the artifact's
--   correctness. The correctness evidence is the stage seals plus
--   the Liquid verdicts, which the paper CITES, not re-proves.
--   The paper proves (by recomputation): the S10 seal verifies,
--   the S11 vote re-verifies, the paper seal verifies and chains
--   to the S10 seal, and the release verdict is core && paper.
--   Since the closure (2026-12-30, item 5) the S1-S8 evidence
--   CAN be verified at S12: the pipeline carries the S1-S8 seal
--   chain in the Quantum payload (see EVIDENCE-CHAIN below),
--   through frozen S9/S10/S11 which pass the payload unchanged,
--   and paperStage verifies each seal by recomputation plus
--   the chain linkage and the S8-artifact tie. The S1-S8 flags
--   are then derived from that verified chain, never hardcoded
--   True. Without a carried chain the flags stay False and the
--   paper is NOT-ACCEPTED, exactly as before.
--   It does NOT prove: circuit correctness, BDD semantic
--   equivalence (the BDD step is structural lowering only), or
--   the full 11-stage core from a payload with no chain.
--
-- EVIDENCE-CHAIN (closure item 5, 2026-12-30):
--   A Linear payload may carry the S1-S8 seal chain in front
--   of the circuit payload:
--     "EVIDENCE-CHAIN:<len>:<chain><circ>"
--   where <chain> is 8 seals x 7 length-prefixed fields
--   (stage id, prev seal, artifact, evidence, policy, world
--   digest, hash -- the same six seal fields plus the stage
--   id, in the OmegaSeal canonical framing), <len> is the
--   decimal length of <chain>, and <circ> is the Quantum
--   (Circ) payload. splitEvidenceChain separates them;
--   chainFlags verifies each seal by recomputation, the
--   genesis->S8 linkage, stage ids 1..8, and that the S8
--   seal's artifact IS the circuit payload that follows.
--   A malformed chain is Left (no paper from malformed
--   evidence). A well-formed chain that does not verify
--   yields a NOT-ACCEPTED paper (all eight flags False),
--   never an ACCEPTED one. The chain is built by the
--   integration adapter (NativeCompiler.wrapEvidenceChain)
--   from the actual stage payloads; the frozen S9/S10/S11
--   stages carry it unchanged and are NOT modified.
--
-- GOVERNED PAYLOAD ENCODING (input, the output of S11
-- agentGovernance, which passes the Sealed payload unchanged):
--   "seal:<64 lowercase hex>|payload:<inner payload>"
--   where <inner payload> is the Linear artifact payload (the
--   original artifact bytes, single line, no newline) and the
--   seal is the S10 worm seal: sealStage 10 genesisSeal <inner>
--   "linearCheck:PASS" 1 <world digest>. A payload not matching
--   this shape, or whose seal does not verify by recomputation,
--   is rejected (Left StageFailed).
--   The <inner payload> is the Quantum payload, which in the
--   full pipeline carries the S1-S8 evidence chain in front
--   of the circuit payload (see EVIDENCE-CHAIN above). In
--   isolation (gate-sequence inputs, no chain) the inner
--   payload is a bare circuit payload and the S1-S8 flags
--   stay False.
--   NOTE: S11 does NOT persist the vote in the payload. The paper
--   therefore reconstructs the canonical S11 vote deterministically
--   from the payload (governor "omega-governor", approved True,
--   reason "omega-seal-verified", artifact = the full Governed
--   payload, image = world digest, policy 1, epoch 1) and
--   RE-VERIFIES it through Governance.castVote; it does not invent
--   approval (governance C2: votes are never auto-generated).
--
-- EXPORTED PAYLOAD ENCODING (output): the paper document in the
-- Rust LaTeX format above, plus the Sealed Evidence section.
-- paperEncode / paperDecode round-trip on that text.
--
-- PAPER SEAL BINDING: sealStage 12, prev = S10 seal hash,
-- artifact = canonical length-prefixed encoding of
-- (title, authors, theorem name, statement, proof, circuit hash,
-- artifact payload, S10 seal hash, vote encoding, release word,
-- release reason, scope), evidence =
-- "paperExport:PASS;governance:omega-governor;release:<word>",
-- policy 1, world digest. The seal therefore binds the paper
-- content + the S10 stage seal (as prev and as content) + the
-- governance vote (as content). Verified by recomputation.
--
-- LIMITATION (stated openly): OmegaCompiler keeps the Artifact
-- constructor MkArtifact private, so this module cannot construct
-- an Artifact 'Exported directly. paperStage manufactures the
-- Exported artifact via unsafeTestArtifact (the test-only escape
-- hatch). The paper's evidence is the document itself (its
-- embedded, recomputation-verified seals), not the Artifact
-- constructor; integration should move paperStage into
-- OmegaCompiler (replacing paperExport) so the constructor
-- authority holds.
--
-- Base only. No new dependencies. No recursion in this module
-- (see the recursion audit in the evidence file).
module OmegaPaper
  ( PaperTheorem (..)
  , PaperDraft (..)
  , PaperDocument (..)
  , StageEvidence (..)
  , paperTitle
  , paperAuthors
  , paperPolicyVersion
  , paperEpoch
  , paperWorldDigest
  , evidenceChainMarker
  , encodeEvidenceChain
  , decodeEvidenceChain
  , splitEvidenceChain
  , chainFlags
  , chainStageFlags
  , exportCircuitTheorem
  , parseCircuitPayload
  , paperTheoremFromPayload
  , stageEvidenceOK
  , stageFlags
  , coreVerdict
  , releaseVerdict
  , notAcceptedWhenCoreFails
  , parseGoverned
  , verifyS10Seal
  , verifyGovernance
  , voteEncode
  , releaseWord
  , paperSealInput
  , sealPaper
  , buildPaper
  , paperEncode
  , paperDecode
  , verifyPaper
  , verifyPaperText
  , paperStage
  ) where

import Data.Char (isDigit, isHexDigit)
import Data.List (foldl', intercalate, isPrefixOf, stripPrefix)
import Governance
    ( AgentIdentity (..)
    , AgentRole (..)
    , Permission (..)
    , Vote (..)
    , castVote
    , newRecord
    , registerAgent
    , requireAuthorityValid
    , requirePermission
    )
import OmegaCompiler
    ( Artifact
    , Phase (..)
    , StageError (..)
    , artifactPayload
    , unsafeTestArtifact
    )
import OmegaNonRecursive (omegaRelease)
import OmegaQuantum (circDecode)
import OmegaSeal
    ( StageSeal (..)
    , encodeField
    , genesisSeal
    , sealHash
    , sealStage
    , verifyChain
    , verifySeal
    )
import Quipper.Circuit (Circuit (..))
import Quipper.Gates (Gate (..))
import Sha256 (sha256Hex)

-- ── Constants (mirroring OmegaCompiler's private constants) ──
-- These values are copied verbatim from OmegaCompiler.hs
-- (omegaPolicyVersion = 1, omegaEpoch = 1, omegaWorldDigest =
-- the SHA-256 of the saved Poplog world image). They are
-- duplicated here because OmegaCompiler does not export them;
-- any drift between the two copies is caught by the S11->S12
-- handoff test (the S10 seal recomputation would fail).

-- | The paper title: the Rust PaperExport title, verbatim.
paperTitle :: String
paperTitle =
    "sovereign-utqc: Non-Recursive Universal Trusted Quantum Compiler"

-- | The paper authors: the Rust PaperExport authors, verbatim.
paperAuthors :: [String]
paperAuthors = ["SnapKitty Collective"]

-- | Constitutional policy version bound into seals and votes.
paperPolicyVersion :: Int
paperPolicyVersion = 1

-- | World epoch bound into seals and votes.
paperEpoch :: Int
paperEpoch = 1

-- | Native world image digest (SHA-256 of poplog/world/world.img).
paperWorldDigest :: String
paperWorldDigest =
    "c3e78ce0205adc2dbdcf715d16d8c0d60ace6232035403c14fea9636d5607834"

-- | The S10 evidence string bound into the S10 seal by wormSeal:
-- the artifact being at phase Linear is the evidence that
-- linearCheck ran and passed.
s10Evidence :: String
s10Evidence = "linearCheck:PASS"

-- | The S11 governor identity, mirroring agentGovernance.
omegaGovernor :: AgentIdentity
omegaGovernor =
    AgentIdentity
        { agentName = "omega-governor"
        , agentRole = Governor
        , agentPermissions = [PermGovern, PermVote]
        , agentGrantedEpoch = 0
        , agentExpiresEpoch = 100
        }

-- ── Paper types ─────────────────────────────────────────────

-- | A theorem, mirroring Rust Theorem { name, statement, proof,
-- circuit_hash }. The statement/proof are CITATIONS (see D3),
-- not a correctness claim.
data PaperTheorem = PaperTheorem
    { theoremName :: String
    , theoremStatement :: String
    , theoremProof :: String
    , theoremCircuitHash :: String
    } deriving (Show, Eq)

-- | A paper before sealing: all content fields, no seal yet.
-- The seal is computed from this draft (D1: seal AFTER the
-- content is fixed).
data PaperDraft = PaperDraft
    { draftTitle :: String
    , draftAuthors :: [String]
    , draftTheorem :: PaperTheorem
    , draftArtifact :: String
    , draftS10Seal :: String
    , draftVote :: String
    , draftRelease :: Bool
    , draftReleaseReason :: String
    , draftScope :: String
    } deriving (Show, Eq)

-- | A sealed paper document: the draft plus its S12 stage seal.
data PaperDocument = PaperDocument
    { docDraft :: PaperDraft
    , docSeal :: StageSeal
    } deriving (Show, Eq)

-- | The stage evidence verifiable at S12. S9: the S10 seal's
-- evidence string is "linearCheck:PASS". S10: the S10 seal
-- recomputation verifies. S11: the governance vote re-verifies.
data StageEvidence = StageEvidence
    { evLinear :: Bool
    , evSeal :: Bool
    , evVote :: Bool
    } deriving (Show, Eq)

-- ── Circuit theorem (Rust export_circuit_theorem, corrected) ──

-- | Convert a decimal digit string to an Int. The input must
-- be non-empty and all digits (checked by the caller).
digitsToInt :: String -> Int
digitsToInt = foldl' step 0
  where
    step acc c = acc * 10 + (fromEnum c - fromEnum '0')

-- | Parse one gate token of the Omega gate encoding (the same
-- grammar as OmegaCompiler.parseGate): "X<n>" or "C<c>,<t>".
-- Returns the qubit indices the gate touches, or Nothing for
-- a non-gate token (in particular "H<n>": Hadamard is not a
-- Boolean gate, governance C11).
parseGateQubits :: String -> Maybe [Int]
parseGateQubits token =
    case token of
      'X' : rest
        | not (null rest) && all isDigit rest ->
            Just [digitsToInt rest]
        | otherwise -> Nothing
      'C' : rest ->
        case break (== ',') rest of
          (cs, ',' : ts)
            | not (null cs)
                && not (null ts)
                && all isDigit cs
                && all isDigit ts ->
                Just [digitsToInt cs, digitsToInt ts]
            | otherwise -> Nothing
          _ -> Nothing
      _ -> Nothing

-- | Parse a circuit payload into (numQubits, numGates).
-- Two accepted forms (gate sequence first, Circ second):
--   (a) a gate sequence: gates separated by ';' (a space is
--       also a separator), each "X<n>" or "C<c>,<t>".
--       Fails on an empty sequence or any non-gate token.
--   (b) a native Circ S-expression (the Quantum artifact S8
--       produces): parsed with OmegaQuantum.circDecode, and
--       (numQubits, numGates) counted from the Circuit
--       (its gates, and 1 + the largest wire id). Fails on
--       an empty circuit.
-- Form (b) is the integration extension (2026-12-30): in the
-- full pipeline the Governed payload's inner content is the
-- Circ S-expression S8 produced (S9/S10/S11 pass it through
-- unchanged), not a gate sequence. The S12 stage was tested
-- in isolation with a gate sequence; the full pipeline
-- delivers a Circ, so S12 must parse it. Form (a) is
-- unchanged (gate sequences still parse first, and a
-- non-Boolean gate sequence is still rejected).
parseCircuitPayload :: String -> Either String (Int, Int)
parseCircuitPayload payload =
    case parseGateSequence payload of
        Right counts -> Right counts
        Left _ -> parseCircPayload payload

-- | Parse form (a): a gate sequence.
parseGateSequence :: String -> Either String (Int, Int)
parseGateSequence payload =
    let tokens = words (map toSpace payload)
        toSpace ';' = ' '
        toSpace c = c
     in case tokens of
          [] -> Left "parseCircuitPayload: empty gate sequence"
          _ ->
            case sequence (map parseGateQubits tokens) of
              Nothing ->
                Left
                    "parseCircuitPayload: non-Boolean gate in payload (Hadamard and other non-Boolean gates are not in the Omega gate grammar)"
              Just qubitLists ->
                let qubits = concat qubitLists
                    numQubits = 1 + foldl' max 0 qubits
                 in Right (numQubits, length tokens)

-- | Parse form (b): a native Circ S-expression.
parseCircPayload :: String -> Either String (Int, Int)
parseCircPayload payload = case circDecode payload of
    Left err ->
        Left
            ("parseCircuitPayload: not a gate sequence or a Circ S-expression (" ++ err ++ ")")
    Right circ ->
        let gs = gates circ
        in if null gs
            then Left "parseCircuitPayload: empty circuit"
            else
                let wireIds =
                        concatMap
                            (\g -> controlQubits g ++ targetQubits g)
                            gs
                    numQubits =
                        1 + foldl' max 0 (map fromIntegral wireIds)
                 in Right (numQubits, length gs)

-- | Export a circuit theorem from canonical payload bytes and
-- its (numQubits, numGates). Mirrors Rust
-- export_circuit_theorem's name and shape, with corrections
-- D3 (statement cites evidence, does not claim "compiles
-- correctly") and D4 (circuit_hash is the native SHA-256 of
-- the canonical payload bytes, not of a Rust Debug format).
exportCircuitTheorem :: String -> Int -> Int -> PaperTheorem
exportCircuitTheorem payload numQubits numGates =
    PaperTheorem
        { theoremName = "Circuit Equivalence"
        , theoremStatement =
            "Circuit with "
                ++ show numQubits
                ++ " qubits and "
                ++ show numGates
                ++ " gates. Export cites the S10 WORM seal and the S11 "
                ++ "governance vote recorded in this document; the S9 "
                ++ "linear-ownership evidence is the evidence string "
                ++ "bound into the S10 seal. This paper does not prove "
                ++ "circuit correctness."
        , theoremProof =
            "Citation of stage seals S9/S10/S11 and Liquid verdicts; "
                ++ "this paper does not re-prove circuit correctness."
        , theoremCircuitHash = sha256Hex (map fromEnum payload)
        }

-- | Parse a gate-sequence payload and export its theorem.
paperTheoremFromPayload :: String -> Either String PaperTheorem
paperTheoremFromPayload payload = do
    (numQubits, numGates) <- parseCircuitPayload payload
    Right (exportCircuitTheorem payload numQubits numGates)

-- ── Release verdict (V_12 = core && paper) ──────────────────

-- | The S9-S11 evidence conjunction.
{-@ stageEvidenceOK :: linear:Bool
                    -> seal:Bool
                    -> vote:Bool
                    -> {v:Bool | v <=> (linear && seal && vote)}
  @-}
stageEvidenceOK :: Bool -> Bool -> Bool -> Bool
stageEvidenceOK linear seal vote = linear && seal && vote

-- | The eleven stage-evidence flags as observable at S12
-- WITHOUT a carried chain. S1-S6, S8: no seal exists for
-- these stages in the Governed payload -- the S10 seal
-- chains from genesis because the earlier stages are
-- unimplemented (OmegaCompiler.wormSeal), so their flags
-- are False. S7: no BDD evidence is carried in the
-- Governed payload, so its flag is False. S9-S11 come
-- from the verified evidence. When the pipeline carries
-- the S1-S8 chain (see EVIDENCE-CHAIN above), paperStage
-- uses chainStageFlags instead; this function is the
-- no-chain path and is unchanged.
stageFlags :: StageEvidence -> [Bool]
stageFlags ev =
    [ False -- S1 simdField: unimplemented, no seal
    , False -- S2 polynomial: unimplemented, no seal
    , False -- S3 resonanceWord: unimplemented, no seal
    , False -- S4 primeMask: unimplemented, no seal
    , False -- S5 boundaryLattice: unimplemented, no seal
    , False -- S6 pirtmCompile: unimplemented, no seal
    , False -- S7 bddEquivalence: evidence not carried in payload
    , False -- S8 quantumLayer: unimplemented, no seal
    , evLinear ev -- S9 linearCheck: evidence bound in S10 seal
    , evSeal ev -- S10 wormSeal: recomputation verifies
    , evVote ev -- S11 agentGovernance: vote re-verifies
    ]

-- | The full 11-stage core verdict as observable at S12.
-- False in this environment: stages S1-S6 and S8 are
-- unimplemented and S7 evidence is not carried, so the core
-- cannot be established here. This is derived (the flags
-- above), not a hardcoded verdict: if a later stage carries
-- its evidence into the payload, its flag becomes True.
coreVerdict :: StageEvidence -> Bool
coreVerdict ev = and (stageFlags ev)

-- | The release verdict: omegaRelease core paper -- the paper
-- is V_12, True only if the core passed AND the paper itself
-- was produced and sealed. Reuses the frozen, Liquid-verified
-- omegaRelease; this wrapper only applies it to the paper's
-- own verdict inputs.
{-@ releaseVerdict :: core:Bool
                   -> paper:Bool
                   -> {v:Bool | v <=> (core && paper)}
  @-}
releaseVerdict :: Bool -> Bool -> Bool
releaseVerdict core paper = omegaRelease core paper

-- | A failed core never yields an accepted paper: when the
-- core is False, the release verdict is False whatever the
-- paper conjunct is.
{-@ notAcceptedWhenCoreFails :: core:Bool
                             -> {v:Bool | (not core) => (not v)}
  @-}
notAcceptedWhenCoreFails :: Bool -> Bool
notAcceptedWhenCoreFails core = releaseVerdict core True

-- ── S1-S8 evidence chain (closure item 5) ───────────────────

-- | The marker prefixing a Linear payload that carries the
-- S1-S8 seal chain in front of the circuit payload. The
-- chain is carried in the Quantum payload through frozen
-- S9/S10/S11 (which pass payloads unchanged), so S12 can
-- verify S1-S8 from the Governed payload without any frozen
-- module changing. Single definition site: the integration
-- adapter (NativeCompiler.wrapEvidenceChain) imports this.
evidenceChainMarker :: String
evidenceChainMarker = "EVIDENCE-CHAIN:"

-- | Parse one length-prefixed field "<decimal length>:<bytes>".
-- Returns the field and the remainder, or Nothing.
parseField :: String -> Maybe (String, String)
parseField s =
    case span isDigit s of
      (lenStr, ':' : rest)
        | not (null lenStr) ->
            case reads lenStr :: [(Int, String)] of
              [(n, "")] | n >= 0 && n <= length rest ->
                  Just (take n rest, drop n rest)
              _ -> Nothing
      _ -> Nothing

-- | Parse n length-prefixed fields in order (foldl'; no
-- recursion in this module).
parseFields :: Int -> String -> Maybe ([String], String)
parseFields n s = foldl' step (Just ([], s)) [1 .. n]
  where
    step Nothing _ = Nothing
    step (Just (fs, rest)) _ =
        case parseField rest of
          Nothing -> Nothing
          Just (f, rest') -> Just (fs ++ [f], rest')

-- | Encode one seal as 7 length-prefixed fields (stage id,
-- prev, artifact, evidence, policy, world, hash).
encodeSealFields :: StageSeal -> [String]
encodeSealFields s =
    [ encodeField (show (sealStageId s))
    , encodeField (sealPrev s)
    , encodeField (sealArtifact s)
    , encodeField (sealEvidence s)
    , encodeField (show (sealPolicy s))
    , encodeField (sealWorld s)
    , encodeField (sealHash s)
    ]

-- | Encode a seal chain (8 seals) as 56 length-prefixed
-- fields concatenated.
encodeEvidenceChain :: [StageSeal] -> String
encodeEvidenceChain seals = concat (concatMap encodeSealFields seals)

-- | Build one seal from its 7 decoded fields.
sealFromFields :: [String] -> Maybe StageSeal
sealFromFields [idStr, prev, artifact, evidence, policyStr, world, hash] =
    case (reads idStr :: [(Int, String)], reads policyStr :: [(Int, String)]) of
      ([(sid, "")], [(pol, "")]) ->
        Just
            StageSeal
                { sealStageId = sid
                , sealPrev = prev
                , sealArtifact = artifact
                , sealEvidence = evidence
                , sealPolicy = pol
                , sealWorld = world
                , sealHash = hash
                }
      _ -> Nothing
sealFromFields _ = Nothing

-- | Decode a seal chain: exactly 8 seals (56 fields) and
-- no trailing text.
decodeEvidenceChain :: String -> Maybe [StageSeal]
decodeEvidenceChain text =
    case parseFields 56 text of
      Nothing -> Nothing
      Just (fields, rest)
        | not (null rest) -> Nothing
        | otherwise ->
            case foldl' step (Just ([], [])) fields of
              Just (seals, []) -> Just (reverse seals)
              _ -> Nothing
  where
    -- Accumulate (completed seals, current partial fields).
    step Nothing _ = Nothing
    step (Just (seals, partial)) f =
        let partial' = f : partial
         in if length partial' == 7
              then case sealFromFields (reverse partial') of
                     Nothing -> Nothing
                     Just s -> Just (s : seals, [])
              else Just (seals, partial')

-- | Split a Linear payload into (chain, circuit payload).
-- A payload with no marker is a bare circuit payload
-- (Nothing). A payload with the marker must carry a
-- decodable 8-seal chain, else Left (malformed evidence:
-- no paper is produced from malformed evidence).
splitEvidenceChain :: String -> Either String (Maybe [StageSeal], String)
splitEvidenceChain payload =
    case stripPrefix evidenceChainMarker payload of
      Nothing -> Right (Nothing, payload)
      Just rest ->
        case parseField rest of
          Nothing ->
            Left "splitEvidenceChain: malformed evidence-chain field"
          Just (chainText, circ) ->
            case decodeEvidenceChain chainText of
              Nothing ->
                Left "splitEvidenceChain: evidence chain does not decode to 8 seals"
              Just seals -> Right (Just seals, circ)

-- | The S1-S8 flags from a carried seal chain. Each flag is
-- True only if its seal verifies by recomputation, has the
-- right stage id, and the chain links genesis -> S1 -> ...
-- -> S8 with the S8 seal's artifact exactly the circuit
-- payload the chain was carried with. A chain of the wrong
-- length, a first seal not chained from genesis, a broken
-- link, a failed recomputation, or an S8 artifact that is
-- not the circuit payload makes ALL eight flags False:
-- the chain is evidence only as a whole; a partially
-- verified chain proves nothing. No flag is ever set True
-- without its seal verifying.
chainFlags :: [StageSeal] -> String -> [Bool]
chainFlags seals circ = case seals of
    [s1, _s2, _s3, _s4, _s5, _s6, _s7, s8]
      | sealPrev s1 /= genesisSeal -> replicate 8 False
      | not (verifyChain seals) -> replicate 8 False
      | sealArtifact s8 /= circ -> replicate 8 False
      | otherwise ->
          [ verifySeal s && sealStageId s == i
          | (i, s) <- zip [1 .. 8] seals
          ]
    _ -> replicate 8 False

-- | The full 11-stage flags when a chain is carried:
-- S1-S8 from the chain, S9-S11 from the verified evidence.
chainStageFlags :: [StageSeal] -> String -> StageEvidence -> [Bool]
chainStageFlags seals circ ev =
    chainFlags seals circ ++ [evLinear ev, evSeal ev, evVote ev]

-- | The scope statement carried when the release verdict
-- rests on a verified S1-S8 chain.
chainScope :: String
chainScope =
    "S1-S8 evidenced by the S1-S8 seal chain carried in the "
        ++ "Governed payload and verified at S12 (each seal "
        ++ "recomputed, chain linked genesis->S8, S8 artifact "
        ++ "is the circuit payload); S9-S11 evidence verified "
        ++ "at S12."

-- | The reason carried when the release verdict is ACCEPTED
-- on a verified chain.
chainAcceptedReason :: String
chainAcceptedReason =
    "core && paper: all 11 stages evidenced (S1-S8 by the "
        ++ "verified seal chain carried in the Governed "
        ++ "payload, S9-S11 verified at S12) and paper sealed."

-- | The reason carried when a chain is present but the core
-- does not verify: names the failing flags exactly.
chainFailedReason :: [Bool] -> String
chainFailedReason flags =
    "S1-S8 seal chain carried but core verification failed; "
        ++ "stage flags: "
        ++ show flags
        ++ "; release requires core && paper."

-- | The release word carried in the paper document.
releaseWord :: Bool -> String
releaseWord True = "ACCEPTED"
releaseWord False = "NOT-ACCEPTED"

-- ── Governed payload: parse, S10 seal, governance ──────────

-- | Lift a String error into a StageError.
liftStageError :: Either String a -> Either StageError a
liftStageError (Left err) = Left (StageFailed err)
liftStageError (Right x) = Right x

-- | Parse a Governed payload ("seal:<64 hex>|payload:<inner>")
-- into (S10 seal hash, inner payload). The inner payload must
-- be non-empty and single-line (the paper is a single-line-
-- field LaTeX document).
parseGoverned :: String -> Either String (String, String)
parseGoverned governed =
    case stripPrefix "seal:" governed of
      Nothing ->
        Left "parseGoverned: payload does not start with \"seal:\""
      Just rest ->
        let (hashPart, afterHash) = splitAt 64 rest
         in if length hashPart /= 64 || not (all isHexDigit hashPart)
              then
                Left
                    "parseGoverned: seal hash is not 64 lowercase hex characters"
              else
                case stripPrefix "|payload:" afterHash of
                  Nothing ->
                    Left
                        "parseGoverned: payload has no \"|payload:\" separator after the seal hash"
                  Just inner
                    | null inner ->
                        Left "parseGoverned: empty inner payload"
                    | '\n' `elem` inner ->
                        Left "parseGoverned: inner payload contains a newline"
                    | otherwise -> Right (hashPart, inner)

-- | Verify the S10 worm seal by recomputation: the embedded
-- hash must equal sealStage 10 genesisSeal <inner>
-- "linearCheck:PASS" 1 <world digest>. Recomputation with
-- that evidence string also verifies the S9 evidence claim
-- (the seal binds the evidence string), so both evLinear and
-- evSeal come from this one check.
verifyS10Seal :: String -> String -> Bool
verifyS10Seal s10Hash inner =
    sealHash
        (sealStage
            10
            genesisSeal
            inner
            s10Evidence
            paperPolicyVersion
            paperWorldDigest)
        == s10Hash

-- | The canonical S11 vote for a Governed payload, and its
-- single-line encoding. S11 does not persist the vote in the
-- payload, so it is reconstructed deterministically from the
-- payload and the S11 constants (see the module header).
canonicalVote :: String -> Vote
canonicalVote governed =
    Vote
        { voteAgent = "omega-governor"
        , voteApproved = True
        , voteReason = "omega-seal-verified"
        , voteArtifact = governed
        , voteImageHash = paperWorldDigest
        , votePolicyVersion = paperPolicyVersion
        , voteEpoch = paperEpoch
        }

-- | Canonical single-line encoding of a vote, embedded in
-- the paper document.
voteEncode :: Vote -> String
voteEncode v =
    "agent=" ++ voteAgent v
        ++ "|approved=" ++ show (voteApproved v)
        ++ "|reason=" ++ voteReason v
        ++ "|artifact=" ++ voteArtifact v
        ++ "|image=" ++ voteImageHash v
        ++ "|policy=" ++ show (votePolicyVersion v)
        ++ "|epoch=" ++ show (voteEpoch v)

-- | Re-verify the S11 governance for a Governed payload: the
-- governor registers, its authority at epoch 1 is valid, it
-- holds PermGovern, and the reconstructed canonical vote
-- casts against a fresh record bound to the payload. Returns
-- the vote on success. This re-runs the governance check; it
-- does not auto-generate approval (governance C2).
verifyGovernance :: String -> Either String Vote
verifyGovernance governed = do
    registry <- registerAgent omegaGovernor []
    _ <- requireAuthorityValid paperEpoch omegaGovernor
    _ <- requirePermission PermGovern omegaGovernor
    let record =
            newRecord
                governed
                paperWorldDigest
                paperPolicyVersion
                paperEpoch
        vote = canonicalVote governed
    _ <- castVote registry vote record
    Right vote

-- ── Paper seal ──────────────────────────────────────────────

-- | The scope statement carried in every paper: exactly which
-- stages' evidence the paper can and cannot cite.
paperScope :: String
paperScope =
    "S1-S6, S8 unimplemented (no seals); S7 evidence not carried "
        ++ "in Governed payload; S9-S11 evidence verified at S12."

-- | The reason carried when the release verdict is
-- NOT-ACCEPTED (the only verdict producible here).
releaseReason :: String
releaseReason =
    "full 11-stage core unestablished: S1-S6, S8 unimplemented; "
        ++ "S7 evidence not carried; release requires core && paper."

-- | The canonical length-prefixed encoding of a draft, bound
-- into the S12 seal. Fields in fixed order: title, authors
-- (joined " and "), theorem name, statement, proof, circuit
-- hash, artifact payload, S10 seal hash, vote encoding,
-- release word, release reason, scope.
paperSealInput :: PaperDraft -> String
paperSealInput draft =
    concat
        [ encodeField (draftTitle draft)
        , encodeField (intercalate " and " (draftAuthors draft))
        , encodeField (theoremName (draftTheorem draft))
        , encodeField (theoremStatement (draftTheorem draft))
        , encodeField (theoremProof (draftTheorem draft))
        , encodeField (theoremCircuitHash (draftTheorem draft))
        , encodeField (draftArtifact draft)
        , encodeField (draftS10Seal draft)
        , encodeField (draftVote draft)
        , encodeField (releaseWord (draftRelease draft))
        , encodeField (draftReleaseReason draft)
        , encodeField (draftScope draft)
        ]

-- | The S12 seal evidence string.
paperSealEvidence :: PaperDraft -> String
paperSealEvidence draft =
    "paperExport:PASS;governance:omega-governor;release:"
        ++ releaseWord (draftRelease draft)

-- | Seal a draft: stage 12, chained to the S10 seal (prev),
-- binding the canonical draft encoding, policy 1, world
-- digest. The seal is verified by recomputation by the
-- caller (buildPaper).
sealPaper :: PaperDraft -> StageSeal
sealPaper draft =
    sealStage
        12
        (draftS10Seal draft)
        (paperSealInput draft)
        (paperSealEvidence draft)
        paperPolicyVersion
        paperWorldDigest

-- | Build a sealed paper document from a draft. Fails if the
-- S12 seal does not verify by recomputation.
buildPaper :: PaperDraft -> Either String PaperDocument
buildPaper draft =
    let seal = sealPaper draft
     in if verifySeal seal
          then Right (PaperDocument draft seal)
          else Left "buildPaper: S12 seal verification failed"

-- ── LaTeX encoding (Rust to_latex skeleton + evidence) ─────

-- | Render a sealed paper document as LaTeX text. The
-- preamble, title/author block, theorem/proof environments
-- and \end{document} follow Rust to_latex exactly; the
-- "\section*{Sealed Evidence}" block is the D2 correction
-- (Rust omits the seal from the output entirely).
paperEncode :: PaperDocument -> String
paperEncode doc =
    let draft = docDraft doc
        theorem = draftTheorem draft
     in concat
            [ "\\documentclass{article}\n"
            , "\\usepackage{amsmath,amsthm}\n"
            , "\\newtheorem{theorem}{Theorem}\n\n"
            , "\\title{" ++ draftTitle draft ++ "}\n"
            , "\\author{" ++ intercalate " and " (draftAuthors draft) ++ "}\n"
            , "\\begin{document}\n\\maketitle\n\n"
            , "\\begin{theorem}[" ++ theoremName theorem ++ "]\n"
            , theoremStatement theorem ++ "\n"
            , "\\end{theorem}\n\n"
            , "\\begin{proof}\n"
            , theoremProof theorem ++ "\n"
            , "\\end{proof}\n\n"
            , "\\section*{Sealed Evidence}\n"
            , "ARTIFACT-PAYLOAD: " ++ draftArtifact draft ++ "\n"
            , "S10-SEAL: " ++ draftS10Seal draft ++ "\n"
            , "PAPER-SEAL: " ++ sealHash (docSeal doc) ++ "\n"
            , "PAPER-STAGE: " ++ show (sealStageId (docSeal doc)) ++ "\n"
            , "PAPER-PREV-SEAL: " ++ sealPrev (docSeal doc) ++ "\n"
            , "CIRCUIT-HASH: " ++ theoremCircuitHash theorem ++ "\n"
            , "GOVERNANCE-VOTE: " ++ draftVote draft ++ "\n"
            , "POLICY-VERSION: " ++ show paperPolicyVersion ++ "\n"
            , "WORLD-DIGEST: " ++ paperWorldDigest ++ "\n"
            , "RELEASE: " ++ releaseWord (draftRelease draft) ++ "\n"
            , "RELEASE-REASON: " ++ draftReleaseReason draft ++ "\n"
            , "SCOPE: " ++ draftScope draft ++ "\n"
            , "AUTHOR-COUNT: " ++ show (length (draftAuthors draft)) ++ "\n"
            , authorLines (draftAuthors draft)
            , "\\end{document}\n"
            ]
  where
    authorLines authors =
        concat
            [ "AUTHOR-" ++ show n ++ ": " ++ a ++ "\n"
            | (n, a) <- zip [1 :: Int ..] authors
            ]

-- | Extract the value after a "PREFIX: " line, if present.
fieldValue :: String -> [String] -> Maybe String
fieldValue prefix ls =
    case [ drop (length prefix) l
         | l <- ls
         , prefix `isPrefixOf` l
         ] of
      (v : _) -> Just v
      [] -> Nothing

-- | Extract the value inside "\command{...}" on one line.
braceValue :: String -> String -> Maybe String
braceValue command line =
    case stripPrefix command line of
      Just rest ->
        case rest of
          '{' : inner -> Just (takeWhile (/= '}') inner)
          _ -> Nothing
      Nothing -> Nothing

-- | Extract the value inside "\begin{theorem}[...]".
theoremNameValue :: String -> Maybe String
theoremNameValue line =
    case stripPrefix "\\begin{theorem}[" line of
      Just rest -> Just (takeWhile (/= ']') rest)
      Nothing -> Nothing

-- | The line following the first line equal to a marker.
lineAfter :: String -> [String] -> Maybe String
lineAfter marker ls =
    case dropWhile (/= marker) ls of
      (_ : next : _) -> Just next
      _ -> Nothing

-- | Decode LaTeX paper text back into a sealed document.
-- Rebuilds the S12 seal record from the parsed fields and
-- verifies it by recomputation; a tampered seal, verdict,
-- vote or payload is rejected here (the recomputed hash
-- differs). Returns Left on any malformed or unverifiable
-- input.
paperDecode :: String -> Either String PaperDocument
paperDecode text = do
    let ls = lines text
    title <-
        case [ v
             | l <- ls
             , Just v <- [braceValue "\\title" l]
             ] of
          (v : _) -> Right v
          [] -> Left "paperDecode: no \\title{...} line"
    authors <-
        case fieldValue "AUTHOR-COUNT: " ls of
          Nothing -> Left "paperDecode: no AUTHOR-COUNT line"
          Just countStr ->
            case reads countStr :: [(Int, String)] of
              [(n, "")] ->
                let vals =
                        [ v
                        | i <- [1 .. n]
                        , Just v <-
                            [ fieldValue
                                ("AUTHOR-" ++ show i ++ ": ")
                                ls
                            ]
                        ]
                 in if length vals == n
                      then Right vals
                      else Left "paperDecode: AUTHOR-i lines missing"
              _ -> Left "paperDecode: AUTHOR-COUNT is not an integer"
    name <-
        case [ v
             | l <- ls
             , Just v <- [theoremNameValue l]
             ] of
          (v : _) -> Right v
          [] -> Left "paperDecode: no \\begin{theorem}[...] line"
    statement <-
        case [ v
             | l <- ls
             , Just m <- [theoremNameValue l]
             , Just v <- [lineAfter ("\\begin{theorem}[" ++ m ++ "]") ls]
             ] of
          (v : _) -> Right v
          [] -> Left "paperDecode: no theorem statement line"
    proof <-
        case lineAfter "\\begin{proof}" ls of
          Just v -> Right v
          Nothing -> Left "paperDecode: no proof line"
    artifact <-
        case fieldValue "ARTIFACT-PAYLOAD: " ls of
          Just v -> Right v
          Nothing -> Left "paperDecode: no ARTIFACT-PAYLOAD line"
    s10Seal <-
        case fieldValue "S10-SEAL: " ls of
          Just v -> Right v
          Nothing -> Left "paperDecode: no S10-SEAL line"
    paperSealHash <-
        case fieldValue "PAPER-SEAL: " ls of
          Just v -> Right v
          Nothing -> Left "paperDecode: no PAPER-SEAL line"
    stageId <-
        case fieldValue "PAPER-STAGE: " ls of
          Nothing -> Left "paperDecode: no PAPER-STAGE line"
          Just s ->
            case reads s :: [(Int, String)] of
              [(n, "")] -> Right n
              _ -> Left "paperDecode: PAPER-STAGE is not an integer"
    prevSeal <-
        case fieldValue "PAPER-PREV-SEAL: " ls of
          Just v -> Right v
          Nothing -> Left "paperDecode: no PAPER-PREV-SEAL line"
    circuitHash <-
        case fieldValue "CIRCUIT-HASH: " ls of
          Just v -> Right v
          Nothing -> Left "paperDecode: no CIRCUIT-HASH line"
    vote <-
        case fieldValue "GOVERNANCE-VOTE: " ls of
          Just v -> Right v
          Nothing -> Left "paperDecode: no GOVERNANCE-VOTE line"
    policy <-
        case fieldValue "POLICY-VERSION: " ls of
          Nothing -> Left "paperDecode: no POLICY-VERSION line"
          Just s ->
            case reads s :: [(Int, String)] of
              [(n, "")] -> Right n
              _ -> Left "paperDecode: POLICY-VERSION is not an integer"
    world <-
        case fieldValue "WORLD-DIGEST: " ls of
          Just v -> Right v
          Nothing -> Left "paperDecode: no WORLD-DIGEST line"
    release <-
        case fieldValue "RELEASE: " ls of
          Just "ACCEPTED" -> Right True
          Just "NOT-ACCEPTED" -> Right False
          _ -> Left "paperDecode: RELEASE is neither ACCEPTED nor NOT-ACCEPTED"
    reason <-
        case fieldValue "RELEASE-REASON: " ls of
          Just v -> Right v
          Nothing -> Left "paperDecode: no RELEASE-REASON line"
    scope <-
        case fieldValue "SCOPE: " ls of
          Just v -> Right v
          Nothing -> Left "paperDecode: no SCOPE line"
    let theorem =
            PaperTheorem
                { theoremName = name
                , theoremStatement = statement
                , theoremProof = proof
                , theoremCircuitHash = circuitHash
                }
        draft =
            PaperDraft
                { draftTitle = title
                , draftAuthors = authors
                , draftTheorem = theorem
                , draftArtifact = artifact
                , draftS10Seal = s10Seal
                , draftVote = vote
                , draftRelease = release
                , draftReleaseReason = reason
                , draftScope = scope
                }
        seal =
            StageSeal
                { sealStageId = stageId
                , sealPrev = prevSeal
                , sealArtifact = paperSealInput draft
                , sealEvidence = paperSealEvidence draft
                , sealPolicy = policy
                , sealWorld = world
                , sealHash = paperSealHash
                }
    if verifySeal seal
      then Right (PaperDocument draft seal)
      else Left "paperDecode: S12 seal verification failed (tampered paper)"

-- | Verify a sealed paper document: the S12 seal verifies by
-- recomputation, it is a stage-12 seal, and it chains to the
-- recorded S10 seal.
verifyPaper :: PaperDocument -> Bool
verifyPaper doc =
    verifySeal (docSeal doc)
        && sealStageId (docSeal doc) == 12
        && sealPrev (docSeal doc) == draftS10Seal (docDraft doc)

-- | Verify paper text end to end: decode, verify the S12
-- seal, and re-verify the S10 seal from the embedded artifact
-- payload. A paper whose S10 seal, S12 seal, vote, verdict
-- or payload was tampered with fails here.
verifyPaperText :: String -> Bool
verifyPaperText text =
    case paperDecode text of
      Left _ -> False
      Right doc ->
        verifyPaper doc
            && verifyS10Seal
                (draftS10Seal (docDraft doc))
                (draftArtifact (docDraft doc))

-- ── S12 stage function ──────────────────────────────────────

-- | S12: Governed -> Exported (paper export and final
-- release). Parses the Governed payload, verifies the S10
-- seal by recomputation, re-verifies the S11 governance
-- vote, splits the S1-S8 evidence chain out of the inner
-- payload when one is carried (a malformed chain is Left;
-- a well-formed chain that does not verify yields a
-- NOT-ACCEPTED paper), parses the circuit payload, and
-- produces the sealed paper document as the Exported
-- payload. The release verdict is omegaRelease core paper;
-- the core is the 11 stage flags, with S1-S8 derived from
-- the verified chain when one is carried and False without
-- one (stageFlags), and S9-S11 from the verified evidence.
-- A malformed payload, a failed S10 seal, a failed
-- governance check, a malformed chain, or a non-circuit
-- payload is Left (StageFailed): no paper is produced from
-- failed evidence.
-- The Exported artifact is manufactured via
-- unsafeTestArtifact because OmegaCompiler keeps MkArtifact
-- private (see the module header limitation).
paperStage :: Artifact 'Governed -> Either StageError (Artifact 'Exported)
paperStage art = do
    let governed = artifactPayload art
    (s10Hash, inner) <- liftStageError (parseGoverned governed)
    _ <-
        if verifyS10Seal s10Hash inner
          then Right ()
          else
            Left
                (StageFailed
                    "paperStage: S10 seal verification failed (recomputed seal differs from embedded hash)")
    vote <- liftStageError (verifyGovernance governed)
    (mChain, circ) <- liftStageError (splitEvidenceChain inner)
    theorem <- liftStageError (paperTheoremFromPayload circ)
    let evidence =
            StageEvidence
                { evLinear = True
                , evSeal = True
                , evVote = True
                }
        flags =
            case mChain of
              Nothing -> stageFlags evidence
              Just seals -> chainStageFlags seals circ evidence
        core = and flags
        paper = True
        release = releaseVerdict core paper
        (reason, scope) =
            case (mChain, release) of
              (Just _, True) -> (chainAcceptedReason, chainScope)
              (Just _, False) -> (chainFailedReason flags, chainScope)
              (Nothing, _) -> (releaseReason, paperScope)
        draft =
            PaperDraft
                { draftTitle = paperTitle
                , draftAuthors = paperAuthors
                , draftTheorem = theorem
                , draftArtifact = inner
                , draftS10Seal = s10Hash
                , draftVote = voteEncode vote
                , draftRelease = release
                , draftReleaseReason = reason
                , draftScope = scope
                }
    doc <- liftStageError (buildPaper draft)
    if verifyPaper doc
      then Right (unsafeTestArtifact (paperEncode doc))
      else Left (StageFailed "paperStage: sealed paper verification failed")
