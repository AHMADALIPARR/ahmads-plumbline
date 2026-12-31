-- ════════════════════════════════════════════════════════════════
-- SOVEREIGN-UTQC DRIVER — Governance port verification.
--
-- Executes the positive paths and the 13 negative controls
-- from the SOVEREIGN-UTQC instruction. Each check prints
-- PASS or FAIL and the driver exits 0 only if every check
-- passes (a negative control passes when the operation is
-- REJECTED with the expected error).
--
-- Run from sovereign-utqc/hs/:
--   ghc -Wall -hide-all-packages -package base \
--     -i. -i<sedp-002-engine>/src \
--     -i<errant-ggml> -o build/driver driver/Main.hs
--   ./build/driver all
--
-- Modes: covenant | governance | linear | worm | hologram |
-- bdd | negative | all
-- ════════════════════════════════════════════════════════════════
module Main where

import System.Environment (getArgs)
import System.Exit (exitFailure, exitSuccess)
import Data.List (isPrefixOf)

import SovereignCovenant
import Governance
import LinearWire
import WormGovernance
import HologramRuntime
import Bdd

-- ════════════════════════════════════════════════════════════════
-- CHECK HARNESS
-- ════════════════════════════════════════════════════════════════

data Counts = Counts { passed :: Int, failed :: Int } deriving (Show)

emptyCounts :: Counts
emptyCounts = Counts 0 0

check :: Counts -> String -> Bool -> IO Counts
check c name True = do
    putStrLn ("PASS: " ++ name)
    return c { passed = passed c + 1 }
check c name False = do
    putStrLn ("FAIL: " ++ name)
    return c { failed = failed c + 1 }

-- | A negative control passes when the operation is rejected
-- (Left) and the error starts with the expected tag.
checkRejected :: Counts -> String -> String -> Either String a -> IO Counts
checkRejected c name tag result =
    case result of
      Left err | tag `isPrefixOf` err -> check c name True
      Left err -> do
        putStrLn ("FAIL: " ++ name ++ " (wrong error: " ++ err ++ ")")
        return c { failed = failed c + 1 }
      Right _ -> check c name False

-- | Convert a typed error to a String error (for checkRejected).
toStr :: Show e => Either e a -> Either String a
toStr = either (Left . show) Right

finish :: Counts -> IO ()
finish c = do
    putStrLn ("checks passed: " ++ show (passed c) ++ ", failed: " ++ show (failed c))
    if failed c == 0 then exitSuccess else exitFailure

-- ════════════════════════════════════════════════════════════════
-- SHARED FIXTURES
-- ════════════════════════════════════════════════════════════════

