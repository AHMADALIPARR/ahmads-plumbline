{-# LANGUAGE DataKinds #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE KindSignatures #-}
-- | GHC NEGATIVE CONTROL 3 (of 6): backward.
-- Claims Edge 'Quantum 'Field. S8 is Edge 'BDD 'Quantum, so
-- this must FAIL to compile.
module OmegaGadtNeg3 where

import OmegaCompiler (Edge (..), Phase (..))

badBackward :: Edge 'Quantum 'Field
badBackward = S8
