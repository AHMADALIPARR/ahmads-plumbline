{-# LANGUAGE DataKinds #-}
-- | S6 PIRTM gate sequence; source sovereign-utqc/crates/sovereign-pirtm/src/lib.rs at 1071e10357339c28f8443c98d6c456a7d1715812; Rust tests not executed.
-- PIRTMv1|n=<num_tensors>|<op>;<op>;...; MUL/ADD a b out; CON a b out axis; PERM input out axes...; SMUL tensor out scalar; RESHAPE input shape...
-- Indices decimal <1e9, scalar u64; strict syntax and nonempty lowered gate sequence.
-- Output X<n>, C<c>,<t>, H<n>, S<c>,<t> joined by semicolon. BDD rejects H and SWAP (L1/L2).
-- D1..D3: emit each permutation transposition once; Permute ignores input/out, scalar zero emits no gates and bit targets clamp.
-- D4..D9: Contract emits Hadamard, clamps axis; typed errors preserved (including offending index), Add gate errors ignored in source, reject empty gate sequence.
-- D10: MatMul and Add both emit two CNOTs; structural construction, not field multiplication or semantic tensor lowering.
-- Rust validations check nonemptiness and counts, not gate sequence; native tests compare actual source sequences.
module OmegaPirtm
  ( PirtmError (..)
  , TensorOp (..)
  , PirtnProgram (..)
  , PirtmGate (..)
  , progOpCount
  , progQubitCount
  , lowerTensorOp
  , lowerProgram
  , requireNonEmpty
  , encodeGate
  , pirtmEncode
  , pirtmDecode
  , decodeBoundary
  , encodeBoundary
  , pirtmStage
  , pirtmWorldDigest
  , pirtmPolicyVersion
  , pirtmSeal
  , gateIsBoolean
  , gatesAreBoolean
  ) where

import Data.Bits (testBit)
import Data.Char (isDigit, ord)
import Data.List (find, foldl', stripPrefix)
import OmegaTypes (StageError (..))
import OmegaSeal (StageSeal, genesisSeal, sealStage)

-- ── Rust PIRTM types (ported) ─────────────────────────────────

-- | PIRTM error, mirroring the Rust PirtnError enum.
-- EmptyGateSequence is NOT in the Rust enum: it is the D9
-- correction (Rust returns Ok for a program lowering to
-- zero gates; this port fails honestly instead).
-- InvalidShape exists in the Rust enum but is never
-- constructed by lower_to_circuit; it is retained here
-- for fidelity to the source enum.
data PirtmError
    = InvalidShape
    | QubitOutOfBounds Int
    | EmptyProgram
    | EmptyGateSequence
    deriving (Show, Eq)

-- | Tensor operation IR, mirroring the Rust TensorOp enum.
data TensorOp
    = MatMul { opA :: Int, opB :: Int, opC :: Int }
    | Add { opA :: Int, opB :: Int, opOut :: Int }
    | Contract { opA :: Int, opB :: Int, opOut :: Int, opAxis :: Int }
    | Permute { opInput :: Int, opOut :: Int, opAxes :: [Int] }
    | ScalarMul { opTensor :: Int, opOut :: Int, opScalar :: Integer }
    | Reshape { opInput :: Int, opShape :: [Int] }
    deriving (Show, Eq)

-- | PIRTM program: a sequence of tensor operations over a
-- number of tensors. Mirrors the Rust PirtnProgram struct.
data PirtnProgram = PirtnProgram
    { progNumTensors :: Int
    , progOps :: [TensorOp]
    } deriving (Show, Eq)

-- | Count operations (Rust op_count).
progOpCount :: PirtnProgram -> Int
progOpCount = length . progOps

-- | Count qubits required (Rust qubit_count). Note this is
-- num_tensors, NOT max(num_tensors, 2): the circuit uses
-- max(n, 2) qubits, but qubit_count() returns num_tensors.
progQubitCount :: PirtnProgram -> Int
progQubitCount = progNumTensors

-- ── PIRTM gates (the lowered form) ────────────────────────────

-- | A lowered PIRTM gate. GateX / GateCnot are Boolean and
-- lower via Bdd.gateToBdd; GateHadamard / GateSwap are not
-- (see D4 / L1 / L2 in the header).
data PirtmGate
    = GateX Int
    | GateCnot Int Int
    | GateHadamard Int
    | GateSwap Int Int
    deriving (Show, Eq)

-- | Runtime Boolean-gate predicate (the Boolean invariant
-- is runtime-checked; see the Liquid note above).
gateIsBoolean :: PirtmGate -> Bool
gateIsBoolean (GateX _) = True
gateIsBoolean (GateCnot _ _) = True
gateIsBoolean (GateHadamard _) = False
gateIsBoolean (GateSwap _ _) = False

-- | Runtime all-Boolean check over a gate sequence.
gatesAreBoolean :: [PirtmGate] -> Bool
gatesAreBoolean = and . map gateIsBoolean

-- ── Liquid refinements ────────────────────────────────────────
-- The Boolean-gate invariant ("every gate in a MatMul/Add/
-- ScalarMul lowering is lowerable by Bdd.gateToBdd") is
-- checked at runtime by gatesAreBoolean and, decisively,
-- by the S6 -> S7 handoff (bddEquivalence runs
-- gateToBdd on every gate). It is NOT a Liquid refinement:
-- Liquid 0.8.10.7 cannot verify it here -- a recursive
-- boolean measure over [PirtmGate] fails (the measure's
-- own defining equation does not verify), and reflection
-- fails with "Unbound symbol is$..." on the datatype
-- constructors (the same reflection limitation recorded
-- in PUEIR-009 for data-type deconstruction). The
-- refinements below are the ones Liquid can check: exact
-- per-op gate counts, non-empty encodings, and the
-- non-empty lowered sequence. No refinement was weakened
-- to get SAFE; the Boolean invariant is runtime-checked
-- instead of Liquid-checked, and is recorded as such.

-- ── Lowering (port of PirtnProgram.lower_to_circuit) ──────────

-- | First index in the list that is out of bounds for a
-- circuit of n qubits (>= n). Nothing when all are in
-- bounds. (D6 correction: the caller names the offending
-- index in the error, where Rust reports the bound n.)
firstOutOfBounds :: Int -> [Int] -> Maybe Int
firstOutOfBounds n = find (>= n)

-- | MatMul lowering: field multiply modeled (per the Rust
-- doc comment) as a linear combination of a and b into c:
-- two CNOTs. See D10: identical to Add.
{-@ lowerMatMul :: Int -> Int -> Int -> {v:[PirtmGate] | len v == 2} @-}
lowerMatMul :: Int -> Int -> Int -> [PirtmGate]
lowerMatMul a b c = [GateCnot a c, GateCnot b c]

-- | Add lowering: field addition (XOR both inputs into
-- the output): two CNOTs.
{-@ lowerAdd :: Int -> Int -> Int -> {v:[PirtmGate] | len v == 2} @-}
lowerAdd :: Int -> Int -> Int -> [PirtmGate]
lowerAdd a b out = [GateCnot a out, GateCnot b out]

-- | Contract lowering: phase the contraction-axis wire
-- (Hadamard), then accumulate both inputs into the output.
-- The axis wire is supplied already clamped to (n-1) by
-- the caller (D7, ported faithfully).
{-@ lowerContract :: Int -> Int -> Int -> Int -> {v:[PirtmGate] | len v == 3} @-}
lowerContract :: Int -> Int -> Int -> Int -> [PirtmGate]
lowerContract a b out axisWire =
    [GateHadamard axisWire, GateCnot a out, GateCnot b out]

-- | Permute lowering: a SWAP network derived from the axis
-- permutation. D1 CORRECTED: the Rust loop emits SWAP(i,t)
-- for every (i,t) with i /= t, so a transposition is
-- emitted twice and cancels (net identity). Here each
-- unordered pair is emitted once (i < t). Out-of-range
-- axis entries are silently skipped, as in the Rust code
-- (i < n and target < n guard); the input/out fields are
-- bounds-checked by the caller but otherwise unused (D2).
lowerPermute :: Int -> [Int] -> [PirtmGate]
lowerPermute n axes =
    [ GateSwap i t
    | (i, t) <- zip [0 ..] axes
    , i < t
    , i < n
    , t < n
    ]

-- | ScalarMul lowering: bit-decompose the scalar; for each
-- set bit at position k, CNOT the tensor into
-- (out + k) clamped to (n-1) (D3, ported faithfully: a
-- scalar of 0 emits no gates, and distinct bits can
-- collide on wire n-1). Bit positions are 0..63 (u64).
lowerScalarMul :: Int -> Int -> Int -> Integer -> [PirtmGate]
lowerScalarMul n tensor out scalar =
    [ GateCnot tensor (min (out + b) (n - 1))
    | b <- [0 .. 63]
    , testBit scalar b
    ]

-- | Lower one tensor operation against a circuit of n
-- qubits. Bounds are checked before any gate is emitted,
-- mirroring the Rust checks (which precede the add_gate
-- calls whose results are ignored, D8).
lowerTensorOp :: Int -> TensorOp -> Either PirtmError [PirtmGate]
lowerTensorOp n (MatMul a b c) =
    case firstOutOfBounds n [a, b, c] of
      Just bad -> Left (QubitOutOfBounds bad)
      Nothing -> Right (lowerMatMul a b c)
lowerTensorOp n (Add a b out) =
    case firstOutOfBounds n [a, b, out] of
      Just bad -> Left (QubitOutOfBounds bad)
      Nothing -> Right (lowerAdd a b out)
lowerTensorOp n (Contract a b out axis) =
    case firstOutOfBounds n [a, b, out] of
      Just bad -> Left (QubitOutOfBounds bad)
      Nothing -> Right (lowerContract a b out (min axis (n - 1)))
lowerTensorOp n (Permute input out axes) =
    case firstOutOfBounds n [input, out] of
      Just bad -> Left (QubitOutOfBounds bad)
      Nothing -> Right (lowerPermute n axes)
lowerTensorOp n (ScalarMul tensor out scalar) =
    case firstOutOfBounds n [tensor, out] of
      Just bad -> Left (QubitOutOfBounds bad)
      Nothing -> Right (lowerScalarMul n tensor out scalar)
lowerTensorOp _ (Reshape _ _) = Right []

-- | Lower a whole program (port of lower_to_circuit). The
-- circuit has max(num_tensors, 2) qubits. An empty program
-- fails with EmptyProgram, as in Rust.
lowerProgram :: PirtnProgram -> Either PirtmError [PirtmGate]
lowerProgram prog
  | null (progOps prog) = Left EmptyProgram
  | otherwise =
      fmap concat (traverse (lowerTensorOp n) (progOps prog))
  where
    n = max (progNumTensors prog) 2

-- | Require a non-empty lowered gate sequence. D9
-- correction: a program that lowers to zero gates
-- (Reshape-only, or ScalarMul 0 only) fails here instead
-- of shipping an empty circuit that fails validation.
{-@ requireNonEmpty :: [PirtmGate] -> Either PirtmError {v:[PirtmGate] | len v > 0} @-}
requireNonEmpty :: [PirtmGate] -> Either PirtmError [PirtmGate]
requireNonEmpty [] = Left EmptyGateSequence
requireNonEmpty gs@(_ : _) = Right gs

-- ── Gate-sequence encoding (S6 output / S7 input) ─────────────

-- | Encode one gate: X<n>, C<c>,<t>, H<n>, S<c>,<t>.
{-@ encodeGate :: PirtmGate -> {v:String | len v > 0} @-}
encodeGate :: PirtmGate -> String
encodeGate (GateX t) = "X" ++ show t
encodeGate (GateCnot c t) = "C" ++ show c ++ "," ++ show t
encodeGate (GateHadamard t) = "H" ++ show t
encodeGate (GateSwap c t) = "S" ++ show c ++ "," ++ show t

-- | Encode a gate sequence, gates separated by ';'. An
-- empty list encodes to "" (the stage rejects that case
-- via requireNonEmpty before encoding; S7 also rejects
-- an empty sequence).
{-@ pirtmEncode :: xs:[PirtmGate] -> {v:String | len xs == 0 || len v > 0} @-}
pirtmEncode :: [PirtmGate] -> String
pirtmEncode [] = ""
pirtmEncode (g : gs) =
    encodeGate g ++ concatMap ((';' :) . encodeGate) gs

-- | Parse one gate token strictly. Anything else is
-- Nothing (no silent remapping of an unknown token).
decodeGate :: String -> Maybe PirtmGate
decodeGate ('X' : rest) = GateX <$> parseNat rest
decodeGate ('C' : rest) =
    case break (== ',') rest of
      (cs, ',' : ts) ->
        case (parseNat cs, parseNat ts) of
          (Just c, Just t) -> Just (GateCnot c t)
          _ -> Nothing
      _ -> Nothing
decodeGate ('H' : rest) = GateHadamard <$> parseNat rest
decodeGate ('S' : rest) =
    case break (== ',') rest of
      (cs, ',' : ts) ->
        case (parseNat cs, parseNat ts) of
          (Just c, Just t) -> Just (GateSwap c t)
          _ -> Nothing
      _ -> Nothing
decodeGate _ = Nothing

-- | Decode a gate sequence strictly. "" decodes to the
-- empty sequence; any malformed token fails the whole
-- decode (Nothing). Round-trip: pirtmDecode
-- (pirtmEncode gs) == Just gs for indices < 1e9.
pirtmDecode :: String -> Maybe [PirtmGate]
pirtmDecode "" = Just []
pirtmDecode s = traverse decodeGate (splitOn ';' s)

-- ── Boundary payload encoding (S6 input) ──────────────────────

-- | Split on a separator character (library fold; no
-- recursion in this module).
splitOn :: Char -> String -> [String]
splitOn sep s = foldr step [""] s
  where
    step c (x : xs)
      | c == sep = "" : x : xs
      | otherwise = (c : x) : xs
    step _ [] = [""]

-- | Parse a non-negative decimal integer strictly: the
-- string must be non-empty and all digits, and the value
-- must be <= 1e9 (indices are small; larger values are a
-- parse failure, not a wrap-around). Accumulates in
-- Integer so no overflow can slip through.
parseNat :: String -> Maybe Int
parseNat s
  | null s = Nothing
  | not (all isDigit s) = Nothing
  | otherwise =
      let v = foldl' step 0 s :: Integer
       in if v > 1000000000
            then Nothing
            else Just (fromInteger v)
  where
    step acc c = acc * 10 + toInteger (ord c - ord '0')

-- | Parse a u64 scalar strictly: non-empty digits, value
-- < 2^64.
parseScalar :: String -> Maybe Integer
parseScalar s
  | null s = Nothing
  | not (all isDigit s) = Nothing
  | otherwise =
      let v = foldl' step 0 s :: Integer
       in if v >= 18446744073709551616 then Nothing else Just v
  where
    step acc c = acc * 10 + toInteger (ord c - ord '0')

-- | Decode one tensor-operation token strictly.
decodeOp :: String -> Maybe TensorOp
decodeOp s =
    case words s of
      ["MUL", a, b, c] -> do
        a' <- parseNat a
        b' <- parseNat b
        c' <- parseNat c
        return (MatMul a' b' c')
      ["ADD", a, b, out] -> do
        a' <- parseNat a
        b' <- parseNat b
        out' <- parseNat out
        return (Add a' b' out')
      ["CON", a, b, out, axis] -> do
        a' <- parseNat a
        b' <- parseNat b
        out' <- parseNat out
        axis' <- parseNat axis
        return (Contract a' b' out' axis')
      ("PERM" : input : out : axes) -> do
        input' <- parseNat input
        out' <- parseNat out
        axes' <- traverse parseNat axes
        return (Permute input' out' axes')
      ["SMUL", tensor, out, scalar] -> do
        tensor' <- parseNat tensor
        out' <- parseNat out
        scalar' <- parseScalar scalar
        return (ScalarMul tensor' out' scalar')
      ("RESHAPE" : input : shape) -> do
        input' <- parseNat input
        shape' <- traverse parseNat shape
        return (Reshape input' shape')
      _ -> Nothing

-- | Decode the ops field: "" is the empty program (which
-- lowering then rejects as EmptyProgram); otherwise a
-- ';'-separated list with no empty tokens.
decodeOps :: String -> Maybe [TensorOp]
decodeOps "" = Just []
decodeOps s = traverse decodeOp (splitOn ';' s)

-- | Decode a Boundary artifact payload strictly into a
-- PIRTM program. Malformed input is Left with a message;
-- nothing is silently accepted.
decodeBoundary :: String -> Either String PirtnProgram
decodeBoundary payload =
    case splitOn '|' payload of
      ["PIRTMv1", nField, opsField] ->
        case stripPrefix "n=" nField of
          Just nStr ->
            case parseNat nStr of
              Just n ->
                case decodeOps opsField of
                  Just ops -> Right (PirtnProgram n ops)
                  Nothing ->
                    Left "malformed ops field in boundary payload"
              Nothing ->
                Left
                    "malformed n field in boundary payload (expected n=<non-negative integer>)"
          Nothing ->
            Left "malformed n field in boundary payload (expected n=...)"
      _ ->
        Left
            "malformed boundary payload (expected PIRTMv1|n=<num_tensors>|<ops>)"

-- | Encode one tensor operation (inverse of decodeOp for
-- well-formed programs).
encodeOp :: TensorOp -> String
encodeOp (MatMul a b c) =
    "MUL " ++ show a ++ " " ++ show b ++ " " ++ show c
encodeOp (Add a b out) =
    "ADD " ++ show a ++ " " ++ show b ++ " " ++ show out
encodeOp (Contract a b out axis) =
    "CON "
        ++ show a
        ++ " "
        ++ show b
        ++ " "
        ++ show out
        ++ " "
        ++ show axis
encodeOp (Permute input out axes) =
    "PERM "
        ++ show input
        ++ " "
        ++ show out
        ++ concatMap ((" " ++) . show) axes
encodeOp (ScalarMul tensor out scalar) =
    "SMUL " ++ show tensor ++ " " ++ show out ++ " " ++ show scalar
encodeOp (Reshape input shape) =
    "RESHAPE " ++ show input ++ concatMap ((" " ++) . show) shape

-- | Encode a program as a Boundary payload (inverse of
-- decodeBoundary for well-formed programs).
encodeBoundary :: PirtnProgram -> String
encodeBoundary prog =
    "PIRTMv1|n="
        ++ show (progNumTensors prog)
        ++ "|"
        ++ joinOps (progOps prog)
  where
    joinOps [] = ""
    joinOps (o : os) = encodeOp o ++ concatMap ((';' :) . encodeOp) os

-- ── The S6 stage ──────────────────────────────────────────────

-- | S6: Boundary -> PIRTM. Decode the Boundary payload
-- strictly, lower the program, require a non-empty gate
-- sequence, and emit the gate-sequence encoding. Any
-- failure is Left (StageFailed ...) naming the cause.
-- The canonical compiler wraps only successfully validated payloads.
pirtmStage :: String -> Either StageError (String)
pirtmStage art =
    case decodeBoundary (art) of
      Left err ->
        Left (StageFailed ("pirtmStage: boundary decode failed: " ++ err))
      Right prog ->
        case lowerProgram prog >>= requireNonEmpty of
          Left perr ->
            Left (StageFailed ("pirtmStage: " ++ show perr))
          Right gates ->
            Right ((pirtmEncode gates))

-- | The indexed S6 stage value.

-- ── Seal (S6 output, OmegaSeal canonical framing) ─────────────

-- | The native world image digest bound into S6 seals:
-- the SHA-256 of the saved Poplog world image
-- (poplog/world/world.img), the same value as
-- OmegaCompiler.omegaWorldDigest (not exported there, so
-- it is repeated here with its provenance cited).
pirtmWorldDigest :: String
pirtmWorldDigest =
    "c3e78ce0205adc2dbdcf715d16d8c0d60ace6232035403c14fea9636d5607834"

-- | The constitutional policy version bound into S6 seals.
pirtmPolicyVersion :: Int
pirtmPolicyVersion = 1

-- | Seal an S6 output payload: stage id 6, the genesis
-- previous-seal (the pipeline's earlier stages are
-- unimplemented and produce no seal, so the chain starts
-- at genesis here, as in OmegaCompiler.wormSeal),
-- evidence "pirtmCompile:PASS", policy version 1, and the
-- native world image digest. Verified by recomputation
-- via OmegaSeal.verifySeal.
pirtmSeal :: String -> StageSeal
pirtmSeal payload =
    sealStage
        6
        genesisSeal
        payload
        "pirtmCompile:PASS"
        pirtmPolicyVersion
        pirtmWorldDigest
