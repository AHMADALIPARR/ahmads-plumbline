-- | PUEIR-001 circuit layer.
-- Mirrors src/Quipper/Gates.hs (validation rules) and
-- src/Quipper/Circuit.hs (depth, counts, validation), and
-- src/QuantumDSL.hs (OpenQASM emission for supported gates).
-- Base only. No Quipper import.
module Pueir.Circuit
  ( GateError (..)
  , CircuitError (..)
  , validateGate
  , validateCircuit
  , addGate
  , circuitDepth
  , qubitCount
  , classicalBitCount
  , mkGate
  , mkGateInv
  , mkWire
  , toQASM
  ) where

import Data.List (nub)
import Data.Ratio (denominator, numerator)
import Data.Word (Word16, Word32)

import Pueir.Types

data GateError
  = UnknownGateCode Word16
  | InvalidControlCount Word16
  | InvalidTargetCount Word16
  | MissingParameter GateType
  | UnexpectedParameter GateType
  | InverseGateUnsupported GateType
  deriving (Eq, Show)

data CircuitError
  = GateValidationFailed GateError
  | EmptyCircuit
  | DuplicateWireId Word32
  | QubitCountMismatch Word32 Word32
  deriving (Eq, Show)

mkGate :: Word32 -> GateType -> [Word32] -> [Word32] -> Maybe Rational -> Gate
mkGate gid gt ctrls tgts p = Gate gid gt ctrls tgts p False

mkGateInv :: Word32 -> GateType -> [Word32] -> [Word32] -> Maybe Rational -> Gate
mkGateInv gid gt ctrls tgts p = Gate gid gt ctrls tgts p True

mkWire :: Word32 -> Word16 -> Word16 -> Bool -> Bool -> Wire
mkWire = Wire

-- | Validation rules copied from Gates.hs validateGate.
validateGate :: Gate -> Either GateError ()
validateGate g = do
  checkControls
  checkTargets
  checkParameter
  where
    checkControls =
      case gateType g of
        CNOT | length (controlQubits g) /= 1 -> Left (InvalidControlCount 1)
        CZ | length (controlQubits g) /= 1 -> Left (InvalidControlCount 1)
        Toffoli | length (controlQubits g) /= 2 -> Left (InvalidControlCount 2)
        ControlledU | null (controlQubits g) -> Left (InvalidControlCount 1)
        ControlledRz | null (controlQubits g) -> Left (InvalidControlCount 1)
        _ -> Right ()
    checkTargets =
      case gateType g of
        Measure | length (targetQubits g) /= 1 -> Left (InvalidTargetCount 1)
        SWAP | length (targetQubits g) /= 2 -> Left (InvalidTargetCount 2)
        _ | null (targetQubits g) -> Left (InvalidTargetCount 1)
        _ -> Right ()
    checkParameter =
      case (gateType g, parameter g) of
        (Rx, Nothing) -> Left (MissingParameter Rx)
        (Ry, Nothing) -> Left (MissingParameter Ry)
        (Rz, Nothing) -> Left (MissingParameter Rz)
        (ControlledRz, Nothing) -> Left (MissingParameter ControlledRz)
        (Hadamard, Just _) -> Left (UnexpectedParameter Hadamard)
        (PauliX, Just _) -> Left (UnexpectedParameter PauliX)
        _ -> Right ()

-- | Circuit validation, mirroring Circuit.hs validateCircuit.
validateCircuit :: Circuit -> Either CircuitError ()
validateCircuit c = do
  if null (gates c) then Left EmptyCircuit else Right ()
  mapM_ (\g -> case validateGate g of
                 Left e -> Left (GateValidationFailed e)
                 Right _ -> Right ()) (gates c)
  let ids = map wireId (wires c)
  if length ids /= length (nub ids)
    then Left (DuplicateWireId (head [x | x <- ids, length (filter (== x) ids) > 1]))
    else Right ()

