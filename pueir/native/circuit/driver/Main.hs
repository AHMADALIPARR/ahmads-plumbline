-- PUEIR-001 Phase 14 continuation driver (isolated workspace).
-- Base only. No Quipper, no external packages. Tests the EXISTING
-- implementations in Quipper.Gates / Quipper.Circuit / Quipper.Turing
-- (copies with re-commented headers; Circuit.hs has the one-line
-- Word16 import repair) and the DemonHole recursion structure as a
-- typed circuit trace. Does NOT re-run the SEDP-006 Gates/Couplings
-- driver assertions (gate-type / wire-type code round-trips).
module Main where

import Control.Exception (SomeException, evaluate, try)
import Data.Ratio (Rational, (%), numerator, denominator)
import Data.Word (Word16, Word32)
import System.Environment (getArgs)
import System.Exit (exitFailure, exitSuccess)
import System.IO (BufferMode (LineBuffering), hPutStrLn, hSetBuffering, stderr, stdout)

import SExpr
import Quipper.Circuit
import Quipper.Gates
import Quipper.Turing

-- ---------------------------------------------------------------------------
-- Assertion harness: every check prints PASS/FAIL and is counted.
-- ---------------------------------------------------------------------------

data Counts = Counts { passed :: Int, failed :: Int }

emptyCounts :: Counts
emptyCounts = Counts 0 0

check :: Counts -> String -> Bool -> IO Counts
check cs name True = do
  putStrLn ("PASS " ++ name)
  return cs { passed = passed cs + 1 }
check cs name False = do
  putStrLn ("FAIL " ++ name)
  return cs { failed = failed cs + 1 }

checkEq :: (Eq a, Show a) => Counts -> String -> a -> a -> IO Counts
checkEq cs name expected actual =
  check cs (name ++ " (expected " ++ show expected ++ ", got " ++ show actual ++ ")")
        (expected == actual)

finish :: Counts -> IO ()
finish cs = do
  putStrLn ("checks passed: " ++ show (passed cs) ++ ", failed: " ++ show (failed cs))
  if failed cs == 0 then exitSuccess else exitFailure

-- ---------------------------------------------------------------------------
-- Helpers: gates and wires.
-- ---------------------------------------------------------------------------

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

-- Evaluate validateCircuit strictly enough to surface a crash (the
-- original's duplicate-wire branch calls head on an empty list; see
-- evidence). Returns Left "CRASH: ..." instead of killing the driver.
safeValidateCircuit :: Circuit -> IO (Either String (Either CircuitError ()))
safeValidateCircuit c = do
  r <- try (evaluate (forceResult (validateCircuit c)))
    :: IO (Either SomeException (Either CircuitError ()))
  case r of
    Left e -> return (Left ("CRASH: " ++ show e))
    Right v -> return (Right v)
  where
    forceResult (Left (DuplicateWireId w)) = w `seq` Left (DuplicateWireId w)
    forceResult (Left (GateValidationFailed e)) = e `seq` Left (GateValidationFailed e)
    forceResult (Left (QubitCountMismatch a b)) = a `seq` b `seq` Left (QubitCountMismatch a b)
    forceResult x = x

-- A small valid circuit: H on q0, CNOT q0->q1, H on q0.
sampleCircuit :: Circuit
sampleCircuit = Circuit
  { Quipper.Circuit.circuitId = 1
  , gates =
      [ mkGate 1 Hadamard [] [0] Nothing
      , mkGate 2 CNOT [0] [1] Nothing
      , mkGate 3 Hadamard [] [0] Nothing
      ]
  , wires =
      [ mkWire 1 Qubit 1 False False
      , mkWire 2 Qubit 1 False False
      , mkWire 3 Classical 2 False False
      ]
  }

-- ---------------------------------------------------------------------------
-- Section 2: native Haskell Turing recovery.
-- ---------------------------------------------------------------------------

