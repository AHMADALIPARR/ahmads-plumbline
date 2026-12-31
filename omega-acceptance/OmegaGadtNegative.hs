{-# LANGUAGE DataKinds #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE KindSignatures #-}
-- | GHC NEGATIVE CONTROL: this file MUST FAIL to compile.
--
-- It claims edges that do not exist in the OmegaCompiler
-- GADT: Raw -> Governed (a skipped transition) and
-- Sealed -> Sealed (a self-edge). A correct GADT rejects
-- both at compile time. If this file compiles, the GADT
-- guarantee is broken and the control has failed.
--
-- This file is never imported by any other module. It is
-- compiled only by verify.sh, which expects GHC to fail.
module OmegaGadtNegative where

import OmegaCompiler (Edge (..), Phase (..))

-- | A skipped transition: Raw straight to Governed.
-- S1 is Edge 'Raw 'Field, not Edge 'Raw 'Governed,
-- so this definition must not compile.
badSkip :: Edge 'Raw 'Governed
badSkip = S1

-- | A self-edge: Sealed to Sealed.
-- S11 is Edge 'Sealed 'Governed, not Edge 'Sealed 'Sealed,
-- so this definition must not compile.
badSelf :: Edge 'Sealed 'Sealed
badSelf = S11

-- | A backward transition: Quantum back to Field.
-- S8 is Edge 'BDD 'Quantum, not Edge 'Quantum 'Field,
-- so this definition must not compile.
badBackward :: Edge 'Quantum 'Field
badBackward = S8
