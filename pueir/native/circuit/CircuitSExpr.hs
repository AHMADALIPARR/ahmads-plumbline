-- S-expression encoding of typed records (shared codec for the
-- PUEIR-002 driver). Base only. Canonical forms (single source of
-- truth for both languages):
--   (gate (id 1) (type Hadamard) (controls) (targets 0) (parameter none))
--   (wire (id 0) (type Qubit) (bitwidth 1) (input false) (output false))
--   (circuit (id 1) (gates <gate>...) (wires <wire>...))
--   (manifest (id 1) (job 1) (circuit 1) (instructions 3) (retries 3))
--   (trace (id 1) (circuit 1) (shots 100) (success 100))
-- Wire ids in PUEIR-002 fixtures start at 1 (canonical contract).
module CircuitSExpr where

import Data.Ratio (denominator, numerator, (%))
import Data.Word (Word16, Word32)
import SExpr (SExpr (..), parseSExpr, printSExpr)
import Quipper.Circuit (Circuit (..), Wire (..))
import Quipper.Gates (Gate (..), GateType (..), WireType (..), wireTypeCode)
import Quipper.Turing (Manifest (..), Trace (..))

mkGate :: Word32 -> GateType -> [Word32] -> [Word32] -> Maybe Double -> Gate
mkGate gid gt cs ts p = Gate
  { gateId = gid
  , gateType = gt
  , controlQubits = cs
  , targetQubits = ts
  , parameter = p
  }

mkWire :: Word32 -> WireType -> Word16 -> Bool -> Bool -> Wire
mkWire wid wt bw i o = Wire
  { wireId = wid
  , wireType = wireTypeCode wt
  , bitWidth = bw
  , isInput = i
  , isOutput = o
  }

showBool :: Bool -> String
showBool True = "true"
showBool False = "false"

readBool :: String -> Maybe Bool
readBool "true" = Just True
readBool "false" = Just False
readBool _ = Nothing

printRational :: Rational -> String
printRational r
  | denominator r == 1 = show (numerator r)
  | otherwise = show (numerator r) ++ "/" ++ show (denominator r)

parseRational :: String -> Maybe Rational
parseRational s =
  case span (/= '/') s of
    (n, '/' : d) ->
      case (reads n :: [(Integer, String)], reads d :: [(Integer, String)]) of
        ([(ni, "")], [(di, "")]) -> if di == 0 then Nothing else Just (ni % di)
        _ -> Nothing
    (n, "") ->
      case reads n :: [(Integer, String)] of
        [(ni, "")] -> Just (ni % 1)
        _ -> Nothing
    _ -> Nothing

gateTypeName :: GateType -> String
gateTypeName Hadamard = "Hadamard"
gateTypeName PauliX = "PauliX"
gateTypeName PauliY = "PauliY"
gateTypeName PauliZ = "PauliZ"
gateTypeName S = "S"
gateTypeName T = "T"
gateTypeName SGate = "SGate"
gateTypeName TGate = "TGate"
gateTypeName Rx = "Rx"
gateTypeName Ry = "Ry"
gateTypeName Rz = "Rz"
gateTypeName CNOT = "CNOT"
gateTypeName CZ = "CZ"
gateTypeName SWAP = "SWAP"
gateTypeName Toffoli = "Toffoli"
gateTypeName Measure = "Measure"
gateTypeName ControlledU = "ControlledU"
gateTypeName ControlledRz = "ControlledRz"
gateTypeName QFT = "QFT"
gateTypeName QFTInverse = "QFTInverse"
gateTypeName TDagger = "TDagger"
gateTypeName ControlledPhase = "ControlledPhase"

parseGateType :: String -> Maybe GateType
parseGateType s = lookup s
  [ (gateTypeName g, g) | g <- [minBound .. maxBound] ]

wireTypeName :: WireType -> String
wireTypeName Qubit = "Qubit"
wireTypeName Classical = "Classical"
wireTypeName Mixed = "Mixed"

parseWireType :: String -> Maybe WireType
parseWireType s = lookup s
  [ (wireTypeName w, w) | w <- [minBound .. maxBound] ]

encodeGate :: Gate -> SExpr
encodeGate g = List
  [ Atom "gate"
  , List [Atom "id", Atom (show (gateId g))]
  , List [Atom "type", Atom (gateTypeName (gateType g))]
  , List (Atom "controls" : map (Atom . show) (controlQubits g))
  , List (Atom "targets" : map (Atom . show) (targetQubits g))
  , List [Atom "parameter", Atom (maybe "none" show (parameter g))]
  ]

