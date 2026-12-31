-- | Deliberately FALSE refinement claims.
--
-- Each of falseClaimA..E asserts {v:Bool | v} (the value is
-- True) for a value that is actually False. Liquid Haskell
-- MUST report each as UNSAFE (rejected). If any of them is
-- reported SAFE, the verifier has failed to check the claim
-- and that is a verifier failure, to be reported plainly.
--
-- trueClaim asserts {v:Bool | v} for a value that IS True;
-- it must be SAFE, proving the verifier distinguishes true
-- claims from false ones.
--
-- This is DIFFERENT from the five controls in OmegaRank.hs,
-- which correctly assert {v:Bool | not v} for values that
-- ARE False (a bad seal IS rejected, etc.) and are therefore
-- verified SAFE. Do not conflate the two sets.
--
-- Base only. No new dependencies.
module OmegaFalseClaims where

import OmegaNonRecursive (omegaCore, omegaRelease, stageOK)
import OmegaRank (edgeOK)

-- | (a) stageOK True True False is False, not True.
{-@ falseClaimA :: {v:Bool | v} @-}
falseClaimA :: Bool
falseClaimA =
    stageOK True True False

-- | (b) omegaCore with governance=False is False, not True.
{-@ falseClaimB :: {v:Bool | v} @-}
falseClaimB :: Bool
falseClaimB =
    omegaCore
      True True True True
      True True True True
      True True False

-- | (c) omegaRelease True False is False, not True.
{-@ falseClaimC :: {v:Bool | v} @-}
falseClaimC :: Bool
falseClaimC =
    omegaRelease True False

-- | (d) edgeOK 5 5 is False (a self-edge is not well-formed),
-- not True.
{-@ falseClaimD :: {v:Bool | v} @-}
falseClaimD :: Bool
falseClaimD =
    edgeOK 5 5

-- | (e) edgeOK 8 3 is False (a backward edge is not
-- well-formed), not True.
{-@ falseClaimE :: {v:Bool | v} @-}
falseClaimE :: Bool
falseClaimE =
    edgeOK 8 3

-- | TRUE control: stageOK True True True IS True, so this
-- must be SAFE.
{-@ trueClaim :: {v:Bool | v} @-}
trueClaim :: Bool
trueClaim =
    stageOK True True True
