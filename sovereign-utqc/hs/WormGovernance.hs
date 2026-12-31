-- ════════════════════════════════════════════════════════════════
-- WORM GOVERNANCE — Constitutional history (port of the Rust
-- utqc-worm crate's seal/chain semantics, pinned head 1071e10),
-- built on the existing native SHA-256 implementation and the
-- corrected ERRANT-GGML WORM chain.
--
-- CORRECTION to the Rust source (documented, not hidden):
-- Rust `WormSeal::verify` computes the expected hash and then
-- NEVER compares it: it returns `self.hash.len() == 64`. Any
-- 64-hex-character string verifies, forged or not. Worse,
-- `seal()` hashes `label:payload:steps` while `verify()`
-- recomputes over `label:artifact:steps` (a different string),
-- so even a comparison would fail for genuine seals. This
-- port does NOT reproduce that defect: `verifyCheckpoint`
-- recomputes the seal from the checkpoint's own canonical
-- encoding and requires an exact match, and `verifyChain`
-- requires each checkpoint to bind its predecessor's seal.
--
-- Every governance checkpoint binds all eleven fields:
-- WORLD_IMAGE_HASH, PREVIOUS_SEAL, POLICY_VERSION,
-- AGENT_IDENTITY, CAPABILITY_STATE, PROPOSAL, VOTES,
-- EXECUTION_EVIDENCE, VERIFICATION_EVIDENCE,
-- OUTSTANDING_OBLIGATIONS, WORLD_EPOCH.
--
-- A hash is not an image: the checkpoint binds the world
-- image hash AND the image reference (a recoverable world
-- image, or a verified reconstruction chain). A checkpoint
-- whose image cannot be recovered or reconstructed is
-- FORGED_WORLD_IMAGE.
--
-- Framing is the ERRANT-GGML canonical framing
-- (<decimal length>:<field>), so no whitespace parsing
-- ambiguity exists.
--
-- Base only. Reuses the native SEDP-002 SHA-256 (no copy).
-- ════════════════════════════════════════════════════════════════
module WormGovernance where

import Sha256 (sha256Hex)
import Data.Char (ord)

-- ════════════════════════════════════════════════════════════════
-- CANONICAL FRAMING (ERRANT-GGML)
-- ════════════════════════════════════════════════════════════════

-- | Frame one field as <decimal length>:<field>.
frameField :: String -> String
frameField f = show (length f) ++ ":" ++ f

-- | Parse one framed field from the front of a string.
-- Returns the field and the remainder, or Nothing.
unframeField :: String -> Maybe (String, String)
unframeField s =
    case break (== ':') s of
      (digits, ':' : rest)
        | all (`elem` "0123456789") digits && not (null digits) ->
            let n = read digits :: Int
            in if length rest >= n
               then Just (take n rest, drop n rest)
               else Nothing
      _ -> Nothing

-- ════════════════════════════════════════════════════════════════
-- GOVERNANCE CHECKPOINT
-- ════════════════════════════════════════════════════════════════

-- | A governance checkpoint. All eleven fields are bound by
-- the seal. `checkpointImageRef` names the recoverable world
-- image (or a verified reconstruction chain); the hash alone
-- is not the image.
data GovernanceCheckpoint = GovernanceCheckpoint
    { cpWorldImageHash :: String
    , cpImageRef :: String
    , cpPreviousSeal :: String
    , cpPolicyVersion :: Int
    , cpAgentIdentity :: String
    , cpCapabilityState :: String
    , cpProposal :: String
    , cpVotes :: String
    , cpExecutionEvidence :: String
    , cpVerificationEvidence :: String
    , cpOutstandingObligations :: String
    , cpWorldEpoch :: Int
    , cpSeal :: String
    } deriving (Show, Eq)

-- | The canonical encoding of a checkpoint (without its seal):
-- the eleven bound fields, length-prefixed, in fixed order.
canonicalCheckpoint :: GovernanceCheckpoint -> String
canonicalCheckpoint cp = concatMap frameField
    [ cpWorldImageHash cp
    , cpImageRef cp
    , cpPreviousSeal cp
    , show (cpPolicyVersion cp)
    , cpAgentIdentity cp
    , cpCapabilityState cp
    , cpProposal cp
    , cpVotes cp
    , cpExecutionEvidence cp
    , cpVerificationEvidence cp
    , cpOutstandingObligations cp
    , show (cpWorldEpoch cp)
    ]

checkpointSeal :: GovernanceCheckpoint -> String
checkpointSeal cp = sha256Hex (map ord (canonicalCheckpoint cp))

-- | Seal a checkpoint: compute its seal from the canonical
-- encoding. The caller supplies the eleven fields and the
-- previous seal; the seal is derived, not asserted.
sealCheckpoint :: GovernanceCheckpoint -> GovernanceCheckpoint
sealCheckpoint cp = cp { cpSeal = checkpointSeal cp }

-- | Verify a checkpoint: recompute the seal from the
-- checkpoint's own fields and require an exact match. A
-- checkpoint whose seal does not recompute is
-- TAMPERED_GOVERNANCE_RECORD. (This is the correction: the
-- Rust verify only checked the hash length.)
verifyCheckpoint :: GovernanceCheckpoint -> Either String ()
verifyCheckpoint cp
    | cpSeal cp == checkpointSeal cp = Right ()
    | otherwise = Left "TAMPERED_GOVERNANCE_RECORD: checkpoint seal does not recompute from its fields"

-- | Verify a chain of checkpoints: each checkpoint must verify
-- on its own, and each checkpoint's previous-seal must equal
-- the preceding checkpoint's seal (the genesis checkpoint's
-- previous-seal is the empty string).
verifyChain :: [GovernanceCheckpoint] -> Either String ()
verifyChain [] = Right ()
verifyChain (first : rest) = do
    verifyCheckpoint first
    case cpPreviousSeal first of
      "" -> go (cpSeal first) rest
      _ -> Left "TAMPERED_GOVERNANCE_RECORD: genesis checkpoint must have an empty previous seal"
  where
    go _ [] = Right ()
    go prevSeal (cp : cps) = do
        verifyCheckpoint cp
        case cpPreviousSeal cp == prevSeal of
          True -> go (cpSeal cp) cps
          False -> Left "TAMPERED_GOVERNANCE_RECORD: checkpoint does not bind its predecessor's seal"

-- | A world image is recoverable if its hash matches the
-- checkpoint's bound image hash AND the image reference is
-- non-empty (a stored image or a verified reconstruction
-- chain). A checkpoint whose image cannot be recovered is
-- FORGED_WORLD_IMAGE.
verifyImageRecoverable :: String -> GovernanceCheckpoint -> Either String ()
verifyImageRecoverable actualImageHash cp
    | null (cpImageRef cp) = Left "FORGED_WORLD_IMAGE: checkpoint has no recoverable image reference"
    | actualImageHash == cpWorldImageHash cp = Right ()
    | otherwise = Left "FORGED_WORLD_IMAGE: world image hash does not match the checkpoint"
