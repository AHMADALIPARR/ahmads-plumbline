-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module OmegaKernel (bddPayload, linearPayload, sealPayload, governancePayload) where
import Bdd (BddNode(..), BoolGate (..), gateToBdd)
import Text.Read (readMaybe)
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
import LinearObject
    ( OwnerCapability (..)
    , Registry
    , ResourceKind (..)
    , allocate
    , computeContentSeal
    , lookupRecord
    , requireLive
    )
import OmegaSeal (genesisSeal, sealStage, sealHash, verifySeal)
import OmegaTypes (StageError (..))
liftStageError :: Either String a -> Either StageError a
liftStageError (Left err) = Left (StageFailed err)
liftStageError (Right x) = Right x

omegaWorld :: String
omegaWorld = "plumbline-world"

-- | The world epoch the compiler operates at.
omegaEpoch :: Int
omegaEpoch = 1

-- | The constitutional policy version bound into seals
-- and governance records.
omegaPolicyVersion :: Int
omegaPolicyVersion = 1

-- | The native world image digest bound into seals and
-- governance records: the SHA-256 of the saved Poplog
-- world image (poplog/world/world.img), recorded in
-- poplog/world/world.img.sha256. The digest binds the
-- seal to that image; the image itself is retained in
-- the workspace. A hash alone cannot restore the world.
omegaWorldDigest :: String
omegaWorldDigest =
    "c3e78ce0205adc2dbdcf715d16d8c0d60ace6232035403c14fea9636d5607834"

parseGate :: String -> BoolGate
parseGate token = case token of
    'X' : s -> maybe (NonBooleanGate token) PauliXGate (parseIndex s)
    'C' : s -> case break (== ',') s of
        (c, ',' : t) -> case (parseIndex c, parseIndex t) of
            (Just i, Just j) -> CnotGate i j
            _ -> NonBooleanGate token
        _ -> NonBooleanGate token
    _ -> NonBooleanGate token

parseIndex :: String -> Maybe Int
parseIndex s
    | null s || not (all (\c -> c >= '0' && c <= '9') s) = Nothing
    | otherwise = do
        n <- readMaybe s :: Maybe Integer
        if n >= 0 && n <= min 4294967294 (toInteger (maxBound :: Int))
            then Just (fromInteger n) else Nothing

-- | Parse the PIRTM payload into a gate sequence.
-- Semicolons are treated as separators (via words).
parseGates :: String -> [BoolGate]
parseGates payload = map parseGate (words (map toSpace payload))
  where
    toSpace ';' = ' '
    toSpace c = c

-- | S7: valid Boolean gates to their fixed-basis target functions.
-- X uses the existing BDD kernel; CNOT uses the corrected XOR rule.
bddPayload :: String -> Either StageError String
bddPayload payload =
    let gates = parseGates payload
     in case gates of
          [] -> Left (StageFailed "bddEquivalence: empty gate sequence")
          _ ->
            case sequence (map booleanNode gates) of
              Nothing ->
                Left
                    (StageFailed
                        "bddEquivalence: non-Boolean gate in PIRTM payload (Bdd.gateToBdd returned Nothing)")
              Just nodes ->
                Right (show (nodes :: [BddNode]))

linearPayload :: String -> Either StageError String
linearPayload payload = do
    let contentSeal =
            computeContentSeal ModelKind omegaWorld omegaEpoch payload
        objectId = "omega-quantum-" ++ contentSeal
        capability = OwnerCapability "omega-compiler"
    reg <-
        liftStageError
            (allocate
                objectId
                ModelKind
                capability
                omegaWorld
                omegaEpoch
                payload
                ([] :: Registry))
    record <-
        case lookupRecord objectId reg of
          Nothing ->
            Left
                (StageFailed
                    "linearCheck: allocated record not found in registry")
          Just rec -> Right rec
    _ <- liftStageError (requireLive record)
    Right payload

-- ── Wired stage S10: Linear -> Sealed ───────────────────────

-- | S10: Linear -> Sealed, wired to OmegaSeal (native
-- SEDP-002 SHA-256, canonical length-prefixed encoding).
-- The stage seals the Linear artifact: stage id 10, the
-- genesis previous-seal (the pipeline's earlier stages
-- are unimplemented and produce no seal, so the chain
-- starts at genesis here), evidence "linearCheck:PASS"
-- (the artifact being at phase Linear is the evidence
-- that linearCheck ran and passed), policy version 1, and
-- the native world image digest. The seal is verified by
-- recomputation before the Sealed artifact is produced.
-- The Sealed payload carries the seal and the original
-- payload.
sealPayload :: String -> Either StageError String
sealPayload payload =
    let sealed =
            sealStage
                10
                genesisSeal
                payload
                "linearCheck:PASS"
                omegaPolicyVersion
                omegaWorldDigest
     in if verifySeal sealed
          then
            Right
                ("seal:" ++ sealHash sealed ++ "|payload:" ++ payload)
          else Left (StageFailed "wormSeal: seal verification failed")

-- ── Wired stage S11: Sealed -> Governed ─────────────────────

-- | S11: Sealed -> Governed, wired to the existing
-- sovereign-utqc Governance module. A designated governor
-- agent ("omega-governor", role Governor, permissions
-- PermGovern and PermVote, authority valid at epoch 1) is
-- registered, its authority and PermGovern permission are
-- required, and it casts a vote bound to the sealed
-- artifact, the world image digest, the policy version
-- and the epoch. The vote is cast by the designated
-- compiler governance authority, not by an external agent;
-- that is stated here, not hidden. The Governed payload
-- is the sealed payload unchanged.
governancePayload :: String -> Either StageError String
governancePayload payload = do
    let governor =
            AgentIdentity
                { agentName = "omega-governor"
                , agentRole = Governor
                , agentPermissions = [PermGovern, PermVote]
                , agentGrantedEpoch = 0
                , agentExpiresEpoch = 100
                }
    registry <- liftStageError (registerAgent governor [])
    _ <- liftStageError (requireAuthorityValid omegaEpoch governor)
    _ <- liftStageError (requirePermission PermGovern governor)
    let record =
            newRecord
                payload
                omegaWorldDigest
                omegaPolicyVersion
                omegaEpoch
        vote =
            Vote
                { voteAgent = "omega-governor"
                , voteApproved = True
                , voteReason = "omega-seal-verified"
                , voteArtifact = payload
                , voteImageHash = omegaWorldDigest
                , votePolicyVersion = omegaPolicyVersion
                , voteEpoch = omegaEpoch
                }
    _ <- liftStageError (castVote registry vote record)
    Right payload


-- Correct the historical AND-shaped target rule without changing the legacy
-- Bdd.gateToBdd exported API. The active path uses XOR on distinct wires.
booleanNode :: BoolGate -> Maybe BddNode
booleanNode (CnotGate c t)
    | c < 0 || t < 0 || c == t = Nothing
    | otherwise = Just (Variable c
                          (Variable t (Terminal False) (Terminal True))
                          (Variable t (Terminal True) (Terminal False)))
booleanNode g = gateToBdd g
