{-# LANGUAGE DataKinds #-}
-- | S12 driver: differential tests (Rust test_export vectors,
-- source only -- Rust NOT executed, no cargo/rustc on the host),
-- S11->S12 handoff test, determinism check, seal verification,
-- and negative controls. Prints explicit PASS/FAIL counts and
-- exits 0 only if all pass. Base only.
module Main (main) where

import Data.List (foldl', isInfixOf, isPrefixOf)
import OmegaCompiler
    ( Artifact
    , Phase (..)
    , StageError
    , agentGovernance
    , artifactPayload
    , linearCheck
    , unsafeTestArtifact
    , wormSeal
    )
import OmegaPaper
    ( PaperDocument (..)
    , PaperDraft (..)
    , PaperTheorem (..)
    , StageEvidence (..)
    , buildPaper
    , coreVerdict
    , exportCircuitTheorem
    , notAcceptedWhenCoreFails
    , paperAuthors
    , paperDecode
    , paperEncode
    , paperStage
    , paperTitle
    , parseGoverned
    , releaseVerdict
    , stageEvidenceOK
    , verifyPaper
    , verifyPaperText
    , verifyS10Seal
    )
import OmegaSeal (sealPrev, sealStageId)
import Sha256 (sha256Hex)
import System.Exit (exitFailure, exitSuccess)

-- ── Helpers ─────────────────────────────────────────────────

-- | Run the S9->S10->S11 chain on a Quantum payload, then S12.
runChain :: String -> Either StageError (Artifact 'Exported)
runChain payload = do
    let q = unsafeTestArtifact payload :: Artifact 'Quantum
    l <- linearCheck q
    s <- wormSeal l
    g <- agentGovernance s
    paperStage g

-- | Run the S9->S10->S11 chain, stopping at Governed.
governedOf :: String -> Either StageError (Artifact 'Governed)
governedOf payload = do
    let q = unsafeTestArtifact payload :: Artifact 'Quantum
    l <- linearCheck q
    s <- wormSeal l
    agentGovernance s

-- | Replace the value of the first line starting with a prefix.
tamperLine :: String -> String -> String -> String
tamperLine prefix newVal text =
    unlines (map replace (lines text))
  where
    replace l
        | prefix `isPrefixOf` l = prefix ++ newVal
        | otherwise = l

-- | The value after a "PREFIX: " line, if present.
findField :: String -> String -> Maybe String
findField prefix text =
    case [ drop (length prefix) l
         | l <- lines text
         , prefix `isPrefixOf` l
         ] of
      (v : _) -> Just v
      [] -> Nothing

-- | Flip one hex character (for the corrupted-seal control).
flipHex :: Char -> Char
flipHex '0' = '1'
flipHex _ = '0'

-- | Corrupt the first character of the seal hash in a Governed
-- payload ("seal:<hash>|payload:...").
corruptGovernedHash :: String -> String
corruptGovernedHash s =
    case s of
      's' : 'e' : 'a' : 'l' : ':' : c : rest ->
        "seal:" ++ [flipHex c] ++ rest
      _ -> s

-- | A sealed paper document for the Rust test_export circuit,
-- built directly (no S9-S11 chain): title "Test", authors
-- ["Author"], circuit H(0), X(1) -- 2 qubits, 2 gates. The
-- S10 seal field is a dummy 64-zero hash: this document is a
-- FORMAT test only, not a chain paper (its S10 seal is not a
-- recomputation of any stage). The release verdict is False
-- (no stage evidence at all).
rustTestDoc :: Either String PaperDocument
rustTestDoc =
    buildPaper
        PaperDraft
            { draftTitle = "Test"
            , draftAuthors = ["Author"]
            , draftTheorem = exportCircuitTheorem "H(0);X(1)" 2 2
            , draftArtifact = "H(0);X(1)"
            , draftS10Seal = replicate 64 '0'
            , draftVote = "agent=omega-governor|approved=True|reason=omega-seal-verified|artifact=H(0);X(1)|image=none|policy=1|epoch=1"
            , draftRelease = False
            , draftReleaseReason = "format test document: no stage evidence"
            , draftScope = "format test only"
            }

-- ── Tests ───────────────────────────────────────────────────

-- | A test is a name and whether it passed.
type Test = (String, Bool)

tests :: [Test]
tests =
    [ -- A. Rust differential (test_export vectors, source only)
      ( "A1 rust test_export: latex contains \\title{Test}"
      , case rustTestDoc of
          Right doc -> "\\title{Test}" `isInfixOf` paperEncode doc
          Left _ -> False
      )
    , ( "A2 rust test_export: latex contains Circuit Equivalence"
      , case rustTestDoc of
          Right doc -> "Circuit Equivalence" `isInfixOf` paperEncode doc
          Left _ -> False
      )
    , ( "A3 rust format: preamble lines exact"
      , case rustTestDoc of
          Right doc ->
            let latex = paperEncode doc
             in "\\documentclass{article}\n" `isInfixOf` latex
                    && "\\usepackage{amsmath,amsthm}\n" `isInfixOf` latex
                    && "\\newtheorem{theorem}{Theorem}\n" `isInfixOf` latex
                    && "\\begin{document}\n\\maketitle\n" `isInfixOf` latex
                    && "\\begin{theorem}[Circuit Equivalence]\n" `isInfixOf` latex
                    && "\\begin{proof}\n" `isInfixOf` latex
                    && "\\end{document}\n" `isInfixOf` latex
          Left _ -> False
      )
    , ( "A4 rust PaperExport title/authors"
      , ("\\title{" ++ paperTitle ++ "}") `isInfixOf` handoffText
            && ("\\author{" ++ head paperAuthors ++ "}") `isInfixOf` handoffText
      )
    , ( "A5 D3: statement cites evidence, does NOT claim compiles correctly"
      , case rustTestDoc of
          Right doc ->
            let stmt = theoremStatement (draftTheorem (docDraft doc))
             in "does not prove" `isInfixOf` stmt
                    && not ("compiles correctly" `isInfixOf` stmt)
          Left _ -> False
      )
    , ( "A6 D4: circuit_hash is 64 hex, sha256 of canonical payload"
      , case rustTestDoc of
          Right doc ->
            let h = theoremCircuitHash (draftTheorem (docDraft doc))
             in length h == 64
                    && all (`elem` ("0123456789abcdef" :: String)) h
                    && h == sha256Hex (map fromEnum ("H(0);X(1)" :: String))
          Left _ -> False
      )
    , -- B. S11->S12 handoff (real S11 output fed into paperStage)
      ( "B1 handoff: S9-S11 chain then paperStage succeeds"
      , case chain1 of
          Right _ -> True
          Left _ -> False
      )
    , ( "B2 handoff: paper carries seal, vote, release verdict"
      , "S10-SEAL: " `isInfixOf` handoffText
            && "PAPER-SEAL: " `isInfixOf` handoffText
            && "GOVERNANCE-VOTE: " `isInfixOf` handoffText
            && "RELEASE: NOT-ACCEPTED" `isInfixOf` handoffText
            && "omega-governor" `isInfixOf` handoffText
      )
    , ( "B3 handoff: paper text verifies end to end"
      , verifyPaperText handoffText
      )
    , ( "B4 round-trip: decode(encode(paper)) re-encodes identically"
      , case paperDecode handoffText of
          Right doc -> paperEncode doc == handoffText
          Left _ -> False
      )
    , ( "B5 round-trip: rust-test doc decodes to itself"
      , case rustTestDoc of
          Right doc ->
            case paperDecode (paperEncode doc) of
              Right doc2 -> doc2 == doc
              Left _ -> False
          Left _ -> False
      )
    , ( "B6 handoff: theorem states 2 qubits and 2 gates"
      , "Circuit with 2 qubits and 2 gates" `isInfixOf` handoffText
      )
    , -- C. Release verdict (pure)
      ( "C1 releaseVerdict False True == False"
      , releaseVerdict False True == False
      )
    , ( "C2 releaseVerdict True True == True"
      , releaseVerdict True True == True
      )
    , ( "C3 releaseVerdict True False == False"
      , releaseVerdict True False == False
      )
    , ( "C4 coreVerdict with S9-S11 evidence True is False (S1-S8 missing)"
      , coreVerdict (StageEvidence True True True) == False
      )
    , ( "C5 stageEvidenceOK True True True == True; False on failed seal"
      , stageEvidenceOK True True True == True
            && stageEvidenceOK True False True == False
      )
    , ( "C6 notAcceptedWhenCoreFails False == False"
      , notAcceptedWhenCoreFails False == False
      )
    , -- D. Determinism
      ( "D1 determinism: paperStage twice on same Governed input is bit-identical"
      , case (paperStage govArt1, paperStage govArt1) of
          (Right a, Right b) -> artifactPayload a == artifactPayload b
          _ -> False
      )
    , ( "D2 determinism: full chain run twice is bit-identical"
      , case (chain1, chain2) of
          (Right a, Right b) -> artifactPayload a == artifactPayload b
          _ -> False
      )
    , -- E. Seal verification
      ( "E1 S10 seal recomputation verifies on the handoff input"
      , case parseGoverned govText1 of
          Right (h, inner) -> verifyS10Seal h inner
          Left _ -> False
      )
    , ( "E2 paper seal is stage 12 and chains to the S10 seal"
      , case paperDecode handoffText of
          Right doc ->
            sealStageId (docSeal doc) == 12
                && sealPrev (docSeal doc)
                    == draftS10Seal (docDraft doc)
                && verifyPaper doc
          Left _ -> False
      )
    , ( "E3 paper seal binds the vote (vote encodes governor + payload)"
      , case paperDecode handoffText of
          Right doc ->
            let v = draftVote (docDraft doc)
             in "agent=omega-governor" `isInfixOf` v
                    && ("artifact=" ++ govText1) `isInfixOf` v
          Left _ -> False
      )
    , -- F. Negative controls (each must be REJECTED)
      ( "N1 malformed Governed payload rejected"
      , case paperStage (unsafeTestArtifact "garbage" :: Artifact 'Governed) of
          Left _ -> True
          Right _ -> False
      )
    , ( "N2 corrupted S10 seal hash rejected"
      , case paperStage (unsafeTestArtifact (corruptGovernedHash govText1) :: Artifact 'Governed) of
          Left _ -> True
          Right _ -> False
      )
    , ( "N3 tampered PAPER-SEAL rejected by verifyPaperText"
      , not (verifyPaperText (tamperLine "PAPER-SEAL: " (replicate 64 '0') handoffText))
      )
    , ( "N4 tampered S10-SEAL rejected by verifyPaperText"
      , not (verifyPaperText (tamperLine "S10-SEAL: " (replicate 64 '0') handoffText))
      )
    , ( "N5 RELEASE flipped to ACCEPTED rejected by verifyPaperText"
      , not (verifyPaperText (tamperLine "RELEASE: " "ACCEPTED" handoffText))
      )
    , ( "N6 non-Boolean gate payload (H0;X1) rejected by paperStage"
      , case runChain "H0;X1" of
          Left _ -> True
          Right _ -> False
      )
    , ( "N7 empty inner payload rejected"
      , case paperStage (unsafeTestArtifact ("seal:" ++ replicate 64 '0' ++ "|payload:") :: Artifact 'Governed) of
          Left _ -> True
          Right _ -> False
      )
    , ( "N8 tampered GOVERNANCE-VOTE rejected by verifyPaperText"
      , not (verifyPaperText (tamperLine "GOVERNANCE-VOTE: " "agent=intruder|approved=True" handoffText))
      )
    ]
  where
    chain1 = runChain "X0;C0,1"
    chain2 = runChain "X0;C0,1"
    govArt1 =
        case governedOf "X0;C0,1" of
          Right g -> g
          Left err -> error ("governedOf failed: " ++ show err)
    govText1 = artifactPayload govArt1
    handoffText =
        case chain1 of
          Right a -> artifactPayload a
          Left err -> error ("runChain failed: " ++ show err)

-- ── Main ────────────────────────────────────────────────────

main :: IO ()
main = do
    mapM_ printTest tests
    let passed = foldl' count 0 tests
        total = length tests
    putStrLn ("S12 OmegaPaper: " ++ show passed ++ "/" ++ show total ++ " PASS")
    case chain1Text of
      Just t -> do
        putStrLn ("PAPER-SEAL: " ++ maybe "" id (findField "PAPER-SEAL: " t))
        putStrLn ("S10-SEAL: " ++ maybe "" id (findField "S10-SEAL: " t))
      Nothing -> putStrLn "PAPER-SEAL: (handoff failed)"
    if passed == total
      then exitSuccess
      else exitFailure
  where
    count acc (_, ok) =
        if ok
          then acc + 1
          else acc
    printTest (name, ok) =
        putStrLn ((if ok then "PASS: " else "FAIL: ") ++ name)
    chain1Text =
        case runChain "X0;C0,1" of
          Right a -> Just (artifactPayload a)
          Left _ -> Nothing
