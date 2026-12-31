{-# LANGUAGE DataKinds #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE KindSignatures #-}
-- | GHC NEGATIVE CONTROL 6 (of 6): self-loop STAGE.
-- Claims a Stage 'Linear 'Linear, i.e. a stage whose Edge
-- is 'Linear 'Linear. S10 is Edge 'Linear 'Sealed, so
-- this must FAIL to compile. (linearCheck is also the wrong
-- function type for this Stage; the Edge mismatch alone
-- fails it.)
module OmegaGadtNeg6 where

import OmegaCompiler (Edge (..), Phase (..), Stage (..), linearCheck)

badStage :: Stage 'Linear 'Linear
badStage = Stage S10 linearCheck
