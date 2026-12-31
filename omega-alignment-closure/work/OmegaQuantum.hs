{-# LANGUAGE DataKinds #-}
-- | S8 BDD-to-native Circ adapter: utqc-quantum, utqc-bdd, utqc-core at 1071e10357339c28f8443c98d6c456a7d1715812; Rust fixtures are source-reference comparisons, not executed.
-- BddNode Show parser, CircuitSExpr/SExpr canonical output, BDD index v -> native wire v+1; validate circuit with native Circ.
-- NOT shape -> PauliX; correct XOR target shape -> CNOT (basis Boolean equivalence); legacy AND shape -> CNOT (D-BDD-3, structural only).
-- Reject Terminal/identity/constant-True/general BDDs and degenerate CNOT. Hadamard-as-True is invalid (D-BDD-1/C11); structural equality is not semantic equivalence (D-BDD-2/C10).
-- Rust crates have no BDD->circuit lowering (D-GAP-1); adapter is a native construction.
-- D-QFT-1: CNOT+single Rz is not QFT; D-QPE-1: computed QFT discarded, H substituted; D-GROVER-1: single CZ oracle/diffusion not general marked-state or multiqubit diffusion; D-SHOR-1: QPE only, no modular exponentiation.
-- D-CORE-1/C13: Rust depth is gate count, separate from native wire-chain depth; D-CORE-2: angles truncated by *1000 then u64 cast, negatives saturate to zero, collisions possible.
-- Recursive parser/BDD helpers and pow2; stage wrappers nonrecursive. Standalone stage-8 seal, genesis previous, quantumStage:PASS; recomputation verifies content, not semantics.
module OmegaQuantum
  ( -- * Quantum gate mirror (Rust utqc-core Gate)
    SingleGate (..)
  , DoubleGate (..)
  , QuantumGate (..)
  , singleGateCode
  , doubleGateCode
  , goldilocksValue
  , compileToGoldilocks
    -- * BDD parsing (S7 Show encoding)
  , bddParse
    -- * Lowering (BDD node -> native Circ gates)
  , lowerNode
  , lowerGateCount
  , hasLowering
  , lowerNodeOk
  , nodeVars
  , bddNodeCount
    -- * Native Circ construction / encoding
  , buildCircuitFromQuantumGates
  , buildQuantumCircuit
  , circEncode
  , circDecode
    -- * Algorithm builders (Rust utqc-quantum port)
  , qftGates
  , qftGateCount
  , groverIterations
  , groverGates
  , groverMeasurementCount
  , pow2
  , qpeGates
  , shorGates
  , quantumGateCount
  , quantumWireDepth
    -- * Stage S8
  , quantumStage
  , quantumSeal
  , omegaWorldDigestS8
  ) where

import Bdd (BddNode (..))
import Circ
    ( Circ
    , CircError
    , cnotGate
    , emitGate
    , execCirc
    , freshWire
    , gateH
    , gateRZ
    , gateT
    , gateX
    , gateY
    , gateZ
    , swapGate
    )
import CircuitSExpr
    ( decodeCircuit
    , encodeCircuit
    , parseCircuitSExpr
    , printCircuitSExpr
    )
import Data.Word (Word32, Word64)
import OmegaTypes (StageError (..))
import OmegaSeal (StageSeal, genesisSeal, sealStage)
import Quipper.Circuit (Circuit (..), circuitDepth)
import Quipper.Gates (GateType (..), WireType (..))

-- ── Quantum gates: mirror of Rust utqc-core Gate ──────────
-- The Rust Gate enum (utqc-core/src/lib.rs):
--   Single { gate: SingleGate, target: Qubit }
--   Double { gate: DoubleGate, control: Qubit, target: Qubit }
--   Rotation { target: Qubit, angle: f64 }
-- Qubit indices here are 0-based, exactly as in Rust.
-- buildCircuitFromQuantumGates shifts them to 1-based native
-- wire ids (wire id 0 is invalid per the canonical contract).
-- This is a gate LIST, the same shape as Rust Circuit.gates;
-- it is NOT a second Circ type: the circuit itself is built
-- with the native Circ monad (see buildCircuitFromQuantumGates).

-- | Mirror of Rust SingleGate. Enum order is the Rust
-- declaration order (PauliX=0, PauliY=1, PauliZ=2,
-- Hadamard=3, TGate=4, SGate=5); singleGateCode relies on it.
data SingleGate
    = SGPauliX
    | SGPauliY
    | SGPauliZ
    | SGHadamard
    | SGTG
    | SGSG
    deriving (Eq, Show)

-- | Mirror of Rust DoubleGate (CNOT=0, CZ=1, SWAP=2).
data DoubleGate
    = DGCNOT
    | DGCZ
    | DGSWAP
    deriving (Eq, Show)

-- | Mirror of Rust Gate (see module header).
data QuantumGate
    = QSingle SingleGate Word32
    | QDouble DoubleGate Word32 Word32
    | QRotation Word32 Double
    deriving (Eq, Show)

-- | Rust SingleGate discriminant (see singleGateCode note).
singleGateCode :: SingleGate -> Int
singleGateCode SGPauliX = 0
singleGateCode SGPauliY = 1
singleGateCode SGPauliZ = 2
singleGateCode SGHadamard = 3
singleGateCode SGTG = 4
singleGateCode SGSG = 5

-- | Rust DoubleGate discriminant.
doubleGateCode :: DoubleGate -> Int
doubleGateCode DGCNOT = 0
doubleGateCode DGCZ = 1
doubleGateCode DGSWAP = 2

-- | Mirror of Rust compile_to_goldilocks for ONE gate:
-- Single -> discriminant, Double -> discriminant + 100,
-- Rotation -> truncate(angle * 1000), saturating negatives
-- to 0 (Rust's float-to-int `as u64` saturates; D-CORE-2).
goldilocksValue :: QuantumGate -> Word64
goldilocksValue (QSingle g _) = fromIntegral (singleGateCode g)
goldilocksValue (QDouble g _ _) = fromIntegral (doubleGateCode g) + 100
goldilocksValue (QRotation _ angle)
    | angle <= 0 = 0
    | otherwise = truncate (angle * 1000)

-- | Mirror of Rust compile_to_goldilocks (gate list -> field
-- elements, in gate order).
compileToGoldilocks :: [QuantumGate] -> [Word64]
compileToGoldilocks = map goldilocksValue

-- ── BDD parser: the S7 Show encoding ──────────────────────
-- Tokens: '(', ')', '[', ']', ',', atoms (identifiers,
-- integers, True/False). Whitespace separates atoms only.

-- | Tokenize the Show encoding. Total: any input tokenizes;
-- malformed structure is rejected by the parser below.
tokenizeBdd :: String -> Either String [String]
tokenizeBdd [] = Right []
tokenizeBdd (c : cs)
    | c == '(' || c == ')' || c == '[' || c == ']' || c == ',' =
        ([c] :) <$> tokenizeBdd cs
    | c == ' ' || c == '\n' || c == '\t' || c == '\r' = tokenizeBdd cs
    | otherwise =
        let (atom, rest) =
                span
                    (\x ->
                        x /= '('
                            && x /= ')'
                            && x /= '['
                            && x /= ']'
                            && x /= ','
                            && x /= ' '
                            && x /= '\n'
                            && x /= '\t'
                            && x /= '\r')
                    (c : cs)
         in (atom :) <$> tokenizeBdd rest

-- | Parse a BDD node. Parenthesised nodes are accepted
-- (Show parenthesises nested constructors).
parseBddNode :: [String] -> Either String (BddNode, [String])
parseBddNode ("(" : ts) = do
    (node, rest) <- parseBddNode ts
    case rest of
      (")" : ts') -> Right (node, ts')
      _ -> Left "bddParse: expected ')' after parenthesised BDD node"
parseBddNode ("Terminal" : b : ts) =
    case b of
      "True" -> Right (Terminal True, ts)
      "False" -> Right (Terminal False, ts)
      _ -> Left ("bddParse: bad Terminal value: " ++ b)
parseBddNode ("Variable" : v : ts) =
    case reads v :: [(Int, String)] of
      [(n, "")]
          | n >= 0 && n <= 4294967294 -> do
              (low, rest) <- parseBddNode ts
              (high, rest') <- parseBddNode rest
              Right (Variable n low high, rest')
          | otherwise ->
              Left ("bddParse: var index out of range: " ++ show n)
      _ -> Left ("bddParse: bad var index: " ++ v)
parseBddNode (t : _) = Left ("bddParse: unexpected token: " ++ t)
parseBddNode [] = Left "bddParse: unexpected end of input"

-- | Parse the items of a BDD list (after the opening '[').
parseBddItems :: [String] -> Either String ([BddNode], [String])
parseBddItems ("]" : ts) = Right ([], ts)
parseBddItems ts = do
    (node, rest) <- parseBddNode ts
    case rest of
      ("," : ts') -> do
          (nodes, rest') <- parseBddItems ts'
          Right (node : nodes, rest')
      ("]" : ts') -> Right ([node], ts')
      _ -> Left "bddParse: expected ',' or ']' after BDD node"

-- | Parse a BDD list: '[' items ']'. The whole input must be
-- consumed; trailing tokens are rejected.
parseBddList :: [String] -> Either String ([BddNode], [String])
parseBddList ("[" : ts) = parseBddItems ts
parseBddList _ = Left "bddParse: expected '[' at start of BDD list"

-- | Parse the S7 BDD payload (show [BddNode]) into BDD nodes.
-- Left names the failure; nothing is silently accepted.
bddParse :: String -> Either String [BddNode]
bddParse input = do
    toks <- tokenizeBdd input
    (nodes, rest) <- parseBddList toks
    case rest of
      [] -> Right nodes
      _ -> Left ("bddParse: trailing tokens: " ++ unwords rest)

-- ── Lowering: BDD node -> native Circ gates ────────────────
-- See the LOWERING TABLE in the module header. The produced
-- QuantumGate qubits are 0-based (Rust Qubit); the +1 shift
-- to native wire ids happens once, in
-- buildCircuitFromQuantumGates.

-- | Lower one BDD node to native Circ gates (as QuantumGate
-- values, 0-based qubits). Left names the node: a node with
-- no lowering fails here, it is never dropped and never
-- replaced by a placeholder gate.
lowerNode :: BddNode -> Either String [QuantumGate]
lowerNode (Variable v (Terminal True) (Terminal False)) =
    -- NOT: semantics-preserving (BDD = NOT v; PauliX flips v).
    Right [QSingle SGPauliX (fromIntegral v)]
lowerNode node@(Variable c (Terminal False) (Variable t (Terminal False) (Terminal True)))
    | c == t =
        Left
            ("lowerNode: degenerate CNOT (control == target), no semantics-preserving lowering: "
                ++ show node)
    | otherwise =
        -- Legacy gateToBdd shape (D-BDD-3): STRUCTURAL ONLY.
        -- Inverts gateToBdd exactly; the node's Boolean
        -- function is c AND t, not the CNOT function.
        Right [QDouble DGCNOT (fromIntegral c) (fromIntegral t)]
lowerNode (Variable c (Variable t (Terminal False) (Terminal True)) (Variable t' (Terminal True) (Terminal False)))
    | c == t || c == t' || t /= t' =
        Left
            ("lowerNode: malformed CNOT BDD (control/target mismatch): "
                ++ show (Variable c (Variable t (Terminal False) (Terminal True)) (Variable t' (Terminal True) (Terminal False))))
    | otherwise =
        -- Correct CNOT shape: SEMANTICS-PRESERVING.
        -- BDD = t XOR c over all four assignments.
        Right [QDouble DGCNOT (fromIntegral c) (fromIntegral t)]
lowerNode node =
    Left ("lowerNode: no Circ lowering for BDD node: " ++ show node)

-- | Number of Circ gates one BDD node lowers to: 1 when the
-- node has a lowering, 0 when it fails. Liquid-checked:
-- the result is always 0 or 1 (never a silent drop of a
-- node into 2+ gates, never a negative count).
{-@ lowerGateCount :: n:BddNode -> {v:Int | v == 0 || v == 1} @-}
lowerGateCount :: BddNode -> Int
lowerGateCount (Variable _ (Terminal True) (Terminal False)) = 1
lowerGateCount (Variable c (Terminal False) (Variable t (Terminal False) (Terminal True)))
    | c == t = 0
    | otherwise = 1
lowerGateCount (Variable c (Variable t (Terminal False) (Terminal True)) (Variable t' (Terminal True) (Terminal False)))
    | c == t || c == t' || t /= t' = 0
    | otherwise = 1
lowerGateCount _ = 0

-- | Whether a BDD node has a Circ lowering. This is
-- definitionally (lowerGateCount n == 1); the equivalence
-- between hasLowering and lowerNode's success is verified
-- by EXECUTION (driver check: every S7 node lowers to
-- exactly 1 gate), not by Liquid: this Liquid version
-- cannot reflect data-type deconstruction on the imported
-- BddNode type (the same $select limitation recorded in
-- the PUEIR-009 consolidation), so a refinement naming
-- lowerGateCount/hasLowering is unprovable here.
hasLowering :: BddNode -> Bool
hasLowering n = lowerGateCount n == 1

-- | Whether lowerNode succeeds on a node. Success holds
-- exactly when the node has a lowering (see hasLowering);
-- verified by EXECUTION in the driver, not by Liquid (see
-- the hasLowering note: reflection over BddNode
-- deconstruction is unsupported by this Liquid version).
lowerNodeOk :: BddNode -> Bool
lowerNodeOk n =
    case lowerNode n of
      Right _ -> True
      Left _ -> False

-- | All var indices occurring in a BDD node (for wire
-- allocation). Duplicates are harmless (maximum is used).
nodeVars :: BddNode -> [Int]
nodeVars (Terminal _) = []
nodeVars (Variable v low high) = v : (nodeVars low ++ nodeVars high)

-- | Number of BDD nodes in a tree (terminals count as 1).
bddNodeCount :: BddNode -> Int
bddNodeCount (Terminal _) = 1
bddNodeCount (Variable _ low high) = 1 + bddNodeCount low + bddNodeCount high

-- ── Native Circ construction / encoding ────────────────────

-- | Qubit indices occurring in a gate list (0-based).
gateQubits :: QuantumGate -> [Word32]
gateQubits (QSingle _ q) = [q]
gateQubits (QDouble _ c t) = [c, t]
gateQubits (QRotation q _) = [q]

-- | Shift a 0-based Rust qubit index to a 1-based native
-- wire id (wire id 0 is invalid per the canonical contract).
shiftGate :: QuantumGate -> QuantumGate
shiftGate (QSingle g q) = QSingle g (q + 1)
shiftGate (QDouble g c t) = QDouble g (c + 1) (t + 1)
shiftGate (QRotation q a) = QRotation (q + 1) a

-- | Emit one (already wire-shifted) gate with the native
-- Circ monad. Rotation maps to native Rz: the Rust Rotation
-- carries no axis, so this is STRUCTURAL (D-QFT-1); Rz is
-- the chosen native representative, not a claimed semantic
-- identity.
emitQuantumGate :: QuantumGate -> Circ ()
emitQuantumGate (QSingle SGPauliX q) = gateX q
emitQuantumGate (QSingle SGPauliY q) = gateY q
emitQuantumGate (QSingle SGPauliZ q) = gateZ q
emitQuantumGate (QSingle SGHadamard q) = gateH q
emitQuantumGate (QSingle SGTG q) = gateT q
emitQuantumGate (QSingle SGSG q) = emitGate S [] [q] Nothing
emitQuantumGate (QDouble DGCNOT c t) = cnotGate c t
emitQuantumGate (QDouble DGCZ c t) = emitGate CZ [c] [t] Nothing
emitQuantumGate (QDouble DGSWAP a b) = swapGate a b
emitQuantumGate (QRotation q theta) = gateRZ theta q

-- | Build a native Circuit from 0-based QuantumGate values:
-- allocate wires 1..(maxQubit+1), shift gate qubits +1,
-- emit in order, and validate with the native Circ
-- (execCirc runs Quipper.Circuit.validateCircuit).
-- Rejects an empty gate list and any qubit index that
-- cannot shift to a valid wire id.
buildCircuitFromQuantumGates :: [QuantumGate] -> Either String Circuit
buildCircuitFromQuantumGates [] =
    Left "buildCircuitFromQuantumGates: empty gate list"
buildCircuitFromQuantumGates qs
    | any (> maxBound - 1) (concatMap gateQubits qs) =
        Left "buildCircuitFromQuantumGates: qubit index too large for a native wire id"
    | otherwise =
        let maxQubit = maximum (0 : concatMap gateQubits qs)
            nWires = fromIntegral maxQubit + 1
            computation :: Circ ()
            computation = do
                _ <- mapM (\_ -> freshWire Qubit 1) [1 .. nWires :: Int]
                mapM_ emitQuantumGate (map shiftGate qs)
         in case execCirc 1 computation of
              Left err -> Left ("buildCircuitFromQuantumGates: " ++ show (err :: CircError))
              Right (_, circ, _) -> Right circ

-- | Build a native Circuit from BDD nodes: lower every node
-- (any node without a lowering fails the whole build) and
-- construct with buildCircuitFromQuantumGates.
buildQuantumCircuit :: [BddNode] -> Either String Circuit
buildQuantumCircuit [] = Left "buildQuantumCircuit: empty BDD node list"
buildQuantumCircuit nodes = do
    lowered <- mapM lowerNode nodes
    buildCircuitFromQuantumGates (concat lowered)

-- | Encode a native Circuit in the canonical S-expression
-- form (CircuitSExpr.encodeCircuit, printed canonically).
circEncode :: Circuit -> String
circEncode = printCircuitSExpr . encodeCircuit

-- | Decode the canonical Circ encoding back to a Circuit
-- (parseSExpr + decodeCircuit). Round-trip:
-- circDecode (circEncode c) == Right c.
circDecode :: String -> Either String Circuit
circDecode s = parseCircuitSExpr s >>= decodeCircuit

-- ── Algorithm builders: Rust utqc-quantum port ─────────────
-- Each mirrors the Rust construction gate-for-gate (same
-- order, same angles, same counts); the defects documented
-- in the module header (D-QFT-1, D-QPE-1, D-GROVER-1,
-- D-SHOR-1) are mirrored as-built, not silently repaired.
-- Qubit indices are 0-based Rust Qubit values.

-- | Mirror of Rust Qft::circuit(num_qubits, start):
-- H on each qubit, then for each pair (i,j) a CNOT
-- (control j, target i) plus a Rotation on i with angle
-- pi / 2^(j-i), then swaps for standard ordering.
-- NOTE D-QFT-1: CNOT + Rotation is not the QFT unitary;
-- the sequence is mirrored structurally.
qftGates :: Int -> Int -> [QuantumGate]
qftGates numQubits start
    | numQubits <= 0 = []
    | otherwise =
        concatMap qftStep [0 .. numQubits - 1]
            ++ concatMap qftSwap [0 .. (numQubits `div` 2) - 1]
  where
    qftStep i =
        QSingle SGHadamard (fromIntegral (start + i))
            : concatMap (qftRot i) [i + 1 .. numQubits - 1]
    qftRot i j =
        [ QDouble DGCNOT (fromIntegral (start + j)) (fromIntegral (start + i))
        , QRotation
            (fromIntegral (start + i))
            (pi / ((2 :: Double) ^ (j - i)))
        ]
    qftSwap i =
        [ QDouble
            DGSWAP
            (fromIntegral (start + i))
            (fromIntegral (start + numQubits - 1 - i))
        ]

-- | Closed-form gate count of qftGates: n^2 + floor(n/2).
-- (Per i: 1 + 2*(n-1-i) gates; sum = n^2; plus floor(n/2)
-- swaps.) Liquid-checked: positive for n >= 1.
{-@ qftGateCount :: n:{v:Int | v >= 1} -> {v:Int | v >= 1} @-}
qftGateCount :: Int -> Int
qftGateCount n = n * n + n `div` 2

-- | Mirror of Rust Grover::optimal_iterations:
-- round((pi/4) / asin(sqrt(m/n))), at least 1, where
-- n = 2^num_qubits and m = num_solutions. Rust computes an
-- unused ratio variable (dead code, dropped here).
-- Guard: num_solutions < 1 is outside the Rust test domain
-- (Rust saturates the float-to-int cast to usize::MAX);
-- the port returns 1 and documents the deviation.
-- The thetaNZ guard is division-by-zero protection that
-- also lets Liquid see the divisor is non-zero: theta is
-- zero only when m == 0, which the guard above excludes,
-- so thetaNZ == theta on every reachable input.
{-@ groverIterations :: Int -> Int -> {v:Int | v >= 1} @-}
groverIterations :: Int -> Int -> Int
groverIterations numQubits numSolutions
    | numSolutions < 1 = 1
    | otherwise =
        let n = (2 :: Double) ^ numQubits
            m = fromIntegral numSolutions :: Double
            theta = asin (sqrt (m / n))
            thetaNZ = if theta == 0 then 1 else theta
            optimal = round ((pi / 4) / thetaNZ) :: Int
         in max 1 optimal

-- | Mirror of Rust Grover::circuit(num_qubits, num_solutions):
-- H on all qubits, then `iterations` rounds of (placeholder
-- oracle: CZ(0, n-1)) + (diffusion: H,X on all; CZ(0,n-1);
-- X,H on all). Measurements are NOT gates; see
-- groverMeasurementCount. NOTE D-GROVER-1: the oracle is a
-- placeholder (the Rust source says so).
groverGates :: Int -> Int -> [QuantumGate]
groverGates numQubits numSolutions
    | numQubits <= 0 = []
    | otherwise =
        initH
            ++ concat
                (replicate
                    (groverIterations numQubits numSolutions)
                    (oracle ++ diffusion))
  where
    qubits = [0 .. numQubits - 1]
    initH = [QSingle SGHadamard (fromIntegral i) | i <- qubits]
    oracle
        | numQubits >= 2 =
            [QDouble DGCZ 0 (fromIntegral (numQubits - 1))]
        | otherwise = []
    diffusion =
        concatMap
            (\i -> [QSingle SGHadamard (fromIntegral i), QSingle SGPauliX (fromIntegral i)])
            qubits
            ++ oracle
            ++ concatMap
                (\i -> [QSingle SGPauliX (fromIntegral i), QSingle SGHadamard (fromIntegral i)])
                qubits

-- | Mirror of Rust Grover measurements: one per qubit.
groverMeasurementCount :: Int -> Int
groverMeasurementCount numQubits
    | numQubits <= 0 = 0
    | otherwise = numQubits

-- | 2^i for i >= 0, by explicit doubling (1 for i <= 0).
-- Used where a count must be visibly non-negative to
-- Liquid (replicate needs a >= 0 count; Liquid cannot
-- prove 2^i >= 0 for a symbolic i from (^) alone, and a
-- precondition i >= 0 is unprovable at a list-comprehension
-- use site). Equal to 2^i on i >= 0 (verified by
-- execution: the QPE gate-count checks). The spec is
-- deliberately precondition-free so every use site
-- discharges.
{-@ pow2 :: Int -> {v:Int | v >= 0} @-}
pow2 :: Int -> Int
pow2 i
    | i <= 0 = 1
    | otherwise = 2 * pow2 (i - 1)

-- | Mirror of Rust Qpe::circuit(num_counting_qubits,
-- target_qubit): H on counting qubits; for each counting
-- qubit i, 2^i CNOTs (control i, target target_qubit);
-- then the inverse QFT — NOTE D-QPE-1: the Rust code
-- computes Qft::circuit and DISCARDS it, adding only bare
-- H gates ("simplified — just add H gates"). The port
-- mirrors the as-built circuit (H gates only). Then
-- measurements on the counting qubits (not gates).
qpeGates :: Int -> Int -> [QuantumGate]
qpeGates numCounting target
    | numCounting <= 0 = []
    | otherwise =
        hadamards
            ++ concat
                [ replicate
                    (pow2 i)
                    (QDouble DGCNOT (fromIntegral i) (fromIntegral target))
                | i <- [0 .. numCounting - 1]
                ]
            ++ hadamards
  where
    hadamards = [QSingle SGHadamard (fromIntegral i) | i <- [0 .. numCounting - 1]]

-- | Mirror of Rust Shor::circuit(num_qubits): "Shor = QPE +
-- modular exponentiation. Simplified: just build QPE on
-- half the qubits." NOTE D-SHOR-1: no modular
-- exponentiation exists in the Rust source.
shorGates :: Int -> [QuantumGate]
shorGates numQubits = qpeGates (numQubits `div` 2) (numQubits `div` 2)

-- | Rust Circuit::depth: the gate COUNT (D-CORE-1, not a
-- real depth). Kept under this name only to mirror the
-- Rust test assertions (depth() > 0); use quantumWireDepth
-- for the real depth.
quantumGateCount :: [QuantumGate] -> Int
quantumGateCount = length

-- | Real depth: the native Quipper.Circuit.circuitDepth
-- (longest wire chain) of a built circuit.
quantumWireDepth :: Circuit -> Word32
quantumWireDepth = circuitDepth

-- ── Stage S8: BDD -> Quantum ───────────────────────────────

-- | The native world image digest bound into S8 seals:
-- copied verbatim from OmegaCompiler.omegaWorldDigest
-- (the SHA-256 of the saved Poplog world image
-- poplog/world/world.img, recorded in
-- poplog/world/world.img.sha256).
omegaWorldDigestS8 :: String
omegaWorldDigestS8 =
    "c3e78ce0205adc2dbdcf715d16d8c0d60ace6232035403c14fea9636d5607834"

-- | S8: BDD -> Quantum. Parses the S7 BDD payload, lowers
-- every BDD node to native Circ gates, builds and validates
-- the native Circuit, and emits the canonical Circ
-- encoding as the Quantum payload. Any failure (unparseable
-- payload, empty node list, a node with no lowering, a
-- native Circ validation failure) is Left StageFailed
-- naming the problem; no mock success is returned.
-- The canonical compiler wraps only successfully validated payloads.
quantumStage :: String -> Either StageError (String)
quantumStage art =
    case bddParse (art) of
      Left err ->
        Left (StageFailed ("quantumStage: BDD payload parse failed: " ++ err))
      Right nodes ->
        case buildQuantumCircuit nodes of
          Left err -> Left (StageFailed ("quantumStage: " ++ err))
          Right circ -> Right ((circEncode circ))

-- | The indexed S8 stage value (Edge S8 + quantumStage).

-- | Seal a Quantum payload with OmegaSeal (native SEDP-002
-- SHA-256, canonical length-prefixed encoding): stage id 8,
-- genesis previous seal, evidence "quantumStage:PASS",
-- policy version 1, world digest omegaWorldDigestS8.
quantumSeal :: String -> StageSeal
quantumSeal payload =
    sealStage 8 genesisSeal payload "quantumStage:PASS" 1 omegaWorldDigestS8