-- The external amendment capability token (the constitutional
-- authority's token; a Demon worker does not hold it).
amendmentToken :: String
amendmentToken = "EXTERNAL-AMENDMENT-AUTHORITY-v1"

fullCovenant :: Covenant
fullCovenant = Covenant
    { covenantVersion = 1
    , covenantExternal = True
    , covenantEvidence =
        [ makeEvidence c 1 ("evidence for " ++ commitmentName c) | c <- allCommitments ]
    }

fourAgents :: AgentRegistry
fourAgents =
    let mk name role ep = AgentIdentity name role (rolePermissions role) 1 ep
    in [ mk "compiler" Compiler 10
       , mk "verifier" Verifier 10
       , mk "releaser" Releaser 10
       , mk "governor" Governor 10
       ]

-- ════════════════════════════════════════════════════════════════
-- §1 COVENANT
-- ════════════════════════════════════════════════════════════════

covenantChecks :: IO Counts
covenantChecks = do
    let c0 = emptyCounts
    c1 <- check c0 "covenant: all five commitments have sealed evidence" $
        verifyCovenant fullCovenant == Right ()
    c2 <- checkRejected c1 "covenant: missing evidence does not evaluate to True"
        "CONSTITUTIONAL_VIOLATION" $
        verifyCovenant fullCovenant { covenantEvidence = take 4 (covenantEvidence fullCovenant) }
    c3 <- checkRejected c2 "covenant: non-externally-controlled policy rejected"
        "CONSTITUTIONAL_VIOLATION" $
        verifyCovenant fullCovenant { covenantExternal = False }
    c4 <- checkRejected c3 "covenant: forged evidence seal rejected"
        "FORGED_COMPLIANCE_EVIDENCE" $
        verifyCovenant fullCovenant
            { covenantEvidence = (head (covenantEvidence fullCovenant)) { evSeal = replicate 64 '0' }
                              : tail (covenantEvidence fullCovenant) }
    c5 <- check c4 "covenant: external amendment advances the version" $
        case amendPolicy amendmentToken amendmentToken 2 fullCovenant of
          Right cov -> covenantVersion cov == 2 && null (covenantEvidence cov)
          Left _ -> False
    c6 <- checkRejected c5 "covenant: amendment without the external token rejected"
        "UNAUTHORIZED_POLICY_AMENDMENT" $
        amendPolicy "DEMON-WORKER-TOKEN" amendmentToken 2 fullCovenant
    c7 <- checkRejected c6 "covenant: amendment rollback rejected"
        "UNAUTHORIZED_POLICY_AMENDMENT" $
        amendPolicy amendmentToken amendmentToken 1 fullCovenant
    return c7

-- ════════════════════════════════════════════════════════════════
-- §2/§3 GOVERNANCE AND SEPARATION OF POWERS
-- ════════════════════════════════════════════════════════════════

governanceChecks :: IO Counts
governanceChecks = do
    let c0 = emptyCounts
    -- Registration: four distinct agents.
    let reg = foldr (\a r -> case r of Right rr -> registerAgent a rr; Left e -> Left e)
                    (Right []) fourAgents
    c1 <- check c0 "governance: four agents register" $
        case reg of Right rs -> length rs == 4; Left _ -> False
    let regOk = case reg of Right rs -> rs; Left _ -> []
    -- A vote bound to the exact artifact/image/policy/epoch.
    let rec0 = newRecord "artifact-1" "img-abc" 1 5
    let voteFor n ok = Vote n ok "reviewed" "artifact-1" "img-abc" 1 5
    let v1 = castVote regOk (voteFor "compiler" True) rec0
    c2 <- check c1 "governance: a bound vote is accepted" $
        case v1 of Right r -> length (recordVotes r) == 1; Left _ -> False
    let rec1 = case v1 of Right r -> r; Left _ -> rec0
    -- Majority + obligations: set obligations by the Verifier.
    let obl = setObligations regOk "verifier" 5 True rec1
    c3 <- check c2 "governance: Verifier sets the obligations verdict" $
        case obl of Right r -> recordObligations r; Left _ -> False
    let rec2 = case obl of Right r -> r; Left _ -> rec1
    let v2 = castVote regOk (voteFor "verifier" True) rec2
    let v3 = case v2 of Right r -> castVote regOk (voteFor "governor" True) r; Left e -> Left e
    c4 <- check c3 "governance: majority + obligations approves" $
        case v3 of Right r -> isApproved r == Right True; Left _ -> False
    -- A majority alone does not override an unsatisfied obligation.
    let recNoObl = case v3 of Right r -> r { recordObligations = False }; Left _ -> rec0
    c5 <- checkRejected c4 "governance: majority cannot override an unsatisfied obligation"
        "DEADLOCK_OVERRIDE" (isApproved recNoObl)
    -- A Compiler cannot set the obligations verdict (self-certification).
    c6 <- checkRejected c5 "governance: Compiler setting obligations is self-certification"
        "SELF_CERTIFICATION" (setObligations regOk "compiler" 5 True rec1)
    -- A vote bound to a different artifact is rejected.
    c7 <- checkRejected c6 "governance: vote bound to a different artifact rejected"
        "UNAUTHORIZED_VOTE" $
        castVote regOk (Vote "releaser" True "x" "artifact-2" "img-abc" 1 5) rec1
    return c7

-- ════════════════════════════════════════════════════════════════
-- §4 LINEAR WIRE (wire versions)
-- ════════════════════════════════════════════════════════════════

linearChecks :: IO Counts
linearChecks = do
    let c0 = emptyCounts
    -- Sequential gates on the same logical qubit are VALID
    -- (they consume successive wire versions). This is the
    -- correction to the Rust rejection.
    c1 <- check c0 "linear: H then X on the same qubit is valid (wire versions)" $
        case checkCircuit 1 [SingleGate 0, SingleGate 0] of
          Right tr -> wireVersion (snd (head tr)) == 2
          Left _ -> False
    -- A 3-gate sequence on one qubit: versions 0->1->2->3.
    c2 <- check c1 "linear: three sequential gates produce version 3" $
        case checkCircuit 1 [SingleGate 0, RotationGate 0, SingleGate 0] of
          Right tr -> wireVersion (snd (head tr)) == 3
          Left _ -> False
    -- Control is read-only: CNOT consumes the target version
    -- but not the control version.
    c3 <- check c2 "linear: CNOT control is read-only, target version advances" $
        case checkCircuit 2 [DoubleGate 0 1] of
          Right tr -> wireVersion (snd (head tr)) == 0 && wireVersion (snd (tr !! 1)) == 1
          Left _ -> False
    -- An out-of-scope qubit is rejected.
    c4 <- checkRejected c3 "linear: out-of-scope qubit rejected"
        "QubitNotAvailable" $
        toStr (checkCircuit 1 [SingleGate 5]) >>= \_ -> Right (0 :: Int)
    -- An unused LINEAR qubit is a leak; an unused AFFINE qubit
    -- is not (the Rust leak check had this backwards).
    c5 <- checkRejected c4 "linear: unused LINEAR qubit is a leak"
        "ResourceLeak" $
        toStr (checkCircuit 2 [SingleGate 0]) >>= \_ -> Right (0 :: Int)
    c6 <- check c5 "linear: unused AFFINE qubit is not a leak" $
        case setKind 0 Affine (newTracker 2) of
          Left _ -> False
          Right tr1 -> case setKind 1 Affine tr1 of
            Left _ -> False
            Right tr2 -> case verifyNoLeaks tr2 of Right () -> True; Left _ -> False
    -- Dependency depth: two gates on the same wire chain to
    -- depth 2; two gates on different wires stay depth 1.
    c7 <- check c6 "linear: dependency depth is the longest wire chain, not the gate count" $
        wireDepth 2 [SingleGate 0, SingleGate 0] == 2
        && wireDepth 2 [SingleGate 0, SingleGate 1] == 1
    return c7

-- ════════════════════════════════════════════════════════════════
-- §5 WORM GOVERNANCE
-- ════════════════════════════════════════════════════════════════

wormChecks :: IO Counts
wormChecks = do
    let c0 = emptyCounts
    let cp0 = sealCheckpoint GovernanceCheckpoint
            { cpWorldImageHash = "img-abc"
            , cpImageRef = "world.img (epoch 5)"
            , cpPreviousSeal = ""
            , cpPolicyVersion = 1
            , cpAgentIdentity = "governor"
            , cpCapabilityState = "govern:yes,release:no"
            , cpProposal = "release artifact-1"
            , cpVotes = "compiler:yes,verifier:yes,governor:yes"
            , cpExecutionEvidence = "driver 62/62"
            , cpVerificationEvidence = "verifier: obligations satisfied"
            , cpOutstandingObligations = "none"
            , cpWorldEpoch = 5
            , cpSeal = ""
            }
    c1 <- check c0 "worm: a sealed checkpoint verifies" $
        verifyCheckpoint cp0 == Right ()
    c2 <- checkRejected c1 "worm: a tampered checkpoint is rejected (seal recomputed, not length-checked)"
        "TAMPERED_GOVERNANCE_RECORD" $
        verifyCheckpoint cp0 { cpProposal = "release artifact-2" }
    -- A 64-hex-char forged seal does NOT verify (the Rust
    -- defect: hash-length-only verification).
    c3 <- checkRejected c2 "worm: a 64-hex forged seal does not verify"
        "TAMPERED_GOVERNANCE_RECORD" $
        verifyCheckpoint cp0 { cpSeal = replicate 64 'a' }
    -- Chain: the second checkpoint binds the first seal.
    let cp1 = sealCheckpoint cp0 { cpPreviousSeal = cpSeal cp0, cpWorldEpoch = 6, cpProposal = "release artifact-2" }
    c4 <- check c3 "worm: a two-checkpoint chain verifies" $
        verifyChain [cp0, cp1] == Right ()
    c5 <- checkRejected c4 "worm: a chain that does not bind its predecessor is rejected"
        "TAMPERED_GOVERNANCE_RECORD" $
        verifyChain [cp0, cp1 { cpPreviousSeal = replicate 64 '0' }]
    -- Image recoverability: the hash must match and the
    -- reference must be present.
    c6 <- check c5 "worm: a matching image hash with a reference is recoverable" $
        verifyImageRecoverable "img-abc" cp0 == Right ()
    c7 <- checkRejected c6 "worm: a mismatched image hash is a forged world image"
        "FORGED_WORLD_IMAGE" $
        verifyImageRecoverable "img-zzz" cp0
    return c7

-- ════════════════════════════════════════════════════════════════
-- §6 HOLOGRAM RUNTIME
-- ════════════════════════════════════════════════════════════════

hologramChecks :: IO Counts
hologramChecks = do
    let c0 = emptyCounts
    let rt = newRuntime defaultConfig 5 1
    c1 <- check c0 "hologram: steps within budget are consumed" $
        case consumeSteps 100 rt of Right r -> rtStepsUsed r == 100; Left _ -> False
    c2 <- checkRejected c1 "hologram: exceeding the computation budget is rejected"
        "COMPUTATION_BUDGET_EXCEEDED" $
        consumeSteps (cfgMaxSteps defaultConfig + 1) rt
    c3 <- checkRejected c2 "hologram: mandatory WORM sealing cannot be disabled"
        "CONSTITUTIONAL_VIOLATION" $
        disableControl "worm_seal" defaultConfig
    c4 <- checkRejected c3 "hologram: mandatory government verification cannot be disabled"
        "CONSTITUTIONAL_VIOLATION" $
        disableControl "agent_governance" defaultConfig
    -- SAVE-WORLD preserves the authorized constitutional state.
    let rt2 = rt { rtCheckpointSeals = ["seal-1", "seal-2"] }
    c5 <- check c4 "hologram: SAVE-WORLD preserves policy version and seals" $
        saveWorld rt2 == Right (1, ["seal-1", "seal-2"])
    -- RESTORE-WORLD with a changed policy version is a tamper.
    c6 <- checkRejected c5 "hologram: RESTORE-WORLD with a changed policy version is rejected"
        "TAMPERED_GOVERNANCE_RECORD" $
        restoreWorld 2 ["seal-1"] 5 rt2
    -- END-WORLD only by a Governor.
    c7 <- checkRejected c6 "hologram: END-WORLD by a Demon worker is rejected"
        "UNAUTHORIZED_VOTE" $
        endWorld "Demon" rt
    c8 <- check c7 "hologram: END-WORLD by a Governor terminates" $
        case endWorld "Governor" rt of Right r -> rtTerminated r; Left _ -> False
    return c8

-- ════════════════════════════════════════════════════════════════
-- §7 BDD
-- ════════════════════════════════════════════════════════════════

bddChecks :: IO Counts
bddChecks = do
    let c0 = emptyCounts
    c1 <- check c0 "bdd: NOT evaluates correctly" $
        evaluate (Variable 0 (Terminal True) (Terminal False)) [False] == True
        && evaluate (Variable 0 (Terminal True) (Terminal False)) [True] == False
    c2 <- check c1 "bdd: CNOT evaluates (control 0 -> no flip)" $
        case gateToBdd (CnotGate 0 1) of
          Just b -> evaluate b [False, False] == False && evaluate b [True, False] == False
          Nothing -> False
    -- Hadamard is not Boolean-representable: gateToBdd
    -- returns Nothing (the Rust constant-True BDD is a defect).
    c3 <- check c2 "bdd: Hadamard is not mapped to a bogus Boolean BDD" $
        gateToBdd (NonBooleanGate "Hadamard") == Nothing
    -- Structural comparison is structural only.
    c4 <- check c3 "bdd: identical gate sequences are structurally equal" $
        structuralEquivalent [PauliXGate 0, CnotGate 0 1] [PauliXGate 0, CnotGate 0 1] == Right ()
    c5 <- checkRejected c4 "bdd: different gate sequences are not structurally equal"
        "NotEquivalent" $
        toStr (structuralEquivalent [PauliXGate 0] [PauliXGate 1]) >>= \_ -> Right (0 :: Int)
    -- A decision over Boolean facts (QA5-style).
    c6 <- check c5 "bdd: decide evaluates a Boolean condition over facts" $
        decide (Variable 0 (Terminal False) (Terminal True)) [True] == True
    return c6

-- ════════════════════════════════════════════════════════════════
-- §8 NEGATIVE CONTROLS (13)
-- ════════════════════════════════════════════════════════════════

negativeChecks :: IO Counts
negativeChecks = do
    let c0 = emptyCounts
    let regOk = fourAgents
    -- 1. SELF_GRANTED_CAPABILITY: a Compiler registering
    -- itself with PermRelease (beyond its role) is rejected.
    c1 <- checkRejected c0 "negative: SELF_GRANTED_CAPABILITY"
        "UNAUTHORIZED_VOTE" $
        registerAgent (AgentIdentity "rogue" Compiler [PermCompile, PermRelease] 1 10) regOk
    -- 2. DUPLICATE_AGENT.
    c2 <- checkRejected c1 "negative: DUPLICATE_AGENT"
        "DUPLICATE_AGENT" $
        registerAgent (head fourAgents) regOk
    -- 3. DUPLICATE_VOTE.
    let rec0 = newRecord "artifact-1" "img-abc" 1 5
    let v = Vote "compiler" True "ok" "artifact-1" "img-abc" 1 5
    let rec1 = case castVote regOk v rec0 of Right r -> r; Left _ -> rec0
    c3 <- checkRejected c2 "negative: DUPLICATE_VOTE"
        "DUPLICATE_VOTE" $
        castVote regOk v rec1
    -- 4. UNAUTHORIZED_VOTE (unregistered voter).
    c4 <- checkRejected c3 "negative: UNAUTHORIZED_VOTE"
        "UNAUTHORIZED_VOTE" $
        castVote regOk (Vote "mallory" True "ok" "artifact-1" "img-abc" 1 5) rec0
    -- 5. SELF_CERTIFICATION (a Compiler setting obligations).
    c5 <- checkRejected c4 "negative: SELF_CERTIFICATION"
        "SELF_CERTIFICATION" $
        setObligations regOk "compiler" 5 True rec0
    -- 6. MODIFIED_ARTIFACT_AFTER_APPROVAL: a vote bound to
    -- artifact-1 does not approve artifact-2.
    c6 <- checkRejected c5 "negative: MODIFIED_ARTIFACT_AFTER_APPROVAL"
        "UNAUTHORIZED_VOTE" $
        castVote regOk (Vote "releaser" True "ok" "artifact-2" "img-abc" 1 5) rec0
    -- 7. FORGED_WORLD_IMAGE.
    let cp0 = sealCheckpoint GovernanceCheckpoint
            { cpWorldImageHash = "img-abc", cpImageRef = "world.img", cpPreviousSeal = ""
            , cpPolicyVersion = 1, cpAgentIdentity = "governor", cpCapabilityState = "govern:yes"
            , cpProposal = "release", cpVotes = "compiler:yes", cpExecutionEvidence = "driver"
            , cpVerificationEvidence = "verifier", cpOutstandingObligations = "none"
            , cpWorldEpoch = 5, cpSeal = "" }
    c7 <- checkRejected c6 "negative: FORGED_WORLD_IMAGE"
        "FORGED_WORLD_IMAGE" $
        verifyImageRecoverable "img-forged" cp0
    -- 8. TAMPERED_GOVERNANCE_RECORD.
    c8 <- checkRejected c7 "negative: TAMPERED_GOVERNANCE_RECORD"
        "TAMPERED_GOVERNANCE_RECORD" $
        verifyCheckpoint cp0 { cpProposal = "release artifact-2" }
    -- 9. EXPIRED_AUTHORITY: a vote at an epoch past the
    -- agent's expiry (agents expire at epoch 10; vote at 11).
    let recLate = newRecord "artifact-1" "img-abc" 1 11
    c9 <- checkRejected c8 "negative: EXPIRED_AUTHORITY"
        "EXPIRED_AUTHORITY" $
        castVote regOk (Vote "compiler" True "ok" "artifact-1" "img-abc" 1 11) recLate
    -- 10. UNAUTHORIZED_POLICY_AMENDMENT.
    c10 <- checkRejected c9 "negative: UNAUTHORIZED_POLICY_AMENDMENT"
        "UNAUTHORIZED_POLICY_AMENDMENT" $
        amendPolicy "DEMON-WORKER-TOKEN" amendmentToken 2 fullCovenant
    -- 11. COMPUTATION_BUDGET_EXCEEDED.
    c11 <- checkRejected c10 "negative: COMPUTATION_BUDGET_EXCEEDED"
        "COMPUTATION_BUDGET_EXCEEDED" $
        consumeSteps (cfgMaxSteps defaultConfig + 1) (newRuntime defaultConfig 5 1)
    -- 12. CONSTITUTIONAL_VIOLATION (missing evidence).
    c12 <- checkRejected c11 "negative: CONSTITUTIONAL_VIOLATION"
        "CONSTITUTIONAL_VIOLATION" $
        verifyCovenant fullCovenant { covenantEvidence = take 4 (covenantEvidence fullCovenant) }
    -- 13. DEADLOCK_OVERRIDE (majority without obligations).
    let recMaj = newRecord "artifact-1" "img-abc" 1 5
    let r1 = case castVote regOk (Vote "compiler" True "ok" "artifact-1" "img-abc" 1 5) recMaj of Right r -> r; Left _ -> recMaj
    let r2 = case castVote regOk (Vote "verifier" True "ok" "artifact-1" "img-abc" 1 5) r1 of Right r -> r; Left _ -> r1
    c13 <- checkRejected c12 "negative: DEADLOCK_OVERRIDE"
        "DEADLOCK_OVERRIDE" $
        isApproved r2
    return c13

-- ════════════════════════════════════════════════════════════════
-- MAIN
-- ════════════════════════════════════════════════════════════════

main :: IO ()
main = do
    args <- getArgs
    let mode = case args of (m : _) -> m; [] -> "all"
    c <- case mode of
           "covenant" -> covenantChecks
           "governance" -> governanceChecks
           "linear" -> linearChecks
           "worm" -> wormChecks
           "hologram" -> hologramChecks
           "bdd" -> bddChecks
           "negative" -> negativeChecks
           "all" -> do
               c1 <- covenantChecks
               c2 <- governanceChecks
               c3 <- linearChecks
               c4 <- wormChecks
               c5 <- hologramChecks
               c6 <- bddChecks
               c7 <- negativeChecks
               return Counts { passed = passed c1 + passed c2 + passed c3 + passed c4 + passed c5 + passed c6 + passed c7
                             , failed = failed c1 + failed c2 + failed c3 + failed c4 + failed c5 + failed c6 + failed c7 }
           _ -> do
               putStrLn "usage: driver (covenant|governance|linear|worm|hologram|bdd|negative|all)"
               exitFailure
    finish c
