-- | Rank and acyclicity for the Omega compiler DAG, and the
-- Liquid Haskell negative controls.
--
-- The rank / edgeOK definitions and the five negative controls
-- are the user's spec, used verbatim. The negative controls
-- import the acceptance predicates from OmegaNonRecursive.
-- Base only. No new dependencies.
module OmegaRank where

import OmegaNonRecursive (omegaCore, omegaRelease, stageOK)

-- | A topological rank. The twelve transitions S1..S12 move
-- from rank 0 (Raw) to rank 12 (Exported).
{-@ type Rank = {v:Int | 0 <= v && v <= 12} @-}

-- | An edge is well-formed only when it advances to a strictly
-- higher rank. The invariant for the whole DAG is:
-- forall (u,v) in E, r(u) < r(v).
{-@ edgeOK :: source:Rank
           -> target:Rank
           -> {v:Bool | v <=> (source < target)}
  @-}
edgeOK :: Int -> Int -> Bool
edgeOK source target =
    source < target

-- ── Liquid Haskell negative controls (user's, verbatim) ──
{-@ rejectBadSeal :: {v:Bool | not v} @-}
rejectBadSeal :: Bool
rejectBadSeal =
    stageOK True True False
{-@ rejectMissingGovernance :: {v:Bool | not v} @-}
rejectMissingGovernance :: Bool
rejectMissingGovernance =
    omegaCore
      True True True True
      True True True True
      True True False
{-@ rejectMissingPaper :: {v:Bool | not v} @-}
rejectMissingPaper :: Bool
rejectMissingPaper =
    omegaRelease True False
{-@ rejectSelfEdge :: {v:Bool | not v} @-}
rejectSelfEdge :: Bool
rejectSelfEdge =
    edgeOK 5 5
{-@ rejectBackwardEdge :: {v:Bool | not v} @-}
rejectBackwardEdge :: Bool
rejectBackwardEdge =
    edgeOK 8 3