turingChecks :: IO Counts
turingChecks = do
  cs0 <- return emptyCounts
  -- Gate arity.
  cs1 <- checkEq cs0 "gate-arity: valid Hadamard"
    (Right ()) (validateGate (mkGate 1 Hadamard [] [0] Nothing))
  cs2 <- checkEq cs1 "gate-arity: CNOT 0 controls rejected"
    (Left (InvalidControlCount 1))
    (validateGate (mkGate 2 CNOT [] [1] Nothing))
  cs3 <- checkEq cs2 "gate-arity: CNOT 1 control valid"
    (Right ()) (validateGate (mkGate 2 CNOT [0] [1] Nothing))
  cs4 <- checkEq cs3 "gate-arity: Toffoli 1 control rejected"
    (Left (InvalidControlCount 2))
    (validateGate (mkGate 3 Toffoli [0] [1, 2] Nothing))
  cs5 <- checkEq cs4 "gate-arity: Toffoli 2 controls valid"
    (Right ()) (validateGate (mkGate 3 Toffoli [0, 1] [2] Nothing))
  cs6 <- checkEq cs5 "gate-arity: SWAP 1 target rejected"
    (Left (InvalidTargetCount 2))
    (validateGate (mkGate 4 SWAP [] [0] Nothing))
  cs7 <- checkEq cs6 "gate-arity: SWAP 2 targets valid"
    (Right ()) (validateGate (mkGate 4 SWAP [] [0, 1] Nothing))
  cs8 <- checkEq cs7 "gate-arity: Rx missing parameter rejected"
    (Left (MissingParameter Rx))
    (validateGate (mkGate 5 Rx [] [0] Nothing))
  cs9 <- checkEq cs8 "gate-arity: Rx with parameter valid"
    (Right ()) (validateGate (mkGate 5 Rx [] [0] (Just 0.5)))
  cs10 <- checkEq cs9 "gate-arity: Hadamard with parameter rejected"
    (Left (UnexpectedParameter Hadamard))
    (validateGate (mkGate 6 Hadamard [] [0] (Just 0.5)))
  cs11 <- checkEq cs10 "gate-arity: Measure 2 targets rejected"
    (Left (InvalidTargetCount 1))
    (validateGate (mkGate 7 Measure [] [0, 1] Nothing))
  cs12 <- checkEq cs11 "gate-arity: gate with no targets rejected"
    (Left (InvalidTargetCount 1))
    (validateGate (mkGate 8 Hadamard [] [] Nothing))
  -- Wire validation / circuit construction.
  cs13 <- checkEq cs12 "circuit: sample validates"
    (Right ()) (validateCircuit sampleCircuit)
  dupResult <- safeValidateCircuit
    (sampleCircuit { wires = wires sampleCircuit ++ [mkWire 1 Qubit 1 False False] })
  cs14 <- checkEq cs13 "circuit: duplicate wire id rejected as Left (DuplicateWireId 1)"
    (Right (Left (DuplicateWireId 1))) dupResult
  cs15 <- checkEq cs14 "circuit: empty circuit rejected"
    (Left EmptyCircuit)
    (validateCircuit (Circuit 9 [] []))
  cs16 <- checkEq cs15 "circuit: addGate valid appends"
    4 (length (gates (either (error "addGate failed") id
      (addGate sampleCircuit (mkGate 4 PauliX [] [1] Nothing)))))
  cs17 <- checkEq cs16 "circuit: addGate invalid rejected"
    (Left (GateValidationFailed (InvalidControlCount 1)))
    (addGate sampleCircuit (mkGate 4 CNOT [] [1] Nothing))
  -- Reversal, depth, counts.
  cs18 <- checkEq cs17 "circuit: reverseCircuit reverses gate order"
    [3, 2, 1] (map gateId (gates (reverseCircuit sampleCircuit)))
  cs19 <- checkEq cs18 "circuit: double reversal is identity"
    sampleCircuit (reverseCircuit (reverseCircuit sampleCircuit))
  cs20 <- checkEq cs19 "circuit: depth of sample is 3 (q0 touched 3x)"
    3 (circuitDepth sampleCircuit)
  cs21 <- checkEq cs20 "circuit: depth of empty circuit is 0"
    0 (circuitDepth (Circuit 9 [] []))
  cs22 <- checkEq cs21 "circuit: qubit count is 2"
    2 (qubitCount sampleCircuit)
  cs23 <- checkEq cs22 "circuit: classical bit count is 1"
    1 (classicalBitCount sampleCircuit)
  cs24 <- checkEq cs23 "circuit: identity returns the circuit"
    (Right sampleCircuit) (identity sampleCircuit)
  -- Manifest validation.
  let goodManifest = Manifest 1 1 1 3 3
  cs25 <- checkEq cs24 "manifest: valid manifest"
    (Right ()) (validateManifest goodManifest)
  cs26 <- checkEq cs25 "manifest: id 0 maps to ErrInvalidMagic"
    (Left ErrInvalidMagic) (validateManifest goodManifest { manifestId = 0 })
  cs27 <- checkEq cs26 "manifest: circuit 0 maps to ErrEmptyCircuit"
    (Left ErrEmptyCircuit) (validateManifest goodManifest { Quipper.Turing.circuitId = 0 })
  cs28 <- checkEq cs27 "manifest: retries 101 maps to ErrUnsupportedVersion"
    (Left ErrUnsupportedVersion) (validateManifest goodManifest { maxRetries = 101 })
  -- Trace validation.
  let goodTrace = Trace 1 1 100 100
  cs29 <- checkEq cs28 "trace: valid trace"
    (Right ()) (validateTrace goodTrace)
  cs30 <- checkEq cs29 "trace: id 0 maps to ErrInvalidMagic"
    (Left ErrInvalidMagic) (validateTrace goodTrace { traceId = 0 })
  cs31 <- checkEq cs30 "trace: 0 shots maps to ErrEmptyCircuit"
    (Left ErrEmptyCircuit) (validateTrace goodTrace { totalShots = 0 })
  cs32 <- checkEq cs31 "trace: success > shots maps to ErrChecksumMismatch"
    (Left ErrChecksumMismatch) (validateTrace goodTrace { successCount = 101 })
  -- Error-code mapping.
  cs33 <- check cs32 "error-codes: all 10 TuringErrors round-trip through codes"
    (all (\e -> fromErrorCode (errorCode e) == Just e)
      [ErrNone, ErrInvalidMagic, ErrUnsupportedVersion, ErrChecksumMismatch,
       ErrGateCountMismatch, ErrWireCountMismatch, ErrEmptyCircuit,
       ErrInvalidGate, ErrDuplicateWire, ErrQubitCountMismatch])
  cs34 <- checkEq cs33 "error-codes: code 10 is unknown"
    Nothing (fromErrorCode 10)
  cs35 <- checkEq cs34 "error-codes: code of ErrNone is 0"
    0 (errorCode ErrNone)
  cs36 <- checkEq cs35 "error-codes: code of ErrQubitCountMismatch is 9"
    9 (errorCode ErrQubitCountMismatch)
  cs37 <- checkEq cs36 "error-codes: validateSemantics empty -> ErrEmptyCircuit"
    ErrEmptyCircuit (validateSemantics (Circuit 9 [] []))
  cs38 <- checkEq cs37 "error-codes: validateSemantics valid -> ErrNone"
    ErrNone (validateSemantics sampleCircuit)
  cs39 <- checkEq cs38 "error-codes: fromCircuitError maps EmptyCircuit"
    ErrEmptyCircuit (fromCircuitError EmptyCircuit)
  cs40 <- checkEq cs39 "error-codes: fromCircuitError maps DuplicateWireId"
    ErrDuplicateWire (fromCircuitError (DuplicateWireId 0))
  cs41 <- checkEq cs40 "error-codes: fromCircuitError maps GateValidationFailed"
    ErrInvalidGate (fromCircuitError (GateValidationFailed (InvalidControlCount 1)))
  return cs41