encodeWire :: Wire -> SExpr
encodeWire w = List
  [ Atom "wire"
  , List [Atom "id", Atom (show (wireId w))]
  , List [Atom "type", Atom (wireTypeName (toEnum (fromIntegral (wireType w)) :: WireType))]
  , List [Atom "bitwidth", Atom (show (bitWidth w))]
  , List [Atom "input", Atom (showBool (isInput w))]
  , List [Atom "output", Atom (showBool (isOutput w))]
  ]

encodeCircuit :: Circuit -> SExpr
encodeCircuit c = List
  [ Atom "circuit"
  , List [Atom "id", Atom (show (Quipper.Circuit.circuitId c))]
  , List (Atom "gates" : map encodeGate (gates c))
  , List (Atom "wires" : map encodeWire (wires c))
  ]

encodeManifest :: Manifest -> SExpr
encodeManifest m = List
  [ Atom "manifest"
  , List [Atom "id", Atom (show (manifestId m))]
  , List [Atom "job", Atom (show (jobId m))]
  , List [Atom "circuit", Atom (show (Quipper.Turing.circuitId m))]
  , List [Atom "instructions", Atom (show (instructionCount m))]
  , List [Atom "retries", Atom (show (maxRetries m))]
  ]

encodeTrace :: Trace -> SExpr
encodeTrace t = List
  [ Atom "trace"
  , List [Atom "id", Atom (show (traceId t))]
  , List [Atom "circuit", Atom (show (traceCircuit t))]
  , List [Atom "shots", Atom (show (totalShots t))]
  , List [Atom "success", Atom (show (successCount t))]
  ]

-- Field lookup inside an encoded record: (key value...) -> [value...].
lookupField :: String -> [SExpr] -> Maybe [SExpr]
lookupField _ [] = Nothing
lookupField k (List (Atom h : rest) : xs)
  | h == k = Just rest
  | otherwise = lookupField k xs
lookupField k (_ : xs) = lookupField k xs

readWord32 :: String -> Maybe Word32
readWord32 s = case reads s :: [(Integer, String)] of
  [(n, "")] | n >= 0 && n <= 4294967295 -> Just (fromIntegral n)
  _ -> Nothing

readWord16 :: String -> Maybe Word16
readWord16 s = case reads s :: [(Integer, String)] of
  [(n, "")] | n >= 0 && n <= 65535 -> Just (fromIntegral n)
  _ -> Nothing

readDouble :: String -> Maybe Double
readDouble s = case reads s :: [(Double, String)] of
  [(d, "")] -> Just d
  _ -> Nothing

atomText :: SExpr -> Maybe String
atomText (Atom a) = Just a
atomText _ = Nothing

listToMaybe :: [a] -> Maybe a
listToMaybe [] = Nothing
listToMaybe (x : _) = Just x

decodeGate :: SExpr -> Either String Gate
decodeGate (List (Atom "gate" : fields)) = do
  gid <- maybe (Left "gate: missing id") Right
    (lookupField "id" fields >>= listToMaybe >>= atomText >>= readWord32)
  gtn <- maybe (Left "gate: missing type") Right
    (lookupField "type" fields >>= listToMaybe >>= atomText >>= parseGateType)
  cs <- maybe (Left "gate: missing controls") Right
    (lookupField "controls" fields >>= mapM (atomText >=> readWord32))
  ts <- maybe (Left "gate: missing targets") Right
    (lookupField "targets" fields >>= mapM (atomText >=> readWord32))
  p <- case lookupField "parameter" fields of
    Just [Atom "none"] -> Right Nothing
    Just [Atom v] -> maybe (Left "gate: bad parameter") (Right . Just) (readDouble v)
    _ -> Left "gate: missing parameter"
  return (mkGate gid gtn cs ts p)
  where
    (>=>) f g x = f x >>= g
decodeGate _ = Left "not a gate form"

