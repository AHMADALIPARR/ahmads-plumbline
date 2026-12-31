-- | PUEIR-001 refinement obligations (section 12).
-- The 185 `{-@` annotations enumerated in SEDP-003 are counted
-- again here from the source files (grep -c): GameOfLifeBinder.hs
-- 173, CNOTTheorem.hs 7, WorkBudget.hs 5. Their semantic contracts
-- are connected to PUEIR expressions as obligations; only an actual
-- Liquid Haskell run may discharge them. Liquid is not available,
-- so 0 are discharged.
module Pueir.Refinement
  ( refinementAnnotationCount
  , kernelObligations
  ) where

import Pueir.Types

-- | (file, count) -- verified by counting `{-@` in the source.
refinementAnnotationCount :: [(String, Int)]
refinementAnnotationCount =
  [ ("src/Liquid/GameOfLifeBinder.hs", 173)
  , ("src/Liquid/CNOTTheorem.hs", 7)
  , ("src/Liquid/WorkBudget.hs", 5)
  ]

kernelObligations :: [Obligation]
kernelObligations =
  [ Obligation "REF-001" "PUEIR-001 §12" "nonnegative register sizes" ObligationUnverified
  , Obligation "REF-002" "PUEIR-001 §12" "valid qubit indices" ObligationUnverified
  , Obligation "REF-003" "PUEIR-001 §12" "compatible tensor dimensions" ObligationUnverified
  , Obligation "REF-004" "PUEIR-001 §12" "matrix composition dimensions" ObligationUnverified
  , Obligation "REF-005" "PUEIR-001 §12" "valid gate arities" ObligationUnverified
  , Obligation "REF-006" "PUEIR-001 §12" "valid recursive partitions" ObligationUnverified
  , Obligation "REF-007" "PUEIR-001 §12" "termination (recursion fuel bound)" ObligationUnverified
  , Obligation "REF-008" "PUEIR-001 §12" "nonzero denominators" ObligationUnverified
  , Obligation "REF-009" "PUEIR-001 §12" "serialization round trips" ObligationUnverified
  , Obligation "REF-010" "PUEIR-001 §12" "resource ownership" ObligationUnverified
  , Obligation "REF-011" "PUEIR-001 §12" "valid geometry domains" ObligationUnverified
  , Obligation "REF-012" "PUEIR-001 §12" "preservation of supported invariants" ObligationUnverified
  , Obligation "REF-013" "src/Liquid/CNOTTheorem.hs" "theorem_cnot_entangle: calcDeg bellPlus == 1.0" ObligationUnverified
  , Obligation "REF-014" "src/Liquid/WorkBudget.hs" "netIsNegativeTwo: netInclPrep == -2 * landauer" ObligationUnverified
  , Obligation "REF-015" "src/Liquid/GameOfLifeBinder.hs" "nextState birth/survival rules" ObligationUnverified
  ]