-- ---------------------------------------------------------------------------
-- S-expression encoding of typed records (Phase 14, section 4).
-- Canonical forms (single source of truth for both languages):
--   (gate (id 1) (type Hadamard) (controls) (targets 0) (parameter none))
--   (wire (id 0) (type Qubit) (bitwidth 1) (input false) (output false))
--   (circuit (id 1) (gates <gate>...) (wires <wire>...))
--   (manifest (id 1) (job 1) (circuit 1) (instructions 3) (retries 3))
--   (trace (id 1) (circuit 1) (shots 100) (success 100))
-- ---------------------------------------------------------------------------

showBool :: Bool -> String
showBool True = "true"
showBool False = "false"

readBool :: String -> Maybe Bool
readBool "true" = Just True
readBool "false" = Just False
readBool _ = Nothing

-- Rational atoms print as "1/2" (reduced); integers as "1".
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

readDouble :: String -> Maybe Double
readDouble s = case reads s :: [(Double, String)] of
  [(d, "")] -> Just d
  _ -> Nothing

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
    atomText (Atom a) = Just a
    atomText _ = Nothing
    listToMaybe [] = Nothing
    listToMaybe (x : _) = Just x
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
  where
    atomText (Atom a) = Just a
    atomText _ = Nothing
    listToMaybe [] = Nothing
    listToMaybe (x : _) = Just x
    readWord16 s = case reads s :: [(Integer, String)] of
      [(n, "")] | n >= 0 && n <= 65535 -> Just (fromIntegral n)
      _ -> Nothing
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
  where
    atomText (Atom a) = Just a
    atomText _ = Nothing
    listToMaybe [] = Nothing
    listToMaybe (x : _) = Just x
