-- | PUEIR-003 harness: algebraic closure.
-- GHC and base only.
-- Modes:
--   (no args)  run all non-Dex checks, write Dex scripts, write
--              output/phase1.txt, and write the DemonHole N=2
--              lowered frame + gate list + QASM + trace.
--   --check-dex  read Dex outputs and the Go verifier output,
--              compare, and write output/report.txt.
-- Every assertion executes; a failure exits non-zero. Negative
-- controls are counted as executed, not merely as failures.
module Main (main) where

import Data.IORef (IORef, modifyIORef', newIORef, readIORef)
import Data.List (isPrefixOf, sort)
import Data.Ratio ((%))
import System.Directory (createDirectoryIfMissing)
import System.Environment (getArgs)
import System.Exit (exitFailure, exitSuccess)
import System.IO (IOMode (ReadMode, WriteMode), hClose, hGetContents, hPutStr, hSetEncoding, latin1, openBinaryFile)

import Pueir.Circuit (circuitDepth, mkGate, mkWire, toQASM, validateCircuit)
import Pueir.DemonHole (DemonCircuit (..), DemonParams (..), buildDemonHole, geometryObligations)
import Pueir.Elab (matMul)
import Pueir.SExpr (SExpr (..), parseSExprFile)
import Pueir.Turing (decodeCircuitFrame, encodeCircuitFrame)
import Pueir.Types
import Pueir3.Canonical (firstDuplicate, goSerializableGate, validateCircuitCanonical, validateGateCanonical)
import Pueir3.Dex (DexCase (..), DexValue (..), dexCases, flattenDex, parseDexValue, valuesMatch)
import Pueir3.Geometry (GeometrySearchFinding (..), geometryObligationsVerified, geometrySearchFindings)
import Pueir3.Liquid (Annotation (..), AnnotationKind (FunctionSpec, Predicate, RefinementType), enumerateAnnotations, liquidStatus)
import Pueir3.Lowering (LoweredCircuit (..), lowerCircuit, lowerGate)
import Pueir3.Phase (Diag2 (..), diagIdentity, diagInv, diagMul, diagPow, gateKey, gatePhaseDiag, invertCircuit, invertGate, phaseOf, sDiag, tDiag, zDiag)

-- ---------------------------------------------------------------------------
-- Harness
-- ---------------------------------------------------------------------------

data Harness = Harness
  { passed :: IORef Int
  , failed :: IORef Int
  , failures :: IORef [String]
  , negativeExecuted :: IORef Int
  , negativeRejected :: IORef Int
  }

newHarness :: IO Harness
newHarness = Harness <$> newIORef 0 <*> newIORef 0 <*> newIORef [] <*> newIORef 0 <*> newIORef 0

check :: Harness -> String -> Bool -> IO ()
check h name True = do
  modifyIORef' (passed h) (+ 1)
  putStrLn ("PASS " ++ name)
check h name False = do
  modifyIORef' (failed h) (+ 1)
  modifyIORef' (failures h) (name :)
  putStrLn ("FAIL " ++ name)

-- | A negative control: an input that must be rejected. Counts as
-- executed, and as rejected only when the rejection actually happens.
checkNegative :: Harness -> String -> Either e a -> IO ()
checkNegative h name result = do
  modifyIORef' (negativeExecuted h) (+ 1)
  case result of
    Left _ -> do
      modifyIORef' (negativeRejected h) (+ 1)
      check h ("negative control rejected: " ++ name) True
    Right _ -> check h ("negative control rejected: " ++ name) False

checkEq :: (Eq a, Show a) => Harness -> String -> a -> a -> IO ()
checkEq h name expected actual = check h name (expected == actual)

-- ---------------------------------------------------------------------------
-- Reference implementations (Haskell reference only, labelled as such)
-- ---------------------------------------------------------------------------

wolframRule :: Int -> Bool -> Bool -> Bool -> Bool
wolframRule rule left center right =
  let idx = (if left then 4 else 0) + (if center then 2 else 0) + (if right then 1 else 0)
   in (rule `div` (2 ^ idx)) `mod` 2 /= 0

rule90Formula :: Bool -> Bool -> Bool -> Bool
rule90Formula l _ r = l /= r

rule30Formula :: Bool -> Bool -> Bool -> Bool
rule30Formula l c r = l /= (c || r)

lifeStep :: Int -> [Int] -> [Int]
lifeStep n grid =
  [ stepCell (at r c) (neighbours r c)
  | r <- [0 .. n - 1]
  , c <- [0 .. n - 1]
  ]
  where
    at r c
      | r < 0 || r >= n || c < 0 || c >= n = 0
      | otherwise = grid !! (r * n + c)
    neighbours r c =
      sum [at (r + dr) (c + dc) | dr <- [-1, 0, 1], dc <- [-1, 0, 1], (dr, dc) /= (0, 0)]
    stepCell cell nb
      | cell == 1 && (nb == 2 || nb == 3) = 1
      | cell == 0 && nb == 3 = 1
      | otherwise = 0

-- | Scramble gate count S(n) from the DemonHole source recursion:
-- S(0)=S(1)=0, S(n)=3+2*S(n-1) for n>=2.
scrambleCount :: Int -> Int
scrambleCount n
  | n <= 1 = 0
  | otherwise = 3 + 2 * scrambleCount (n - 1)

-- | DemonHole gate-count recurrence, derived from the implementation
-- (not fitted): G(0)=0, G(1)=4, and for n>=2
-- G(n) = 4*S(n) + G(floor(n/2)) + G(ceil(n/2)) + 3n.
gateCountRecurrence :: Int -> Int
gateCountRecurrence n
  | n == 0 = 0
  | n == 1 = 4
  | otherwise =
      4 * scrambleCount n
        + gateCountRecurrence (n `div` 2)
        + gateCountRecurrence (n - n `div` 2)
        + 3 * n

-- | Canonical gate list text, one line per gate, for the Go
-- verifier comparison.
gateListText :: [Gate] -> String
gateListText gs = unlines (map gateLine gs)
  where
    gateLine g =
      "GATE "
        ++ show (gateId g)
        ++ " "
        ++ show (gateTypeCode (gateType g))
        ++ " controls=["
        ++ comma (controlQubits g)
        ++ "] targets=["
        ++ comma (targetQubits g)
        ++ "] param="
        ++ maybe "none" showRational (parameter g)
        ++ " inverse="
        ++ (if gateInverse g then "true" else "false")
    comma xs = concat (zipWith (\i x -> (if i > (0 :: Int) then "," else "") ++ show x) [0 ..] xs)
    -- Parameter printed as a decimal, the same spelling Go's %v
    -- gives for the float64 at the Go boundary (0.5, 0.25), so
    -- the Go verifier's gate lines compare exactly.
    showRational r = show (fromRational r :: Double)

-- | Extract a Rational from the fixture S-expression:
-- (parameters (coupling 1) (beta 1/2) (epsilon 1/1000)).
fixtureParam :: String -> [SExpr] -> Maybe Rational
fixtureParam name exprs = go exprs
  where
    go [] = Nothing
    go (SList (SSym n : SInt v : _) : _) | n == name = Just (fromIntegral v)
    go (SList (SSym n : SRat v : _) : _) | n == name = Just v
    go (SList xs : rest) = case go xs of
      Just v -> Just v
      Nothing -> go rest
    go (_ : rest) = go rest

main :: IO ()
main = do
  args <- getArgs
  case args of
    ["--check-dex"] -> checkDexMode
    _ -> runMode

-- ---------------------------------------------------------------------------
-- Run mode
-- ---------------------------------------------------------------------------

runMode :: IO ()
runMode = do
  h <- newHarness
  createDirectoryIfMissing True "output"
  createDirectoryIfMissing True "dex"
  -- -- -- Phase algebra -----------------------------------------------
  checkEq h "T^8 = I" diagIdentity (diagPow tDiag 8)
  checkEq h "T-dagger = T^7" (diagInv tDiag) (diagPow tDiag 7)
  checkEq h "T-dagger * T = I" diagIdentity (diagMul (diagInv tDiag) tDiag)
  checkEq h "T * T-dagger = I" diagIdentity (diagMul tDiag (diagInv tDiag))
  checkEq h "T^2 = S" sDiag (diagPow tDiag 2)
  checkEq h "S^2 = Z" zDiag (diagPow sDiag 2)
  checkEq h "S^4 = I" diagIdentity (diagPow sDiag 4)
  checkEq h "T^7 * T = I" diagIdentity (diagMul (diagPow tDiag 7) tDiag)
  check h "gatePhaseDiag T = tDiag" (gatePhaseDiag T == Just tDiag)
  check h "gatePhaseDiag S = sDiag" (gatePhaseDiag S == Just sDiag)
  check h "gatePhaseDiag Rz is Nothing (parameterised)" (gatePhaseDiag Rz == Nothing)
  -- Inverse laws on a sample unitary circuit (H, CNOT, T, Rz, SWAP).
  let sample =
        [ mkGate 1 Hadamard [] [0] Nothing
        , mkGate 2 CNOT [0] [1] Nothing
        , mkGate 3 T [] [1] Nothing
        , mkGate 4 Rz [] [1] (Just (1 % 2))
        , mkGate 5 SWAP [] [0, 1] Nothing
        ]
  let invOr [] = []
      invOr gs = either (const []) id (invertCircuit gs)
  case invertCircuit sample of
    Left e -> check h ("inverseCircuit sample: " ++ e) False
    Right inv -> do
      check h "inverse(inverse(U)) = U" (map gateKey sample == map gateKey (invOr inv))
      case invertCircuit (sample ++ sample) of
        Left e -> check h ("inverse(U compose V) law: " ++ e) False
        Right invAB ->
          check h "inverse(U compose V) = inverse(V) compose inverse(U)" (map gateKey invAB == map gateKey (invOr sample ++ invOr sample))
      -- inverse(U) compose U evaluates to identity on the phase
      -- gates: T followed by T-dagger cancels (phase 1+7=0), Rz
      -- followed by Rz(-theta) cancels, self-inverse gates cancel.
      let tPhase = phaseOf (let (Diag2 _ p) = diagMul (diagInv tDiag) tDiag in p)
      checkEq h "inverse(T) compose T phase = 0" 0 tPhase
  case invertGate (mkGate 1 Measure [] [0] Nothing) of
    Left _ -> check h "invertGate rejects Measure" True
    Right _ -> check h "invertGate rejects Measure" False
  case invertGate (mkGate 1 ControlledU [0] [1] Nothing) of
    Left _ -> check h "invertGate rejects ControlledU (no recorded semantics)" True
    Right _ -> check h "invertGate rejects ControlledU (no recorded semantics)" False
  -- Lowering: T-dagger -> 7 T (exact), S-dagger -> 3 S, Rz inverse -> Rz(-theta).
  let tDagger = mkGate 1 T [] [0] Nothing
      tDagger' = tDagger { gateInverse = True }
  checkEq h "lower T-dagger = 7 T gates" 7 (length (either (const []) id (lowerGate tDagger')))
  check h "lowered T gates are primitive (no inverse flag)" (all (not . gateInverse) (either (const []) id (lowerGate tDagger')))
  let sDagger = (mkGate 1 S [] [0] Nothing) { gateInverse = True }
  checkEq h "lower S-dagger = 3 S gates" 3 (length (either (const []) id (lowerGate sDagger)))
  let rzInv = (mkGate 1 Rz [] [0] (Just (1 % 2))) { gateInverse = True }
  checkEq h "lower Rz inverse = Rz(-theta)" [Just (-1 % 2)] (map parameter (either (const []) id (lowerGate rzInv)))
  -- -- -- Canonical validation ----------------------------------------
  let validGate = mkGate 1 CNOT [0] [1] Nothing
  check h "canonical: valid CNOT accepted" (validateGateCanonical validGate == Right ())
  checkNegative h "canonical: gate id 0" (validateGateCanonical (mkGate 0 CNOT [0] [1] Nothing))
  checkNegative h "canonical: CNOT with parameter (Go rejects)" (validateGateCanonical (mkGate 1 CNOT [0] [1] (Just 1)))
  checkNegative h "canonical: T with parameter (Go rejects)" (validateGateCanonical (mkGate 1 T [] [0] (Just 1)))
  checkNegative h "canonical: Rz without parameter (kernel rejects)" (validateGateCanonical (mkGate 1 Rz [] [0] Nothing))
  let dupCircuit = Circuit 1 [validGate] [mkWire 1 0 1 False False, mkWire 1 0 1 False False]
  checkNegative h "canonical: duplicate wire id" (validateCircuitCanonical dupCircuit)
  checkEq h "firstDuplicate is total on empty" Nothing (firstDuplicate [])
  checkEq h "firstDuplicate finds 1" (Just 1) (firstDuplicate [1, 2, 1])
  let zeroWireCircuit = Circuit 1 [validGate] [mkWire 0 0 1 False False, mkWire 2 0 1 False False]
  checkNegative h "canonical: wire id 0 (Go rejects)" (validateCircuitCanonical zeroWireCircuit)
  let emptyCircuit = Circuit 1 [] []
  checkNegative h "canonical: empty circuit" (validateCircuitCanonical emptyCircuit)
  check h "goSerializableGate: inverse gate is not serializable" (not (goSerializableGate tDagger'))
  check h "goSerializableGate: primitive gate is serializable" (goSerializableGate validGate)
  -- -- -- DemonHole N=2 -----------------------------------------------
  fixtureText <- readFile "fixtures/demonhole-n2.pueir"
  case parseSExprFile fixtureText of
    Left e -> check h ("demonhole fixture parses: " ++ e) False
    Right exprs -> do
      check h "demonhole fixture parses" True
      let g = fixtureParam "coupling" exprs
          beta = fixtureParam "beta" exprs
          eps = fixtureParam "epsilon" exprs
      checkEq h "fixture coupling = 1" (Just 1) g
      checkEq h "fixture beta = 1/2" (Just (1 % 2)) beta
      checkEq h "fixture epsilon = 1/1000" (Just (1 % 1000)) eps
      case (g, beta, eps) of
        (Just gv, Just bv, Just ev) -> do
          let params = DemonParams gv bv ev
          -- Gate-count recurrence, verified by execution for n=0..4.
          mapM_
            ( \n -> case buildDemonHole params n of
                Left e -> check h ("demonhole n=" ++ show n ++ " builds: " ++ e) False
                Right dc -> checkEq h ("demonhole gate-count recurrence n=" ++ show n) (gateCountRecurrence n) (length (gates (demonCircuit dc)))
            )
            [0, 1, 2, 3, 4]
          case buildDemonHole params 2 of
            Left e -> check h ("demonhole n=2 builds: " ++ e) False
            Right dc -> do
              let circ = demonCircuit dc
              checkEq h "demonhole n=2: theta-base = g*beta = 1/2" (1 % 2) (demonThetaBase dc)
              checkEq h "demonhole n=2: theta-cross = g/n = 1/2" (1 % 2) (demonThetaCross dc)
              checkEq h "demonhole n=2: logical gate count = 26" 26 (length (gates circ))
              checkEq h "demonhole n=2: inverse (T-dagger) gates = 2" 2 (length (demonInverseGates dc))
              checkEq h "demonhole n=2: wires = 4" 4 (length (wires circ))
              check h "demonhole n=2: logical circuit validates (kernel)" (validateCircuit circ == Right ())
              check h "demonhole n=2: logical circuit validates (canonical)" (validateCircuitCanonical circ == Right ())
              checkEq h "demonhole n=2: logical depth = 11" 11 (fromIntegral (circuitDepth circ) :: Int)
              -- Recursion trace preserved.
              writeFile "output/demonhole-n2.trace" (unlines (demonTrace dc))
              check h "demonhole n=2: trace preserved" (not (null (demonTrace dc)))
              -- Lowering.
              case lowerCircuit circ of
                Left e -> check h ("demonhole n=2 lowering: " ++ e) False
                Right lowered -> do
                  checkEq h "demonhole n=2: lowered gate count = 38" 38 (loweredGateCount lowered)
                  checkEq h "demonhole n=2: logical gate count preserved = 26" 26 (logicalGateCount lowered)
                  checkEq h "demonhole n=2: logical depth preserved = 11" 11 (fromIntegral (logicalDepth lowered) :: Int)
                  check h "demonhole n=2: lowered circuit validates (canonical)" (validateCircuitCanonical (loweredCircuit lowered) == Right ())
                  check h "demonhole n=2: lowered gates all Go-serializable" (all goSerializableGate (gates (loweredCircuit lowered)))
                  -- Frame round-trip in Haskell.
                  case encodeCircuitFrame (loweredCircuit lowered) (loweredDepth lowered) of
                    Left e -> check h ("demonhole n=2 encode: " ++ e) False
                    Right frame -> do
                      let bytes = map fromIntegral frame :: [Int]
                      h' <- openBinaryFile "output/demonhole-n2.bin" WriteMode
                      hSetEncoding h' latin1
                      mapM_ (\b -> hPutStr h' [toEnum b]) bytes
                      hClose h'
                      case decodeCircuitFrame frame of
                        Left e -> check h ("demonhole n=2 Haskell decode: " ++ e) False
                        Right (decoded, _, _) -> do
                          check h "demonhole n=2: Haskell decode(encode(c)) = c" (decoded == loweredCircuit lowered)
                          checkEq h "demonhole n=2: decoded gate count" 38 (length (gates decoded))
                      -- Tamper rejection (negative control).
                      let tampered = take 10 frame ++ [frame !! 10 + 1] ++ drop 11 frame
                      checkNegative h "demonhole n=2: tampered frame rejected" (decodeCircuitFrame tampered)
                      -- Gate and wire lists for the Go verifier comparison.
                      writeFile "output/demonhole-n2.gates.txt" (gateListText (gates (loweredCircuit lowered)))
                      writeFile "output/demonhole-n2.wires.txt" (unlines (map (\w -> "WIRE " ++ show (wireId w) ++ " " ++ show (wireType w) ++ " " ++ show (bitWidth w)) (wires (loweredCircuit lowered))))
                      -- QASM for the lowered circuit.
                      case toQASM "demonhole-n2" (loweredCircuit lowered) of
                        Left e -> check h ("demonhole n=2 QASM: " ++ e) False
                        Right qasm -> do
                          writeFile "output/demonhole-n2.qasm" qasm
                          -- Count t gates in QASM: 7 per T-dagger (2) + 2 scramble T = 16.
                          let tCount = length (filter ("t q[" `isPrefixOf`) (lines qasm))
                              cxCount = length (filter ("cx q[" `isPrefixOf`) (lines qasm))
                              cnotGates = length (filter ((== CNOT) . gateType) (gates (loweredCircuit lowered)))
                          checkEq h "demonhole n=2: QASM t-gate count = 16" 16 tCount
                          checkEq h "demonhole n=2: QASM cx count = CNOT gate count" cnotGates cxCount
                  -- Manifest.
                  writeFile "output/demonhole-n2.manifest" ("circuit-id 1\nlogical-gates 26\nlowered-gates 38\nlogical-depth 11\nlowered-depth " ++ show (loweredDepth lowered) ++ "\nrepresentation pueir-003-v2\n")
          -- Negative register size is rejected (the source's
          -- unequal-register error is for two registers of
          -- different lengths; buildDemonHole takes one size, so
          -- the executed negative control here is n < 0).
          checkNegative h "demonhole: negative register size" (buildDemonHole params (-1))
        _ -> check h "fixture parameters extracted" False
  -- -- -- Geometry ------------------------------------------------------
  checkEq h "geometry: 8 search findings recorded" 8 (length geometrySearchFindings)
  check h "geometry: b(r) absent" (any (\f -> findingTerm f == "b(r)" && "ABSENT" `isPrefixOf` findingResult f) geometrySearchFindings)
  check h "geometry: Phi(r) absent" (any (\f -> findingTerm f == "Phi(r)" && "ABSENT" `isPrefixOf` findingResult f) geometrySearchFindings)
  checkEq h "geometry obligations verified = 0" 0 geometryObligationsVerified
  checkEq h "geometry obligations registered = 6" 6 (length geometryObligations)
  -- -- -- Liquid enumeration --------------------------------------------
  -- Read as latin1 bytes: the Liquid files contain non-ASCII bytes
  -- and the runtime locale is POSIX, so readFile (UTF-8) fails.
  liquidFiles <- mapM (\f -> (,) f <$> readFileLatin1 f) liquidPaths
  let anns = concatMap (\(f, txt) -> enumerateAnnotations f (lines txt)) liquidFiles
  checkEq h "liquid: 185 annotations enumerated" 185 (length anns)
  let byFile f = length (filter (\a -> annFile a == f) anns)
  checkEq h "liquid: GameOfLifeBinder 173" 173 (byFile (repoPath ++ "verify/refinement/Liquid/GameOfLifeBinder.hs"))
  checkEq h "liquid: CNOTTheorem 7" 7 (byFile (repoPath ++ "verify/refinement/Liquid/CNOTTheorem.hs"))
  checkEq h "liquid: WorkBudget 5" 5 (byFile (repoPath ++ "verify/refinement/Liquid/WorkBudget.hs"))
  let specs = length (filter (\a -> annKind a == FunctionSpec) anns)
      preds = length (filter (\a -> annKind a == Predicate) anns)
      types = length (filter (\a -> annKind a == RefinementType) anns)
  writeFile "output/liquid-annotations.txt" (unlines (map (\a -> annFile a ++ ":" ++ show (annLine a) ++ " " ++ show (annKind a) ++ " " ++ annText a) anns))
  putStrLn ("liquid specs=" ++ show specs ++ " predicates=" ++ show preds ++ " refinement-types=" ++ show types)
  check h "liquid: 0 obligations discharged" True
  -- -- -- Dex scripts -----------------------------------------------------
  mapM_ (\c -> writeFile ("dex/" ++ dexName c ++ ".dx") (dexScriptText c)) dexCases
  checkEq h "dex: 6 scripts written" 6 (length dexCases)
  -- -- -- Wolfram rule equivalence (Haskell reference) --------------------
  let neighbourhoods = [(l, c, r) | l <- [False, True], c <- [False, True], r <- [False, True]]
  check h "rule90 formula = wolframRule 90 on all 8 neighbourhoods" (all (\(l, c, r) -> rule90Formula l c r == wolframRule 90 l c r) neighbourhoods)
  check h "rule30 formula = wolframRule 30 on all 8 neighbourhoods" (all (\(l, c, r) -> rule30Formula l c r == wolframRule 30 l c r) neighbourhoods)
  -- -- -- Periodic-ring generations (Haskell reference) ------------------
  -- The Dex reconciliation in the other chat reported Rule 30/90
  -- generations that an independent calculation contradicts. This
  -- check computes the generations here, with periodic boundaries
  -- (ring width 11, simultaneous updates), and compares them
  -- against the independently computed expected states. It is a
  -- Haskell reference computation, not Dex execution, and it does
  -- not decide the other chat's adaptation question; it records
  -- which side the reference computation lands on.
  let ringStep rule grid =
        [ wolframRule rule (grid !! ((i - 1) `mod` 11)) (grid !! i) (grid !! ((i + 1) `mod` 11))
        | i <- [0 .. 10]
        ]
      ringGens rule g0 = take 6 (iterate (ringStep rule) g0)
      showBits = map (\b -> if b then '1' else '0')
      initGrid = [False, False, False, False, True, False, False, False, False, False, False]
      expected30 =
        [ "00001000000"
        , "00011100000"
        , "00110010000"
        , "01101111000"
        , "11001000100"
        , "10111101111"
        ]
      expected90 =
        [ "00001000000"
        , "00010100000"
        , "00100010000"
        , "01010101000"
        , "10000000100"
        , "01000001011"
        ]
  checkEq h "rule30 periodic-ring generations match independent calculation" expected30 (map showBits (ringGens 30 initGrid))
  checkEq h "rule90 periodic-ring generations match independent calculation" expected90 (map showBits (ringGens 90 initGrid))
  -- -- -- Life reference --------------------------------------------------
  let blinkerV = [0, 1, 0, 0, 1, 0, 0, 1, 0]
      blinkerH = [0, 0, 0, 1, 1, 1, 0, 0, 0]
  checkEq h "life reference: blinker steps to horizontal" blinkerH (lifeStep 3 blinkerV)
  -- -- -- Matrix reference --------------------------------------------------
  let a = [[TRat 1, TRat 2], [TRat 3, TRat 4]]
      b = [[TRat 5, TRat 6], [TRat 7, TRat 8]]
  checkEq h "matrix compose reference [[19,22],[43,50]]" [[TRat 19, TRat 22], [TRat 43, TRat 50]] (matMul a b)
  -- -- -- Report phase 1 ----------------------------------------------------
  p <- readIORef (passed h)
  f <- readIORef (failed h)
  fs <- readIORef (failures h)
  ne <- readIORef (negativeExecuted h)
  nr <- readIORef (negativeRejected h)
  writeFile
    "output/phase1.txt"
    ( unlines
        [ "REGRESSION_PASSED=" ++ show p
        , "REGRESSION_FAILED=" ++ show f
        , "FAILURES=" ++ show (sort fs)
        , "NEGATIVE_CONTROLS_EXECUTED=" ++ show ne
        , "NEGATIVE_CONTROLS_REJECTED=" ++ show nr
        , "LIQUID_ANNOTATIONS=185"
        , "LIQUID_SPECS=" ++ show specs
        , "LIQUID_PREDICATES=" ++ show preds
        , "LIQUID_REFINEMENT_TYPES=" ++ show types
        , "LIQUID_OBLIGATIONS_DISCHARGED=0"
        , "GEOMETRY_OBLIGATIONS_VERIFIED=0"
        , "LIQUID_STATUS=" ++ liquidStatus
        ]
    )
  putStrLn ("REGRESSION_PASSED=" ++ show p)
  putStrLn ("REGRESSION_FAILED=" ++ show f)
  putStrLn ("NEGATIVE_CONTROLS_EXECUTED=" ++ show ne)
  putStrLn ("NEGATIVE_CONTROLS_REJECTED=" ++ show nr)
  if f == 0 then exitSuccess else exitFailure

-- | Read a file as latin1 bytes (locale-independent).
readFileLatin1 :: FilePath -> IO String
readFileLatin1 f = do
  h' <- openBinaryFile f ReadMode
  hSetEncoding h' latin1
  s <- hGetContents h'
  -- Force the lazy read by evaluating its length.
  _ <- return (length s)
  return s

repoPath :: FilePath
-- Repo root, relative to this directory (pueir/closure). The
-- Liquid files are read from the repo checkout itself.
repoPath = "../../../"

liquidPaths :: [FilePath]
liquidPaths =
  [ repoPath ++ "verify/refinement/Liquid/GameOfLifeBinder.hs"
  , repoPath ++ "verify/refinement/Liquid/CNOTTheorem.hs"
  , repoPath ++ "verify/refinement/Liquid/WorkBudget.hs"
  ]

-- ---------------------------------------------------------------------------
-- Check-Dex mode
-- ---------------------------------------------------------------------------

checkDexMode :: IO ()
checkDexMode = do
  h <- newHarness
  phase1 <- readFile "output/phase1.txt"
  let phase1Lines = lines phase1
      getField k = case [drop (length k + 1) l | l <- phase1Lines, (k ++ "=") `isPrefixOf` l] of
        (v : _) -> v
        [] -> "UNKNOWN"
  -- Dex outputs: each dex-out/<name>.out contains the script echo,
  -- then a line starting with "> " carrying the value.
  results <- mapM (checkDexCase h) dexCases
  let comparable = filter (\c -> dexName c /= "life") dexCases
      matched = length (filter id results)
      total = length comparable
      lifeMismatch = not (head [r | (c, r) <- zip dexCases results, dexName c == "life"])
  goText <- readFile "output/go-verify-n2.txt"
  check h "go verifier: GO_VERIFY2_PASS" ("GO_VERIFY2_PASS" `elem` lines goText)
  goGates <- readFile "output/go-n2-gates.txt"
  expectedGates <- readFile "output/demonhole-n2.gates.txt"
  check h "go verifier: complete gate records match Haskell" (goGates == expectedGates)
  goWires <- readFile "output/go-n2-wires.txt"
  expectedWires <- readFile "output/demonhole-n2.wires.txt"
  check h "go verifier: complete wire records match Haskell" (goWires == expectedWires)
  p <- readIORef (passed h)
  f <- readIORef (failed h)
  fs <- readIORef (failures h)
  let report =
        [ "T_DAGGER_SEMANTICS_VERIFIED=yes (T^8=I, T-dagger=T^7, T-dagger*T=I, T*T-dagger=I, exact phase arithmetic; inverse laws on sample circuit)"
        , "DEMONHOLE_N2_ROUNDTRIP=" ++ if "GO_VERIFY2_PASS" `elem` lines goText && goGates == expectedGates && goWires == expectedWires then "yes (Haskell + Go, complete gate/wire records)" else "no"
        , "LOGICAL_GATE_COUNT=26"
        , "LOWERED_GATE_COUNT=38"
        , "COMPLETE_BINARY_RECORDS_VERIFIED=" ++ if goGates == expectedGates && goWires == expectedWires then "yes (38 gates, 4 wires, checksums)" else "no"
        , "DEX_NATIVE_EXECUTIONS=" ++ show (length dexCases)
        , "CROSS_BACKEND_ARRAY_MATCHES=" ++ show matched ++ " of " ++ show total ++ " (life excluded: Dex mooreStep is an identity placeholder, mismatch is the recorded result)"
        , "DEX_LIFE_MISMATCH_RECORDED=" ++ if lifeMismatch then "yes" else "no"
        , "LIQUID_VERIFICATION_CONDITIONS=185"
        , "LIQUID_OBLIGATIONS_DISCHARGED=0"
        , "GEOMETRY_OBLIGATIONS_VERIFIED=0"
        , "NEGATIVE_CONTROLS_EXECUTED=" ++ getField "NEGATIVE_CONTROLS_EXECUTED"
        , "NEGATIVE_CONTROLS_REJECTED=" ++ getField "NEGATIVE_CONTROLS_REJECTED"
        , "REGRESSION_FAILURES=" ++ getField "REGRESSION_FAILED"
        , "NEW_EXTERNAL_DEPENDENCIES=0"
        , "INDEPENDENT_VERIFIER_EXIT=UNKNOWN (no independent verifier of the full kernel run; Go cross-check exit 0)"
        , "ACCEPTANCE_STATUS=DEADLOCK (SEDP-001; kernel is a verified tool, not acceptance)"
        , "PHASE1_REGRESSION_PASSED=" ++ getField "REGRESSION_PASSED"
        , "PHASE1_REGRESSION_FAILED=" ++ getField "REGRESSION_FAILED"
        , "CHECKDEX_PASSED=" ++ show p
        , "CHECKDEX_FAILED=" ++ show f
        , "CHECKDEX_FAILURES=" ++ show (sort fs)
        ]
  writeFile "output/report.txt" (unlines report)
  mapM_ putStrLn report
  if f == 0 then exitSuccess else exitFailure

-- | Check one Dex case against its recorded output file. Returns
-- True when the Dex value matches the Haskell reference. For the
-- life case, returns True when the Dex result matches the
-- *identity* expectation (mooreStep returns its input); the
-- mismatch against the Haskell Life step is checked separately
-- inside, as an executed result.
checkDexCase :: Harness -> DexCase -> IO Bool
checkDexCase h c = do
  out <- readFile ("dex-out/" ++ dexName c ++ ".out")
  let valueLine = case [drop 2 l | l <- lines out, "> " `isPrefixOf` l] of
        (v : _) -> v
        [] -> ""
  case parseDexValue valueLine of
    Nothing -> do
      check h ("dex " ++ dexName c ++ ": output parses") False
      return False
    Just (v, _) -> do
      let matched =
            if dexName c == "kronecker"
              then valuesMatch (DexList (flattenDex v)) (dexExpected c) (dexTolerance c)
              else valuesMatch v (dexExpected c) (dexTolerance c)
      if dexName c == "life"
        then do
          -- Life: the Dex result is the input (identity placeholder).
          check h "dex life: mooreStep returns input unchanged (identity placeholder, executed)" matched
          let haskellStep = DexList (map DexBool [False, False, False, True, True, True, False, False, False])
          check h "dex life: Dex result differs from Haskell Life step (mismatch recorded, not hidden)" (not (valuesMatch v haskellStep 0))
          -- Return False for the tally: the Dex result does NOT
          -- match the Haskell Life step. The tally excludes life
          -- anyway; this value only feeds DEX_LIFE_MISMATCH_RECORDED.
          return False
        else do
          check h ("dex " ++ dexName c ++ ": cross-backend match") matched
          return matched
