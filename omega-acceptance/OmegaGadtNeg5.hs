{-# LANGUAGE DataKinds #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE KindSignatures #-}
-- | GHC NEGATIVE CONTROL 5 (of 6): backward.
-- Claims Edge 'Governed 'Raw. S12 is Edge 'Governed
-- 'Exported, so this must FAIL to compile.
module OmegaGadtNeg5 where

import OmegaCompiler (Edge (..), Phase (..))

badGovRaw :: Edge 'Governed 'Raw
badGovRaw = S12