decodeCircuit _ = Left "not a circuit form"

-- ---------------------------------------------------------------------------
-- S-expression round-trip checks.
-- ---------------------------------------------------------------------------

sexprChecks :: IO Counts
sexprChecks = do
  let c0 = encodeCircuit sampleCircuit
  cs0 <- check emptyCounts "sexpr: parse(print(circuit)) == circuit"
    (parseSExpr (printSExpr c0) == Right c0)
  cs1 <- check cs0 "sexpr: print is deterministic and idempotent"
    (printSExpr (normalize c0) == printSExpr c0)
  cs2 <- checkEq cs1 "sexpr: decode(encode(circuit)) == circuit"
    (Right sampleCircuit) (decodeCircuit c0)
  let m0 = encodeManifest (Manifest 1 1 1 3 3)
  cs3 <- check cs2 "sexpr: parse(print(manifest)) == manifest"
    (parseSExpr (printSExpr m0) == Right m0)
  let t0 = encodeTrace (Trace 1 1 100 100)
  cs4 <- check cs3 "sexpr: parse(print(trace)) == trace"
    (parseSExpr (printSExpr t0) == Right t0)
  cs5 <- check cs4 "sexpr: malformed input rejected"
    (case parseSExpr "(circuit (id 1)" of Left _ -> True; Right _ -> False)
  cs6 <- check cs5 "sexpr: unknown operator form still parses as data (no eval)"
    (parseSExpr "(frobnicate 1 2)" == Right (List [Atom "frobnicate", Atom "1", Atom "2"]))
  return cs6

-- ---------------------------------------------------------------------------
-- Section 6: DemonHole recursion as a typed circuit trace.
-- Mirrors src/AhmadsPlumbline/DemonHole.hs step for step, at the level
-- of typed Gate records. NOT a Quipper execution: Quipper's Circ monad,
-- qmultigate, swap-as-circuit-op and reverse_geometry are represented
-- structurally (see notes below). The recursion, gate order, split,
-- thetas and register subdivision follow the source exactly.
--
-- Source facts (verified against the file this turn):
--   theta-base  = g * beta   (base case, N=1)
--   theta-cross = g / n      (Step 3, cross-coupling)
--   gjw theta qD qSH = CNOT qD qSH; RZ theta qSH; CNOT qD qSH
--   scramble [] = []; scramble [_] = []
--   scramble (q1:q2:qs) = H q1; CNOT q1 q2; T q2;
--                          scramble (q2:qs); scramble (q1:qs)
--   base N=1: gjw theta-base; SWAP qD qSH
--   recurse: splitAt half; scramble D; scramble SH; recurse left;
--            recurse right; cross-couple all pairs; unscramble both
--   (unscramble = reverse_geometry (scramble_register ...)).
-- Open question recorded, not resolved: Quipper's reverse_geometry may
-- invert each gate as well as reversing order (T -> T-dagger, which has
-- no local GateType). The fixture emits the reversed list WITHOUT gate
-- inversion, i.e. local reverseCircuit semantics, and labels it so.
-- ---------------------------------------------------------------------------

type GateEmit = ([Gate], Int)

freshGate :: Int -> GateType -> [Word32] -> [Word32] -> Maybe Double -> (Gate, Int)
freshGate n gt cs ts p = (mkGate (fromIntegral n) gt cs ts p, n + 1)

gjwTrace :: Rational -> Word32 -> Word32 -> Int -> GateEmit
gjwTrace theta qD qSH n0 =
  let (g1, n1) = freshGate n0 CNOT [qD] [qSH] Nothing
      (g2, n2) = freshGate n1 Rz [] [qSH] (Just (fromRational theta))
      (g3, n3) = freshGate n2 CNOT [qD] [qSH] Nothing
  in ([g1, g2, g3], n3)

