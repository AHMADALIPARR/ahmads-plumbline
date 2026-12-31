-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
import Control.Monad (unless)
import Governance
import SovereignCovenant
import System.Exit (exitFailure)

main :: IO ()
main = do
  let agent = AgentIdentity "a" Governor [PermVote] 0 10
      verifier = AgentIdentity "v" Verifier [PermVerify] 0 10
      rec = newRecord "artifact" "image" 1 11
      vote = Vote "a" True "fixture" "artifact" "image" 1 11
      validRec = rec { recordEpoch = 5 }
      validVote = vote { voteEpoch = 5 }
      voted = castVote [agent] validVote validRec
      full = Covenant 1 True [makeEvidence c 1 "synthetic-audit-fixture" | c <- allCommitments]
      checks =
        [ ("C2_NO_AUTOVOTES", null (recordVotes (newRecord "artifact" "image" 1 0)))
        , ("C3_DUPLICATE_REG", isLeft (registerAgent agent [agent]))
        , ("C4_DUPLICATE_VOTE", isLeft (voted >>= castVote [agent] validVote))
        , ("C4_UNREGISTERED", isLeft (castVote [] validVote validRec))
        , ("C4_STALE_VOTE", isLeft (castVote [agent] vote rec))
        , ("C4_WRONG_RECORD", isLeft (castVote [agent] vote validRec))
        , ("C4_EXPIRATION_EQUALITY_ACCEPTED", requireAuthorityValid 10 agent == Right ())
        , ("C5_MAJORITY_ALONE_REJECTED", isLeft (voted >>= isApproved))
        , ("C5_BOOL_SUFFICIENT", (voted >>= setObligations [verifier] "v" 5 True >>= isApproved) == Right True)
        , ("C5_MISMATCHED_RECORD_EPOCH_ACCEPTED", fmap recordObligations (setObligations [verifier] "v" 5 True rec) == Right True)
        , ("C6_ROLE_CROSS_PERMISSION_REJECTED", isLeft (registerAgent (agent { agentRole = Compiler, agentPermissions = [PermRelease] }) []))
        , ("C12_EMPTY_REJECTED", isLeft (verifyCovenant (Covenant 1 True [])))
        , ("C12_SYNTHETIC_DESCRIPTION_ACCEPTED", verifyCovenant full == Right ())
        , ("C12_FALSE_EXTERNAL_REJECTED", isLeft (verifyCovenant (full {covenantExternal=False})))
        , ("C12_MATCHED_CALLER_TOKENS_ACCEPTED", fmap covenantVersion (amendPolicy "fixture" "fixture" 2 full) == Right 2)
        , ("C12_AMEND_RESET", fmap covenantEvidence (amendPolicy "fixture" "fixture" 2 full) == Right [])
        , ("C12_STALE_EVIDENCE_REJECTED", isLeft (verifyCovenant (full {covenantVersion=2})))
        ]
  mapM_ (\(key, pass) -> putStrLn (key ++ "\t" ++ show pass)) checks
  unless (all snd checks) exitFailure

isLeft :: Either a b -> Bool
isLeft (Left _) = True
isLeft (Right _) = False
