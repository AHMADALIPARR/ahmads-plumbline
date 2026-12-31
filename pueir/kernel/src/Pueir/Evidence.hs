-- | PUEIR-009 POPUEIR evidence kinds.
-- The Poplog expert-system bridge must distinguish how a claim is
-- known. These are the five evidence kinds; an expert-system
-- inference must NEVER upgrade one kind into another (in
-- particular, execution evidence must never be upgraded into
-- formal proof evidence).
--
--   EXECUTION_VERIFIED       -- established by running code
--                              (exact arithmetic, exhaustive fixtures,
--                              behavioural checks). No solver proof.
--   FORMALLY_VERIFIED        -- discharged by an actual Liquid
--                              Haskell run (LIQUID: SAFE, exit 0).
--   NUMERICALLY_APPROXIMATED -- a floating-point evaluation; true
--                              only up to rounding (e.g. the FP
--                              WorkBudget identity, off by 1 ulp).
--   OUTSTANDING              -- not established; a precise
--                              obstruction is recorded.
--   DEADLOCK                 -- the overall acceptance status
--                              (SEDP-001); no claim of full
--                              repository acceptance.
--
-- Each kind has a canonical S-expression encoding, so the
-- Poplog expert system can query and reason about it through
-- the existing canonical S-expression interface (Pueir.SExpr).
-- Base only. No new dependencies.
module Pueir.Evidence
  ( EvidenceKind (..)
  , evidenceKindSExpr
  , evidenceKindName
  , refinementEvidence
  ) where

import Pueir.SExpr (SExpr (..))

-- | The five evidence kinds. Order is deliberate: they are
-- distinct and incomparable; there is no ordering that would
-- let one be "stronger" and silently substitute for another.
data EvidenceKind
  = ExecutionVerified
  | FormallyVerified
  | NumericallyApproximated
  | Outstanding
  | Deadlock
  deriving (Eq, Show)

-- | The canonical S-expression encoding of an evidence kind.
-- (evidence-kind <name>) -- a symbol, so the Poplog expert
-- system can match on it directly.
evidenceKindSExpr :: EvidenceKind -> SExpr
evidenceKindSExpr k = SList [SSym "evidence-kind", SSym (evidenceKindName k)]

-- | The canonical name of an evidence kind.
evidenceKindName :: EvidenceKind -> String
evidenceKindName ExecutionVerified = "execution-verified"
evidenceKindName FormallyVerified = "formally-verified"
evidenceKindName NumericallyApproximated = "numerically-approximated"
evidenceKindName Outstanding = "outstanding"
evidenceKindName Deadlock = "deadlock"

-- | The PUEIR-007/008/009 refinement evidence, as
-- (contract, evidence-kind, note) triples. This is the
-- authoritative record the expert system must use; it does not
-- upgrade execution evidence into formal proof evidence.
--   * GameOfLifeBinder (buildN, dexStepFlat, runGenerationsN,
--     runGenerations boundary adapter, isqrtInt): FORMALLY_VERIFIED
--     (LIQUID: SAFE, exit 0, PUEIR-009).
--   * WorkBudget (binder repair, non-zero preconditions):
--     FORMALLY_VERIFIED (LIQUID: SAFE, exit 0, PUEIR-007).
--   * WorkBudget FP identity: NUMERICALLY_APPROXIMATED (the FP
--     identity is FALSE, off by 1 ulp; the symbolic identity
--     is exact, see below).
--   * WorkBudget symbolic identity (1-1-1-1=-2): EXECUTION_VERIFIED
--     (exact rational arithmetic; no solver proof).
--   * Exact algebra (Bell normalisation, concurrence, Clifford+T):
--     EXECUTION_VERIFIED (28/28, exact). Formal discharge is
--     OUTSTANDING (Liquid cannot reflect data-type deconstruction).
--   * CNOTTheorem: OUTSTANDING (LIQUID: ERROR, unbound calcDeg;
--     the FP equality is false, 1.0000000000000002).
--   * General entanglement preservation: OUTSTANDING.
--   * Geometry (b(r), Phi(r), throat, embedding): OUTSTANDING.
--   * Overall acceptance: DEADLOCK.
refinementEvidence :: [(String, EvidenceKind, String)]
refinementEvidence =
  [ ("game-of-life-binder", FormallyVerified,
     "LIQUID: SAFE (PUEIR-009); buildN, dexStepFlat, runGenerationsN, runGenerations boundary adapter, isqrtInt")
  , ("work-budget-module", FormallyVerified,
     "LIQUID: SAFE (PUEIR-007); binder repair, non-zero preconditions")
  , ("work-budget-symbolic-identity", ExecutionVerified,
     "1-1-1-1=-2 by exact rational arithmetic; no solver proof")
  , ("work-budget-fp-identity", NumericallyApproximated,
     "FP identity is FALSE, off by 1 ulp; a numerical evaluation, not a proof")
  , ("exact-algebra", ExecutionVerified,
     "28/28 exact (Bell normalisation, concurrence, Clifford+T); no solver proof")
  , ("exact-algebra-formal", Outstanding,
     "Liquid cannot reflect data-type deconstruction; formal discharge outstanding")
  , ("cnot-theorem", Outstanding,
     "LIQUID: ERROR, unbound calcDeg; FP equality false (1.0000000000000002)")
  , ("general-entanglement-preservation", Outstanding,
     "a constant constructor does not prove general CNOT preservation")
  , ("geometry", Outstanding,
     "b(r), Phi(r), throat conditions, embedding equations: 0 verified")
  , ("acceptance", Deadlock,
     "SEDP-001; no claim of full repository acceptance")
  ]
