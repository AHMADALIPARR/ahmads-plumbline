{-# LANGUAGE DataKinds #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE KindSignatures #-}
-- | GHC NEGATIVE CONTROL 1 (of 6): skip.
-- Claims Edge 'Raw 'Governed. S1 is Edge 'Raw 'Field, so this
-- must FAIL to compile. If it compiles, the GADT guarantee is
-- broken. Compiled only by verify.sh (expected failure).
module OmegaGadtNeg1 where

import OmegaCompiler (Edge (..), Phase (..))

badSkip :: Edge 'Raw 'Governed
badSkip = S1
