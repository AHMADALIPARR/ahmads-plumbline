-- | PUEIR-001 refinement obligations (section 12).
-- The 185 `{-@` annotations enumerated in SEDP-003 are counted
-- again here from the source files (grep -c): GameOfLifeBinder.hs
-- 173, CNOTTheorem.hs 7, WorkBudget.hs 5. Their semantic contracts
-- are connected to PUEIR expressions as obligations; only an actual
-- Liquid Haskell run may discharge them.
--
-- PUEIR-009 update: Liquid Haskell IS now available (0.8.10.7.1,
-- fixpoint 0.8.10.7, Z3 4.8.12) and has been run on the corrected
-- modules in src/Liquid/. REF-014 (WorkBudget) and REF-015
-- (GameOfLifeBinder) are DISCHARGED by actual Liquid runs
-- (LIQUID: SAFE, exit 0). REF-013 (CNOTTheorem) is BLOCKED: the
-- module is LIQUID: ERROR (calcDeg unbound in the refinement
-- logic) and the FP equality it states is false
-- (calcDeg bellPlus == 1.0000000000000002, not 1.0).
-- The remaining obligations (REF-001..REF-012) are unchanged.
-- The annotation counts below are the ORIGINAL counts (173/7/5);
-- the corrected GameOfLifeBinder has 176 annotations (the
-- --reflection pragma removed, buildN/stepCellAt/gridAt/
-- flatIndexBounds/isqrtInt/runGenerationsN added); see
-- pueir/refinement/evidence/PUEIR-009-*.txt for the audit.
module Pueir.Refinement
  ( refinementAnnotationCount
  , kernelObligations
  ) where

import Pueir.Types

-- | (file, count) -- verified by counting `{-@` in the source.
refinementAnnotationCount :: [(String, Int)]
refinementAnnotationCount =
  [ ("verify/refinement/Liquid/GameOfLifeBinder.hs", 173)
  , ("verify/refinement/Liquid/CNOTTheorem.hs", 7)
  , ("verify/refinement/Liquid/WorkBudget.hs", 5)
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
  , Obligation "REF-013" "verify/refinement/Liquid/CNOTTheorem.hs" "theorem_cnot_entangle: calcDeg bellPlus == 1.0" (ObligationBlocked "LIQUID: ERROR, calcDeg unbound in refinement logic; FP equality false (1.0000000000000002)")
  , Obligation "REF-014" "verify/refinement/Liquid/WorkBudget.hs" "netIsNegativeTwo: netInclPrep == -2 * landauer" ObligationDischarged
  , Obligation "REF-015" "verify/refinement/Liquid/GameOfLifeBinder.hs" "nextState birth/survival rules" ObligationDischarged
  ]
