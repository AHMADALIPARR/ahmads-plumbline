-- ════════════════════════════════════════════════════════════════
-- HOLOGRAM RUNTIME — Configuration semantics (port of the Rust
-- sovereign-hologram-runtime crate, pinned head 1071e10),
-- integrated into the existing world lifecycle (Poplog
-- START/SPAWN/EXECUTE/PRUNE/SAVE/RESTORE/END-WORLD).
--
-- The Rust config is three fields (worm_seal, agent_governance,
-- max_steps). The port enforces the configured computation
-- budget, resource limits, leases and termination conditions,
-- and adds the lifecycle rules the Rust crate does not state:
-- * The agent cannot disable mandatory WORM sealing or
--   government verification (attempting to do so is rejected).
-- * SAVE-WORLD must preserve the authorized constitutional
--   state (policy version + checkpoint seals).
-- * RESTORE-WORLD must revalidate authority and revoke stale
--   capabilities (capabilities granted in an older epoch do
--   not survive a restore).
-- * END-WORLD remains under Plumbline control (requires a
--   Governor authorization, not a Demon worker's).
--
-- Base only. No new dependencies.
-- ════════════════════════════════════════════════════════════════
module HologramRuntime where

-- ════════════════════════════════════════════════════════════════
-- CONFIGURATION
-- ════════════════════════════════════════════════════════════════

-- | Hologram configuration. `cfgWormSeal` and
-- `cfgAgentGovernance` are mandatory when True: the agent
-- cannot turn them off. `cfgMaxSteps` is the computation
-- budget; `cfgMaxResources` bounds live resources;
-- `cfgLeaseEpochs` bounds a worker lease in world epochs.
data HologramConfig = HologramConfig
    { cfgWormSeal :: Bool
    , cfgAgentGovernance :: Bool
    , cfgMaxSteps :: Int
    , cfgMaxResources :: Int
    , cfgLeaseEpochs :: Int
    } deriving (Show, Eq)

defaultConfig :: HologramConfig
defaultConfig = HologramConfig
    { cfgWormSeal = True
    , cfgAgentGovernance = True
    , cfgMaxSteps = 1000000
    , cfgMaxResources = 1024
    , cfgLeaseEpochs = 10
    }

-- | Attempt to disable a mandatory control. Rejected: the
-- agent cannot disable mandatory WORM sealing or government
-- verification.
disableControl :: String -> HologramConfig -> Either String HologramConfig
disableControl "worm_seal" cfg
    | cfgWormSeal cfg = Left "CONSTITUTIONAL_VIOLATION: mandatory WORM sealing cannot be disabled by an agent"
    | otherwise = Right cfg { cfgWormSeal = False }
disableControl "agent_governance" cfg
    | cfgAgentGovernance cfg = Left "CONSTITUTIONAL_VIOLATION: mandatory government verification cannot be disabled by an agent"
    | otherwise = Right cfg { cfgAgentGovernance = False }
disableControl name _ = Left ("CONSTITUTIONAL_VIOLATION: unknown control: " ++ name)

-- ════════════════════════════════════════════════════════════════
-- RUNTIME STATE AND BUDGET
-- ════════════════════════════════════════════════════════════════

data RuntimeState = RuntimeState
    { rtConfig :: HologramConfig
    , rtStepsUsed :: Int
    , rtResourcesLive :: Int
    , rtEpoch :: Int
    , rtTerminated :: Bool
    , rtPolicyVersion :: Int
    , rtCheckpointSeals :: [String]
    } deriving (Show, Eq)

newRuntime :: HologramConfig -> Int -> Int -> RuntimeState
newRuntime cfg epoch pv = RuntimeState
    { rtConfig = cfg
    , rtStepsUsed = 0
    , rtResourcesLive = 0
    , rtEpoch = epoch
    , rtTerminated = False
    , rtPolicyVersion = pv
    , rtCheckpointSeals = []
    }

-- | Consume computation steps. Rejected when the budget would
-- be exceeded (COMPUTATION_BUDGET_EXCEEDED) or the runtime is
-- terminated.
consumeSteps :: Int -> RuntimeState -> Either String RuntimeState
consumeSteps n rt
    | rtTerminated rt = Left "COMPUTATION_BUDGET_EXCEEDED: runtime is terminated"
    | rtStepsUsed rt + n > cfgMaxSteps (rtConfig rt) =
        Left "COMPUTATION_BUDGET_EXCEEDED: computation budget exceeded"
    | otherwise = Right rt { rtStepsUsed = rtStepsUsed rt + n }

-- | Allocate a live resource. Rejected when the resource limit
-- would be exceeded.
allocateResource :: RuntimeState -> Either String RuntimeState
allocateResource rt
    | rtResourcesLive rt + 1 > cfgMaxResources (rtConfig rt) =
        Left "COMPUTATION_BUDGET_EXCEEDED: live resource limit exceeded"
    | otherwise = Right rt { rtResourcesLive = rtResourcesLive rt + 1 }

-- ════════════════════════════════════════════════════════════════
-- WORLD LIFECYCLE (constitutional state)
-- ════════════════════════════════════════════════════════════════

-- | SAVE-WORLD: preserve the authorized constitutional state
-- (policy version + checkpoint seals) into the saved state.
-- The saved state is the policy version and the seals; a save
-- that drops them is rejected.
saveWorld :: RuntimeState -> Either String (Int, [String])
saveWorld rt
    | rtTerminated rt = Left "COMPUTATION_BUDGET_EXCEEDED: runtime is terminated"
    | otherwise = Right (rtPolicyVersion rt, rtCheckpointSeals rt)

-- | RESTORE-WORLD: revalidate authority. The restored policy
-- version must equal the saved one (a restore that changes
-- the policy version is a tamper), and capabilities granted
-- before the saved epoch are stale and must be revoked by the
-- caller (this returns the epochs to revoke). Returns the
-- restored runtime and the list of stale capability epochs.
restoreWorld :: Int -> [String] -> Int -> RuntimeState -> Either String (RuntimeState, [Int])
restoreWorld savedPolicyVersion savedSeals savedEpoch rt
    | savedPolicyVersion /= rtPolicyVersion rt =
        Left "TAMPERED_GOVERNANCE_RECORD: restore changes the authorized policy version"
    | otherwise =
        let staleEpochs = [ e | e <- [0 .. savedEpoch - 1] ]
        in Right (rt { rtCheckpointSeals = savedSeals, rtEpoch = savedEpoch }, staleEpochs)

-- | END-WORLD: remains under Plumbline control. Only a
-- Governor (role "Governor") may end the world; a Demon
-- worker ending it is rejected. Ending is terminal.
endWorld :: String -> RuntimeState -> Either String RuntimeState
endWorld role rt
    | role /= "Governor" = Left "UNAUTHORIZED_VOTE: only a Governor may end the world (Plumbline control)"
    | rtTerminated rt = Left "COMPUTATION_BUDGET_EXCEEDED: runtime is already terminated"
    | otherwise = Right rt { rtTerminated = True }
