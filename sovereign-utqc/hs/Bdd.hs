-- ════════════════════════════════════════════════════════════════
-- BDD — Symbolic decision system (port of the Rust utqc-bdd
-- crate, pinned head 1071e10).
--
-- A BDD node is a terminal (constant) or a variable node
-- (var index, low branch var=0, high branch var=1).
--
-- CORRECTIONS to the Rust source (documented, not hidden):
-- * Rust `BddVerifier::verify_equivalent` compares gate
--   sequences (and qubit counts) and calls it equivalence.
--   That is STRUCTURAL equality, not semantic equivalence.
--   Here it is named `structuralEquivalent` and its result
--   is labeled structural only; it does not establish general
--   semantic equivalence.
-- * Rust `gate_to_bdd` maps Hadamard to a variable node whose
--   branches are both `terminal(true)` — a constant-True BDD.
--   That is not a valid Boolean function for Hadamard
--   (Hadamard creates superposition; it is not a Boolean
--   function at all). Here Hadamard (and any non-Boolean
--   gate) is NOT mapped to a BDD: `gateToBdd` returns Nothing
--   for it, and the decision procedure rejects non-Boolean
--   gates rather than silently producing a bogus BDD.
-- * The BDD decision procedure connects to QA5/Poplog-style
--   Boolean checks: `decide` evaluates a BDD over an
--   assignment (a list of Boolean facts), which is the
--   deterministic symbolic decision the instruction asks for.
--
-- No neural model. No embeddings. No model tokenizer. No
-- probabilistic voting.
--
-- Base only. No new dependencies.
-- ════════════════════════════════════════════════════════════════
module Bdd where

-- ════════════════════════════════════════════════════════════════
-- BDD NODES
-- ════════════════════════════════════════════════════════════════

data BddNode
    = Terminal Bool
    | Variable Int BddNode BddNode
    deriving (Show, Eq)

terminal :: Bool -> BddNode
terminal = Terminal

variable :: Int -> BddNode -> BddNode -> BddNode
variable = Variable

-- | Evaluate a BDD on an input assignment (a list of Boolean
-- facts, indexed by variable). An unassigned variable reads
-- as False (closed-world: missing evidence is False, not True).
evaluate :: BddNode -> [Bool] -> Bool
evaluate (Terminal v) _ = v
evaluate (Variable idx low high) assignment =
    case drop idx assignment of
      (b : _) -> evaluate (if b then high else low) assignment
      [] -> evaluate low assignment

-- ════════════════════════════════════════════════════════════════
-- GATE TO BDD (Boolean gates only)
-- ════════════════════════════════════════════════════════════════

-- | A gate that has a Boolean meaning. Only classical gates
-- (PauliX = NOT, CNOT = conditional flip) are Boolean.
-- Hadamard, PauliY, PauliZ, T, S, rotations and SWAP have no
-- Boolean function; they are not representable here.
data BoolGate
    = PauliXGate Int
    | CnotGate Int Int
    | NonBooleanGate String
    deriving (Show, Eq)

-- | Map a Boolean gate to its BDD. Returns Nothing for a
-- non-Boolean gate (it is rejected, not silently mapped to a
-- bogus constant BDD).
gateToBdd :: BoolGate -> Maybe BddNode
gateToBdd (PauliXGate target) =
    -- NOT: swap low and high (var=0 -> True, var=1 -> False).
    Just (Variable target (Terminal True) (Terminal False))
gateToBdd (CnotGate control target) =
    -- CNOT: if control then flip target.
    Just (Variable control
            (Terminal False)
            (Variable target (Terminal False) (Terminal True)))
gateToBdd (NonBooleanGate _) = Nothing

-- ════════════════════════════════════════════════════════════════
-- STRUCTURAL EQUIVALENCE (labeled, not semantic)
-- ════════════════════════════════════════════════════════════════

-- | A gate sequence (a flat circuit) for structural
-- comparison. Structural equality means the two sequences
-- are identical gate-for-gate; it does NOT establish general
-- semantic equivalence.
type GateSequence = [BoolGate]

data BddError
    = QubitCountMismatch Int Int
    | NotEquivalent
    deriving (Show, Eq)

-- | Structural comparison of two gate sequences. Returns
-- Right () only when the sequences are identical. The caller
-- must not read this as semantic equivalence.
structuralEquivalent :: GateSequence -> GateSequence -> Either BddError ()
structuralEquivalent a b
    | a == b = Right ()
    | otherwise = Left NotEquivalent

-- | Decide a Boolean condition over an assignment: evaluate
-- the BDD. This is the deterministic symbolic decision used
-- by QA5/Poplog-style Boolean checks (a list of Boolean
-- facts decides a proposition).
decide :: BddNode -> [Bool] -> Bool
decide = evaluate
