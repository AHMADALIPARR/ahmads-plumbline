-- ════════════════════════════════════════════════════════════════
-- SOVEREIGN COVENANT — Constitutional authority (port of the
-- Rust sovereign-covenant crate, pinned head 1071e10).
--
-- The five commitments are LOCAL_FIRST, NON_SURVEILLANCE,
-- DATA_MINIMIZATION, USER_CONTROL, TRANSPARENCY.
--
-- CORRECTIONS to the Rust source (documented, not hidden):
-- * Rust `SovereigntyCovenant::verify` ANDs five booleans. A
--   struct with all flags true by default verifies True with
--   no evidence at all. Here a commitment counts only when it
--   carries compliance evidence (a SHA-256 seal over the
--   evidence text). Missing compliance evidence does NOT
--   evaluate to True.
-- * Rust has no policy version and no amendment control. Here
--   the policy is externally controlled: it carries a version,
--   and only an external amendment authority (a Governor
--   presenting the amendment capability) can change it. A
--   Demon worker cannot amend it autonomously.
--
-- Base only. Reuses the native SEDP-002 SHA-256 (no copy).
-- ════════════════════════════════════════════════════════════════
module SovereignCovenant where

import Sha256 (sha256Hex)
import Data.Char (ord)

-- ════════════════════════════════════════════════════════════════
-- COMMITMENTS
-- ════════════════════════════════════════════════════════════════

data Commitment
    = LocalFirst
    | NonSurveillance
    | DataMinimization
    | UserControl
    | Transparency
    deriving (Show, Eq, Enum, Bounded)

allCommitments :: [Commitment]
allCommitments = [minBound .. maxBound]

commitmentName :: Commitment -> String
commitmentName LocalFirst = "LOCAL_FIRST"
commitmentName NonSurveillance = "NON_SURVEILLANCE"
commitmentName DataMinimization = "DATA_MINIMIZATION"
commitmentName UserControl = "USER_CONTROL"
commitmentName Transparency = "TRANSPARENCY"

-- ════════════════════════════════════════════════════════════════
-- COMPLIANCE EVIDENCE
-- ════════════════════════════════════════════════════════════════

-- | Compliance evidence for one commitment: the commitment, a
-- human-readable evidence description, and the SHA-256 seal
-- over the canonical (commitment, policy version, evidence)
-- encoding. A commitment without a sealed evidence record
-- does not count.
data ComplianceEvidence = ComplianceEvidence
    { evCommitment :: Commitment
    , evPolicyVersion :: Int
    , evDescription :: String
    , evSeal :: String
    } deriving (Show, Eq)

evidenceSeal :: Commitment -> Int -> String -> String
evidenceSeal c pv desc =
    sha256Hex (map ord (commitmentName c ++ "|" ++ show pv ++ "|" ++ desc))

makeEvidence :: Commitment -> Int -> String -> ComplianceEvidence
makeEvidence c pv desc = ComplianceEvidence
    { evCommitment = c
    , evPolicyVersion = pv
    , evDescription = desc
    , evSeal = evidenceSeal c pv desc
    }

-- | Verify one evidence record: the seal must recompute from
-- the commitment, policy version and description. A record
-- whose seal does not recompute is forged evidence.
verifyEvidence :: ComplianceEvidence -> Either String ()
verifyEvidence ev
    | evSeal ev == evidenceSeal (evCommitment ev) (evPolicyVersion ev) (evDescription ev) = Right ()
    | otherwise = Left ("FORGED_COMPLIANCE_EVIDENCE: seal does not recompute for " ++ commitmentName (evCommitment ev))

-- ════════════════════════════════════════════════════════════════
-- COVENANT (externally controlled policy)
-- ════════════════════════════════════════════════════════════════

-- | A covenant is a policy version plus the compliance
-- evidence held for it. The policy is externally controlled:
-- `covenantExternal` records that the policy text and version
-- come from outside the Demon worker (the user / the
-- constitutional authority), not from the worker itself.
data Covenant = Covenant
    { covenantVersion :: Int
    , covenantExternal :: Bool
    , covenantEvidence :: [ComplianceEvidence]
    } deriving (Show, Eq)

-- | Verify the covenant. Every one of the five commitments
-- must have a sealed, verified evidence record at the current
-- policy version. Missing evidence for any commitment is a
-- CONSTITUTIONAL_VIOLATION, not a pass.
verifyCovenant :: Covenant -> Either String ()
verifyCovenant cov = do
    case covenantExternal cov of
      True -> Right ()
      False -> Left "CONSTITUTIONAL_VIOLATION: policy is not externally controlled"
    mapM_ requireCommitment allCommitments
  where
    requireCommitment c =
        case [ ev | ev <- covenantEvidence cov
                  , evCommitment ev == c
                  , evPolicyVersion ev == covenantVersion cov ] of
          [] -> Left ("CONSTITUTIONAL_VIOLATION: missing compliance evidence for " ++ commitmentName c)
          (ev : _) -> verifyEvidence ev

-- | Amend the policy version. Only an external amendment
-- authority may do this: the caller must present the
-- amendment capability token AND the policy must be
-- externally controlled. A Demon worker presenting its own
-- token (or no token) is UNAUTHORIZED_POLICY_AMENDMENT.
-- The new version must be strictly greater (no rollback).
amendPolicy :: String -> String -> Int -> Covenant -> Either String Covenant
amendPolicy amendmentCapability expectedCapability newVersion cov
    | amendmentCapability /= expectedCapability =
        Left "UNAUTHORIZED_POLICY_AMENDMENT: amendment capability does not match the external authority"
    | not (covenantExternal cov) =
        Left "UNAUTHORIZED_POLICY_AMENDMENT: policy is not externally controlled"
    | newVersion <= covenantVersion cov =
        Left "UNAUTHORIZED_POLICY_AMENDMENT: new policy version must be strictly greater (no rollback)"
    | otherwise = Right cov { covenantVersion = newVersion, covenantEvidence = [] }
    -- Evidence does not carry across a version change: the new
    -- version must earn its own compliance evidence.

-- | The covenant text (preserved from the Rust COVENANT_TEXT,
-- abridged to the five commitments; the full text is in the
-- source crate).
covenantText :: String
covenantText = unlines
    [ "SOVEREIGN BY DESIGN"
    , "Local First: local computation, storage, and verification are the default."
    , "Non-Surveillance: no behavioral telemetry by default."
    , "Data Minimization: collect only what is strictly necessary."
    , "User Control: the user controls their data, state, and execution environment."
    , "Transparency: behavior must be inspectable."
    , "Enforcement: this covenant is enforced by architecture, not by aspiration."
    ]
