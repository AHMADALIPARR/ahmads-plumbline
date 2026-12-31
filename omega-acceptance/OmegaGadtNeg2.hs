{-# LANGUAGE DataKinds #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE KindSignatures #-}
-- | GHC NEGATIVE CONTROL 2 (of 6): self-edge.
-- Claims Edge 'Sealed 'Sealed. S11 is Edge 'Sealed 'Governed,
-- so this must FAIL to compile.
module OmegaGadtNeg2 where

import OmegaCompiler (Edge (..), Phase (..))

badSelf :: Edge 'Sealed 'Sealed
badSelf = S11
