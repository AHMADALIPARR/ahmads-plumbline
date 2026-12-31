-- ════════════════════════════════════════════════════════════════
-- GOVERNANCE — Government roles (port of the Rust utqc-agent
-- crate, pinned head 1071e10), integrated with the existing
-- SNAKLTALK VortexAgent hats/roles/capabilities.
--
-- Roles: Compiler, Verifier, Releaser, Governor.
--
-- CORRECTIONS to the Rust source (documented, not hidden):
-- * Rust `AgentGovernance::register` pushes blindly; duplicate
--   identities are allowed. Here registration rejects a
--   duplicate identity (DUPLICATE_AGENT).
-- * Rust `collect_votes` AUTOMATICALLY generates approval votes
--   from role membership (Governor/Releaser, or anyone holding
--   the "release" string). Here votes are NEVER auto-generated:
--   an agent must explicitly cast a vote, and the vote is
--   recorded with the agent's identity. Role membership alone
--   approves nothing.
-- * Rust permissions are unrestricted strings (`Vec<String>`).
--   Here permissions are a typed enumeration.
-- * Rust `GovernanceRecord::add_vote` has no duplicate-vote,
--   unauthorized-voter, or stale-permission check. Here
--   `castVote` rejects all three.
-- * Rust `is_approved` is majority-only. Here approval also
--   requires the mathematical obligations to be satisfied and
--   no constitutional restriction to be active; a majority
--   cannot override an unsatisfied obligation
--   (DEADLOCK_OVERRIDE).
-- * Each approval is bound to the exact artifact, world image
--   hash, policy version and world epoch (the Rust record
--   binds only the artifact name).
--
-- Separation of powers: Compiler constructs artifacts,
-- Verifier evaluates actual evidence, Governor administers
-- authorized policy, Releaser authorizes permitted release,
-- Plumbline enforces the resulting decisions. No agent may
-- manufacture its own verification evidence.
--
-- Base only. No new dependencies.
-- ════════════════════════════════════════════════════════════════
module Governance where

-- ════════════════════════════════════════════════════════════════
-- ROLES AND TYPED PERMISSIONS
-- ════════════════════════════════════════════════════════════════

data AgentRole
    = Compiler
    | Verifier
    | Releaser
    | Governor
    deriving (Show, Eq)

-- | Typed permissions. No unrestricted strings: a permission
-- is one of these constructors, and each operation names the
-- permission it requires.
data Permission
    = PermCompile
    | PermVerify
    | PermRelease
    | PermGovern
    | PermAmendPolicy
    | PermSeal
    | PermVote
    deriving (Show, Eq)

-- | The permission a role carries by default. A role does not
-- imply the others: a Compiler cannot release, a Releaser
-- cannot govern, a Verifier cannot compile.
rolePermissions :: AgentRole -> [Permission]
rolePermissions Compiler = [PermCompile, PermVote]
rolePermissions Verifier = [PermVerify, PermVote]
rolePermissions Releaser = [PermRelease, PermVote]
rolePermissions Governor = [PermGovern, PermAmendPolicy, PermVote, PermSeal]

-- ════════════════════════════════════════════════════════════════
-- AGENT IDENTITY
-- ════════════════════════════════════════════════════════════════

-- | An agent identity: name, role (the SNAKLTALK hat), the
-- permissions it holds, the world epoch at which its
-- authority was granted, and the epoch at which it expires
-- (stale permissions are rejected).
data AgentIdentity = AgentIdentity
    { agentName :: String
    , agentRole :: AgentRole
    , agentPermissions :: [Permission]
    , agentGrantedEpoch :: Int
    , agentExpiresEpoch :: Int
    } deriving (Show, Eq)

-- | The registry of agents. An association list (base only).
type AgentRegistry = [AgentIdentity]

lookupAgent :: String -> AgentRegistry -> Maybe AgentIdentity
lookupAgent _ [] = Nothing
lookupAgent n (a : as)
    | agentName a == n = Just a
    | otherwise = lookupAgent n as

-- | Register an agent. Rejects a duplicate identity
-- (DUPLICATE_AGENT). The permissions granted must be a subset
-- of the role's permissions (a Compiler cannot be handed
-- PermRelease at registration).
registerAgent :: AgentIdentity -> AgentRegistry -> Either String AgentRegistry
registerAgent a reg =
    case lookupAgent (agentName a) reg of
      Just _ -> Left ("DUPLICATE_AGENT: identity already registered: " ++ agentName a)
      Nothing
        | all (`elem` rolePermissions (agentRole a)) (agentPermissions a) ->
            Right (a : reg)
        | otherwise ->
            Left ("UNAUTHORIZED_VOTE: permissions exceed the role: " ++ agentName a)

-- | An agent's authority is valid only while the current
-- world epoch is within [granted, expires). A vote or
-- operation at an epoch outside that window is
-- EXPIRED_AUTHORITY.
requireAuthorityValid :: Int -> AgentIdentity -> Either String ()
requireAuthorityValid epoch a
    | epoch < agentGrantedEpoch a = Left ("EXPIRED_AUTHORITY: authority not yet granted for " ++ agentName a)
    | epoch > agentExpiresEpoch a = Left ("EXPIRED_AUTHORITY: authority expired for " ++ agentName a)
    | otherwise = Right ()