addGate :: Circuit -> Gate -> Either CircuitError Circuit
addGate c g =
  case validateGate g of
    Left e -> Left (GateValidationFailed e)
    Right _ -> Right c { gates = gates c ++ [g] }

-- | Depth as in Circuit.hs: gates touching the most-used qubit.
circuitDepth :: Circuit -> Word32
circuitDepth c =
  let counts = foldl countQubit [] (gates c)
      maxCount = if null counts then 0 else maximum (map snd counts)
   in fromIntegral maxCount
  where
    countQubit acc g =
      let qs = controlQubits g ++ targetQubits g
       in foldl increment acc qs
    increment [] q = [(q, 1)]
    increment ((q', n) : rest) q
      | q' == q = (q', n + 1) : rest
      | otherwise = (q', n) : increment rest q

qubitCount :: Circuit -> Word32
qubitCount c = fromIntegral (length (filter (\w -> bitWidth w == 1) (wires c)))

classicalBitCount :: Circuit -> Word32
classicalBitCount c = fromIntegral (length (filter (\w -> bitWidth w > 1) (wires c)))

-- ---------------------------------------------------------------------------
-- OpenQASM 3.0 emission (QuantumDSL.toOpenQASM3 style, limited to
-- gates with a stdgates.inc spelling). Unsupported gates are rejected,
-- not approximated.
-- ---------------------------------------------------------------------------

toQASM :: String -> Circuit -> Either String String
toQASM name c = do
  body <- mapM renderGate (gates c)
  let n = fromIntegral (qubitCount c) :: Int
      hdr =
        [ "// Circuit: " ++ name
        , "OPENQASM 3.0;"
        , "include \"stdgates.inc\";"
        , "qubit[" ++ show n ++ "] q;"
        , "bit[" ++ show n ++ "] c;"
        , ""
        ]
  Right (unlines (hdr ++ body))
  where
    renderGate g
      | gateInverse g = Left ("QASM: inverse gate has no stdgates spelling: " ++ show (gateType g))
      | otherwise = case gateType g of
          Hadamard -> single "h" g
          PauliX -> single "x" g
          PauliY -> single "y" g
          PauliZ -> single "z" g
          S -> single "s" g
          T -> single "t" g
          Rx -> paramGate "rx" g
          Ry -> paramGate "ry" g
          Rz -> paramGate "rz" g
          CNOT -> twoQ "cx" g
          CZ -> twoQ "cz" g
          SWAP -> case targetQubits g of
            [a, b] -> Right ("swap q[" ++ show a ++ "], q[" ++ show b ++ "];")
            _ -> Left "QASM: SWAP needs exactly two targets"
          Measure -> case targetQubits g of
            [q] -> Right ("c[" ++ show q ++ "] = measure q[" ++ show q ++ "];")
            _ -> Left "QASM: measure needs exactly one target"
          _ -> Left ("QASM: unsupported gate: " ++ show (gateType g))
    single nm g = case targetQubits g of
      [q] -> Right (nm ++ " q[" ++ show q ++ "];")
      _ -> Left ("QASM: " ++ nm ++ " needs exactly one target")
    paramGate nm g = case (targetQubits g, parameter g) of
      ([q], Just p) -> Right (nm ++ "(" ++ showRational p ++ ") q[" ++ show q ++ "];")
      (_, Nothing) -> Left ("QASM: " ++ nm ++ " needs a parameter")
      _ -> Left ("QASM: " ++ nm ++ " needs exactly one target")
    twoQ nm g = case (controlQubits g, targetQubits g) of
      ([c], [t]) -> Right (nm ++ " q[" ++ show c ++ "], q[" ++ show t ++ "];")
      _ -> Left ("QASM: " ++ nm ++ " needs one control and one target")

showRational :: Rational -> String
showRational r
  | denominator r == 1 = show (numerator r)
  | otherwise = show (numerator r) ++ "/" ++ show (denominator r)
