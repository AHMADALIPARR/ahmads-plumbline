{-# LANGUAGE DataKinds #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE KindSignatures #-}
-- | GHC NEGATIVE CONTROL 4 (of 6): backward across the whole
-- pipeline. Claims Edge 'Exported 'Raw. S12 is Edge
-- 'Governed 'Exported, so this must FAIL to compile.
module OmegaGadtNeg4 where

import OmegaCompiler (Edge (..), Phase (..))

badExportRaw :: Edge 'Exported 'Raw
badExportRaw = S12