decodeWire :: SExpr -> Either String Wire
decodeWire (List (Atom "wire" : fields)) = do
  wid <- maybe (Left "wire: missing id") Right
    (lookupField "id" fields >>= listToMaybe >>= atomText >>= readWord32)
  wtn <- maybe (Left "wire: missing type") Right
    (lookupField "type" fields >>= listToMaybe >>= atomText >>= parseWireType)
  bw <- maybe (Left "wire: missing bitwidth") Right
    (lookupField "bitwidth" fields >>= listToMaybe >>= atomText >>= readWord16)
  i <- maybe (Left "wire: missing input") Right
    (lookupField "input" fields >>= listToMaybe >>= atomText >>= readBool)
  o <- maybe (Left "wire: missing output") Right
    (lookupField "output" fields >>= listToMaybe >>= atomText >>= readBool)
  return (mkWire wid wtn bw i o)
decodeWire _ = Left "not a wire form"

decodeCircuit :: SExpr -> Either String Circuit
decodeCircuit (List (Atom "circuit" : fields)) = do
  cid <- maybe (Left "circuit: missing id") Right
    (lookupField "id" fields >>= listToMaybe >>= atomText >>= readWord32)
  gs <- case lookupField "gates" fields of
    Nothing -> Left "circuit: missing gates"
    Just gfs -> mapM decodeGate gfs
  ws <- case lookupField "wires" fields of
    Nothing -> Left "circuit: missing wires"
    Just wfs -> mapM decodeWire wfs
  return (Circuit cid gs ws)
decodeCircuit _ = Left "not a circuit form"

decodeManifest :: SExpr -> Either String Manifest
decodeManifest (List (Atom "manifest" : fields)) = do
  mid <- maybe (Left "manifest: missing id") Right
    (lookupField "id" fields >>= listToMaybe >>= atomText >>= readWord32)
  jid <- maybe (Left "manifest: missing job") Right
    (lookupField "job" fields >>= listToMaybe >>= atomText >>= readWord32)
  cid <- maybe (Left "manifest: missing circuit") Right
    (lookupField "circuit" fields >>= listToMaybe >>= atomText >>= readWord32)
  ic <- maybe (Left "manifest: missing instructions") Right
    (lookupField "instructions" fields >>= listToMaybe >>= atomText >>= readWord32)
  mr <- maybe (Left "manifest: missing retries") Right
    (lookupField "retries" fields >>= listToMaybe >>= atomText >>= readWord16)
  return (Manifest mid jid cid ic mr)
decodeManifest _ = Left "not a manifest form"

decodeTrace :: SExpr -> Either String Trace
decodeTrace (List (Atom "trace" : fields)) = do
  tid <- maybe (Left "trace: missing id") Right
    (lookupField "id" fields >>= listToMaybe >>= atomText >>= readWord32)
  cid <- maybe (Left "trace: missing circuit") Right
    (lookupField "circuit" fields >>= listToMaybe >>= atomText >>= readWord32)
  sh <- maybe (Left "trace: missing shots") Right
    (lookupField "shots" fields >>= listToMaybe >>= atomText >>= readWord32)
  sc <- maybe (Left "trace: missing success") Right
    (lookupField "success" fields >>= listToMaybe >>= atomText >>= readWord32)
  return (Trace tid cid sh sc)
decodeTrace _ = Left "not a trace form"

-- DemonHole expression form (PUEIR-001 section 9, proposed interface).
-- Geometry is a distinct node from the circuit; it carries no gates.
demonholeSExpr :: Rational -> Rational -> Rational -> Int -> SExpr
demonholeSExpr g beta eps n = List
  [ Atom "demonhole"
  , List [Atom "register", Atom "boundary", Atom (show n)]
  , List [Atom "register", Atom "shadow-horizon", Atom (show n)]
  , List [Atom "parameters"
    , List [Atom "coupling", Atom (printRational g)]
    , List [Atom "beta", Atom (printRational beta)]
    , List [Atom "epsilon", Atom (printRational eps)]]
  , List [Atom "geometry"
    , List [Atom "model", Atom "morris-thorne"]
    , List [Atom "throat-radius", Atom "1"]]
  , List [Atom "evolution"
    , List [Atom "scramble", Atom "boundary"]
    , List [Atom "recursive-partition"]
    , List [Atom "cross-couple"]
    , List [Atom "unscramble", Atom "boundary"]]
  , List [Atom "emit", Atom "circuit", Atom "manifest", Atom "trace", Atom "refinement-obligations"]
  ]

-- Re-export the parser/printer for convenience.
parseCircuitSExpr :: String -> Either String SExpr
parseCircuitSExpr = parseSExpr

printCircuitSExpr :: SExpr -> String
printCircuitSExpr = printSExpr
