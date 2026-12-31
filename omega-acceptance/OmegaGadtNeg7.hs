{-# LANGUAGE DataKinds #-}
-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- The nominal phase role rejects coercion from a raw artifact.
module OmegaGadtNeg7 where
import Data.Coerce (coerce)
import OmegaCompiler (Artifact, Phase(..), mkRaw)

invalidExport :: Artifact 'Exported
invalidExport = coerce (mkRaw "D:1:0")