requirePermission :: Permission -> AgentIdentity -> Either String ()
requirePermission p a
    | p `elem` agentPermissions a = Right ()
    | otherwise = Left ("UNAUTHORIZED_VOTE: agent lacks permission: " ++ agentName a)

-- ════════════════════════════════════════════════════════════════
-- VOTES AND GOVERNANCE RECORDS
-- ════════════════════════════════════════════════════════════════

-- | A vote, bound to the exact artifact, world image hash,
-- policy version and world epoch it approves. A vote for a
-- different artifact, image, policy or epoch does not count
-- for this record.
data Vote = Vote
    { voteAgent :: String
    , voteApproved :: Bool
    , voteReason :: String
    , voteArtifact :: String
    , voteImageHash :: String
    , votePolicyVersion :: Int
    , voteEpoch :: Int
    } deriving (Show, Eq)

-- | A governance record for one artifact release. `recordObligations`
-- is True only when the mathematical obligations for the
-- artifact are satisfied (verified by the Verifier from actual
-- evidence, not by vote). `recordConstitutionalOk` is True only
-- when no constitutional restriction is active.
data GovernanceRecord = GovernanceRecord
    { recordArtifact :: String
    , recordImageHash :: String
    , recordPolicyVersion :: Int
    , recordEpoch :: Int
    , recordVotes :: [Vote]
    , recordObligations :: Bool
    , recordConstitutionalOk :: Bool
    } deriving (Show, Eq)

newRecord :: String -> String -> Int -> Int -> GovernanceRecord
newRecord artifact imageHash pv epoch = GovernanceRecord
    { recordArtifact = artifact
    , recordImageHash = imageHash
    , recordPolicyVersion = pv
    , recordEpoch = epoch
    , recordVotes = []
    , recordObligations = False
    , recordConstitutionalOk = True
    }

-- | Cast a vote. Rejects: duplicate vote (DUPLICATE_VOTE),
-- an unregistered voter or a voter without PermVote
-- (UNAUTHORIZED_VOTE), a voter whose authority is stale at
-- this epoch (EXPIRED_AUTHORITY), and a vote bound to a
-- different artifact/image/policy/epoch than the record.
castVote :: AgentRegistry -> Vote -> GovernanceRecord -> Either String GovernanceRecord
castVote reg v rec = do
    a <- case lookupAgent (voteAgent v) reg of
           Nothing -> Left ("UNAUTHORIZED_VOTE: unregistered voter: " ++ voteAgent v)
           Just x -> Right x
    requireAuthorityValid (recordEpoch rec) a
    requirePermission PermVote a
    case [ x | x <- recordVotes rec, voteAgent x == voteAgent v ] of
      (_ : _) -> Left ("DUPLICATE_VOTE: agent already voted: " ++ voteAgent v)
      [] -> Right ()
    case ( voteArtifact v == recordArtifact rec
         , voteImageHash v == recordImageHash rec
         , votePolicyVersion v == recordPolicyVersion rec
         , voteEpoch v == recordEpoch rec ) of
      (True, True, True, True) -> Right rec { recordVotes = v : recordVotes rec }
      _ -> Left "UNAUTHORIZED_VOTE: vote is not bound to this artifact, image, policy version and epoch"

-- | Set the obligations flag. Only a Verifier (presenting
-- PermVerify) may set it, and only from actual evidence
-- (the caller passes the evidence verdict). A Compiler or
-- Releaser setting it is SELF_CERTIFICATION.
setObligations :: AgentRegistry -> String -> Int -> Bool -> GovernanceRecord -> Either String GovernanceRecord
setObligations reg name epoch satisfied rec = do
    a <- case lookupAgent name reg of
           Nothing -> Left ("UNAUTHORIZED_VOTE: unregistered agent: " ++ name)
           Just x -> Right x
    requireAuthorityValid epoch a
    case agentRole a of
      Verifier -> do
        requirePermission PermVerify a
        Right rec { recordObligations = satisfied }
      _ -> Left "SELF_CERTIFICATION: only a Verifier may set the obligations verdict"

-- | Approval requires ALL of: a strict majority of the votes
-- cast approve, the mathematical obligations are satisfied,
-- and no constitutional restriction is active. A majority
-- alone does not override an unsatisfied obligation
-- (DEADLOCK_OVERRIDE) or a constitutional restriction.
isApproved :: GovernanceRecord -> Either String Bool
isApproved rec
    | not (recordObligations rec) =
        Left "DEADLOCK_OVERRIDE: majority cannot override an unsatisfied mathematical obligation"
    | not (recordConstitutionalOk rec) =
        Left "CONSTITUTIONAL_VIOLATION: a constitutional restriction is active"
    | null (recordVotes rec) = Right False
    | otherwise =
        let approved = length [ v | v <- recordVotes rec, voteApproved v ]
            total = length (recordVotes rec)
        in Right (approved * 2 > total)