scrambleTrace :: [Word32] -> Int -> GateEmit
scrambleTrace [] n = ([], n)
scrambleTrace [_] n = ([], n)
scrambleTrace (q1 : q2 : qs) n0 =
  let (g1, n1) = freshGate n0 Hadamard [] [q1] Nothing
      (g2, n2) = freshGate n1 CNOT [q1] [q2] Nothing
      (g3, n3) = freshGate n2 T [] [q2] Nothing
      (g4, n4) = scrambleTrace (q2 : qs) n3
      (g5, n5) = scrambleTrace (q1 : qs) n4
  in ([g1, g2, g3] ++ g4 ++ g5, n5)

-- Renumber a gate list sequentially from n (re-emission in reverse
-- order keeps fresh ids; the original ids are not reused).
renumber :: [Gate] -> Int -> GateEmit
renumber [] n = ([], n)
renumber (g : gs) n =
  let (rest, n') = renumber gs (n + 1)
  in (g { gateId = fromIntegral n } : rest, n')

demonholeTrace :: Rational -> Rational -> Int -> Int -> Either String [Gate]
demonholeTrace _ _ nD nSH
  | nD /= nSH = Left "Topology Error: Hilbert Space Dimension Mismatch!"
demonholeTrace g beta n _
  | n < 0 = Left "negative register size"
  | n == 0 = Right []
  | otherwise = Right (fst (goRegs g beta dRegs sRegs 1))
  where
    -- Int ranges first, then convert: a Word32 range [0 .. -1] would
    -- wrap to [0 .. 4294967295] (the N=0 case OOM-killed the first
    -- driver run). Int [0 .. -1] is [].
    dRegs = map fromIntegral [0 .. n - 1] :: [Word32]
    sRegs = map fromIntegral [n .. 2 * n - 1] :: [Word32]

-- Explicit-register recursion. Equal-length registers are guaranteed
-- by demonholeTrace; the final clause is unreachable in that case
-- (present only to keep the match total under -Wall).
goRegs :: Rational -> Rational -> [Word32] -> [Word32] -> Int -> GateEmit
goRegs _ _ [] [] n = ([], n)
goRegs g beta [qD] [qSH] n0 =
  let (gs, n1) = gjwTrace (g * beta) qD qSH n0
      (sw, n2) = freshGate n1 SWAP [] [qD, qSH] Nothing
  in (gs ++ [sw], n2)
goRegs g beta qD qSH n0 =
  let n' = length qD
      half = n' `div` 2
      (dL, dR) = splitAt half qD
      (sL, sR) = splitAt half qSH
      (scD, n1) = scrambleTrace qD n0
      (scS, n2) = scrambleTrace qSH n1
      (recL, n3) = goRegs g beta dL sL n2
      (recR, n4) = goRegs g beta dR sR n3
      (cross, n5) = crossCouple g n' qD qSH n4
      (unD, n6) = renumber (reverse scD) n5
      (unS, n7) = renumber (reverse scS) n6
  in (scD ++ scS ++ recL ++ recR ++ cross ++ unD ++ unS, n7)
goRegs _ _ _ _ n = ([], n)

crossCouple :: Rational -> Int -> [Word32] -> [Word32] -> Int -> GateEmit
crossCouple _ _ [] [] n = ([], n)
crossCouple g n' (qd : qds) (qsh : qshs) n0 =
  let (gs, n1) = gjwTrace (g / fromIntegral n') qd qsh n0
      (rest, n2) = crossCouple g n' qds qshs n1
  in (gs ++ rest, n2)
crossCouple _ _ _ _ n = ([], n)

-- DemonHole expression form (PUEIR-001 section 9, proposed interface).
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

-- ---------------------------------------------------------------------------
-- Section 6: DemonHole integration fixture.
-- Fixture parameters (explicit, finite): g = 1/2, beta = 1, eps = 1/100.
-- theta-base = g*beta = 1/2; theta-cross = g/n (1/4 at N=2, 1/6 at N=3).
-- The emitted Trace is EMPTY (0 shots): no execution has occurred, and
-- validateTrace correctly rejects it as ErrEmptyCircuit. That rejection
-- is asserted here; a trace claiming executed shots would be fabricated.
-- ---------------------------------------------------------------------------

demonholeChecks :: String -> IO Counts
demonholeChecks outPath = do
  let g = 1 % 2
      beta = 1 % 1
      eps = 1 % 100
  cs0 <- check emptyCounts "demonhole: expression form parses and prints canonically"
    (parseSExpr (printSExpr (demonholeSExpr g beta eps 2)) == Right (demonholeSExpr g beta eps 2))
  cs1 <- case demonholeTrace g beta 2 2 of
    Left e -> check cs0 ("demonhole: N=2 trace failed: " ++ e) False
    Right gates -> do
      let circ = Circuit 1 gates
            [ mkWire 1 Qubit 1 False False
            , mkWire 2 Qubit 1 False False
            , mkWire 3 Qubit 1 False False
            , mkWire 4 Qubit 1 False False
            ]
          thetas = [p | Gate { gateType = Rz, parameter = Just p } <- gates]
          rzCount = length thetas
      c1 <- checkEq cs0 "demonhole: N=2 gate count is 26" 26 (length gates)
      c2 <- checkEq c1 "demonhole: N=2 RZ count is 4 (2 base gjw + 2 cross gjw)" 4 rzCount
      c3 <- check c2 "demonhole: theta-base 0.5 present"
        (0.5 `elem` thetas)
      c4 <- check c3 "demonhole: theta-cross 0.25 present"
        (0.25 `elem` thetas)
      c5 <- check c4 "demonhole: all gates validate"
        (all (\gt -> validateGate gt == Right ()) gates)
      c6 <- checkEq c5 "demonhole: circuit validates"
        (Right ()) (validateCircuit circ)
      c7 <- checkEq c6 "demonhole: qubit count is 4"
        4 (qubitCount circ)
      -- Depth by hand count (most-touched qubit is s1 with 11 touches;
      -- see evidence file for the per-qubit tally).
      c8 <- checkEq c7 "demonhole: depth is 11"
        11 (circuitDepth circ)
      c9 <- checkEq c8 "demonhole: circuit S-expr round-trips"
        (Right circ) (decodeCircuit (encodeCircuit circ))
      let man = Manifest 1 1 1 (fromIntegral (length gates)) 3
      c10 <- checkEq c9 "demonhole: manifest validates"
        (Right ()) (validateManifest man)
      c11 <- checkEq c10 "demonhole: empty trace is rejected as ErrEmptyCircuit (no execution)"
        (Left ErrEmptyCircuit) (validateTrace (Trace 1 1 0 0))
      -- Write the cross-language fixture: the canonical circuit S-expr.
      writeFile outPath (printSExpr (encodeCircuit circ) ++ "\n")
      c12 <- check c11 ("demonhole: cross-fixture written to " ++ outPath) True
      return c12
  cs2 <- case demonholeTrace g beta 1 1 of
    Left e -> check cs1 ("demonhole: N=1 trace failed: " ++ e) False
    Right gates -> do
      c1 <- checkEq cs1 "demonhole: N=1 gate count is 4 (CNOT,RZ,CNOT,SWAP)" 4 (length gates)
      c2 <- checkEq c1 "demonhole: N=1 theta is 0.5"
        [0.5] [p | Gate { gateType = Rz, parameter = Just p } <- gates]
      return c2
  cs3 <- case demonholeTrace g beta 0 0 of
    Left e -> check cs2 ("demonhole: N=0 trace failed: " ++ e) False
    Right gates -> checkEq cs2 "demonhole: N=0 gate count is 0" 0 (length gates)
  cs4 <- case demonholeTrace g beta 3 3 of
    Left e -> check cs3 ("demonhole: N=3 trace failed: " ++ e) False
    Right gates -> do
      c1 <- checkEq cs3 "demonhole: N=3 gate count is 75" 75 (length gates)
      c2 <- check c1 "demonhole: N=3 theta-cross 1/6 present"
        ((1 / 6 :: Double) `elem` [p | Gate { gateType = Rz, parameter = Just p } <- gates])
      return c2
  cs5 <- checkEq cs4 "demonhole: unequal registers rejected with topology error"
    (Left "Topology Error: Hilbert Space Dimension Mismatch!")
    (demonholeTrace g beta 2 3)
  return cs5

-- ---------------------------------------------------------------------------
-- Section 4 (Haskell side): cross-language check.
-- Reads the Go-written (decoded-circuit ...) form, reconstructs the
-- circuit, and compares it against the N=2 DemonHole fixture circuit.
-- ---------------------------------------------------------------------------

crosscheckChecks :: String -> IO Counts
crosscheckChecks path = do
  content <- readFile path
  cs0 <- return emptyCounts
  case parseSExpr content of
    Left e -> check cs0 ("crosscheck: parse failed: " ++ e) False
    Right form@(List (Atom "decoded-circuit" : fields)) -> do
      let expected = case demonholeTrace (1 % 2) (1 % 1) 2 2 of
            Right gs -> Circuit 1 gs
              [ mkWire 1 Qubit 1 False False
              , mkWire 2 Qubit 1 False False
              , mkWire 3 Qubit 1 False False
              , mkWire 4 Qubit 1 False False
              ]
            Left _ -> Circuit 1 [] []
      -- lookupField returns a field's VALUES (tail after the head atom);
      -- the circuit field's value IS the whole (circuit ...) form, so
      -- find that child directly instead of stripping its head.
      c1 <- case [k | k@(List (Atom "circuit" : _)) <- fields] of
        [circForm] -> case decodeCircuit circForm of
          Left e -> check cs0 ("crosscheck: decode failed: " ++ e) False
          Right circ -> do
            a <- checkEq cs0 "crosscheck: reconstructed circuit == fixture circuit"
              expected circ
            b <- checkEq a "crosscheck: canonical print matches fixture print"
              (printSExpr (encodeCircuit expected)) (printSExpr (encodeCircuit circ))
            return b
        _ -> check cs0 "crosscheck: circuit field malformed" False
      c2 <- case lookupField "depth" fields of
        Just [Atom d] -> case readWord32 d of
          Just dv -> checkEq c1 "crosscheck: Go depth == Haskell circuitDepth"
            (circuitDepth expected) dv
          Nothing -> check c1 "crosscheck: depth field unreadable" False
        _ -> check c1 "crosscheck: depth field missing" False
      c3 <- case lookupField "error-codes" fields of
        Just codes -> do
          let pairs = [ (n, errorCode e)
                      | (n, e) <- [ ("none", ErrNone)
                                  , ("invalid-magic", ErrInvalidMagic)
                                  , ("unsupported-version", ErrUnsupportedVersion)
                                  , ("checksum-mismatch", ErrChecksumMismatch)
                                  , ("gate-count-mismatch", ErrGateCountMismatch)
                                  , ("wire-count-mismatch", ErrWireCountMismatch)
                                  , ("empty-circuit", ErrEmptyCircuit)
                                  , ("invalid-gate", ErrInvalidGate)
                                  , ("duplicate-wire", ErrDuplicateWire)
                                  , ("qubit-count-mismatch", ErrQubitCountMismatch)
                                  ] ]
              got = [ (n, readWord32 v) | List [Atom n, Atom v] <- codes ]
          checkEq c2 "crosscheck: Go error codes == Haskell error codes"
            [(n, Just (fromIntegral c)) | (n, c) <- pairs] got
        Nothing -> check c2 "crosscheck: error-codes field missing" False
      return c3
    Right _ -> check cs0 "crosscheck: top form is not decoded-circuit" False

-- ---------------------------------------------------------------------------
-- Main: one mode per invocation; each invocation's exit code is its own
-- evidence (do not group modes in one shell pipeline when recording).
-- ---------------------------------------------------------------------------

main :: IO ()
main = do
  -- Line buffering: a crash must not lose the checks already printed.
  hSetBuffering stdout LineBuffering
  args <- getArgs
  case args of
    ["turing"] -> turingChecks >>= finish
    ["sexpr"] -> sexprChecks >>= finish
    ["demonhole"] -> demonholeChecks "../../kernel/go/cross-fixture.sexp" >>= finish
    ["demonhole", out] -> demonholeChecks out >>= finish
    ["crosscheck", path] -> crosscheckChecks path >>= finish
    ["all"] -> do
      c1 <- turingChecks
      c2 <- sexprChecks
      c3 <- demonholeChecks "../../kernel/go/cross-fixture.sexp"
      finish (Counts (passed c1 + passed c2 + passed c3)
                     (failed c1 + failed c2 + failed c3))
    _ -> do
      hPutStrLn stderr "usage: driver (turing|sexpr|demonhole [out]|crosscheck <file>|all)"
      exitFailure
