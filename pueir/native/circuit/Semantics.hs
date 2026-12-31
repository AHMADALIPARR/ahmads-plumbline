-- Small finite-dimensional reference for gate semantics
-- (PUEIR-002 section 8). Haskell base only (Data.Complex).
--
-- This is a REFERENCE implementation, not a quantum simulator claim:
-- it interprets local Gate records with the standard single- and
-- two-qubit matrices on a state vector of at most 2^n amplitudes
-- (n <= 3 in the fixtures). It verifies that the consumed gate
-- records behave as their standard definitions require. Numerical
-- values are Complex Double; comparisons use tolerance 1e-9, recorded
-- here and in the evidence. Exact rational arithmetic is used
-- nowhere here because 1/sqrt(2) and e^(i*pi/4) are irrational.
module Semantics where

import Data.Complex (Complex (..), magnitude)
import Quipper.Gates (Gate (..), GateType (..))

-- | Comparison tolerance for Complex Double amplitudes.
tolerance :: Double
tolerance = 1e-9

approxEq :: Complex Double -> Complex Double -> Bool
approxEq a b = magnitude (a - b) < tolerance

stateApproxEq :: [Complex Double] -> [Complex Double] -> Bool
stateApproxEq a b =
  length a == length b && and (zipWith approxEq a b)

normSq :: [Complex Double] -> Double
normSq v = sum [magnitude a ^ (2 :: Int) | a <- v]

-- | Basis state |k> on n qubits. Qubit 0 is the least significant bit.
basisState :: Int -> Int -> [Complex Double]
basisState n k = [if i == k then 1 else 0 | i <- [0 .. 2 ^ n - 1]]

type Matrix2 = [[Complex Double]]

-- | Standard single-qubit matrices. Nothing for types that are not
-- single-qubit rotations / phase gates.
-- PUEIR-005: TDagger = diag(1, exp(-i*pi/4)) = T^7 (verified by
-- state-vector and matrix fixtures in the PUEIR-005 driver).
singleMatrix :: GateType -> Maybe Double -> Maybe Matrix2
singleMatrix Hadamard _ = Just
  [[s, s], [s, -s]] where s = 1 / sqrt 2 :+ 0
singleMatrix PauliX _ = Just [[0, 1], [1, 0]]
singleMatrix PauliY _ = Just [[0, 0 :+ (-1)], [0 :+ 1, 0]]
singleMatrix PauliZ _ = Just [[1, 0], [0, -1]]
singleMatrix S _ = Just [[1, 0], [0, 0 :+ 1]]
singleMatrix T _ = Just [[1, 0], [0, exp (0 :+ (pi / 4))]]
singleMatrix TDagger _ = Just [[1, 0], [0, exp (0 :+ (- pi / 4))]]
singleMatrix SGate _ = singleMatrix S Nothing
singleMatrix TGate _ = singleMatrix T Nothing
singleMatrix Rx (Just t) = Just
  [[cos (t / 2) :+ 0, 0 :+ (- sin (t / 2))],
   [0 :+ (- sin (t / 2)), cos (t / 2) :+ 0]]
singleMatrix Ry (Just t) = Just
  [[cos (t / 2) :+ 0, (- sin (t / 2)) :+ 0],
   [sin (t / 2) :+ 0, cos (t / 2) :+ 0]]
singleMatrix Rz (Just t) = Just
  [[exp (0 :+ (- t / 2)), 0], [0, exp (0 :+ (t / 2))]]
singleMatrix _ _ = Nothing

-- | 2x2 matrix multiplication and approximate equality, for the
-- gate-identity fixtures (T^8 = I, T-dagger = T^7). Tolerance is
-- the same 1e-9 as the state-vector comparisons.
matMult2 :: Matrix2 -> Matrix2 -> Matrix2
matMult2 a b =
  [[ sum [ (a !! i !! k) * (b !! k !! j) | k <- [0, 1] ] | j <- [0, 1] ] | i <- [0, 1] ]

matApproxEq2 :: Matrix2 -> Matrix2 -> Bool
matApproxEq2 a b = and
  [ approxEq (a !! i !! j) (b !! i !! j) | i <- [0, 1], j <- [0, 1] ]

matPow2 :: Matrix2 -> Int -> Matrix2
matPow2 _ 0 = [[1, 0], [0, 1]]
matPow2 m n
  | n > 0 = matMult2 m (matPow2 m (n - 1))
  | otherwise = [[1, 0], [0, 1]]

-- | Adjoint (conjugate transpose) of a 2x2 matrix, for the Y-dagger
-- identity fixture (Y is Hermitian, so Y-dagger = Y and Y-dagger Y
-- = Y^2 = I; the adjoint is computed explicitly, not assumed).
adjoint2 :: Matrix2 -> Matrix2
adjoint2 m =
  [[ conjugate (m !! 0 !! 0), conjugate (m !! 1 !! 0) ],
   [ conjugate (m !! 0 !! 1), conjugate (m !! 1 !! 1) ]]
  where conjugate (a :+ b) = a :+ (-b)

-- | Apply a 2x2 matrix to qubit q (0 = least significant bit) of an
-- n-qubit state vector.
applySingle :: Int -> Int -> Matrix2 -> [Complex Double] -> [Complex Double]
applySingle _n q m v =
  [ let bit = (i `div` (2 ^ q)) `mod` 2
        j = if bit == 0 then i else i - 2 ^ q
        k = if bit == 0 then i + 2 ^ q else i
        a0 = v !! j
        a1 = v !! k
    in if bit == 0
       then (m !! 0 !! 0) * a0 + (m !! 0 !! 1) * a1
       else (m !! 1 !! 0) * a0 + (m !! 1 !! 1) * a1
  | i <- [0 .. length v - 1] ]

-- | Apply a two-qubit operation on control c and target t.
-- CNOT: flip t where c is 1. CZ: phase -1 where c and t are 1.
-- SWAP: exchange bits c and t. Toffoli: flip t where c1 and c2 are 1.
applyTwo :: Int -> Int -> Int -> GateType -> [Complex Double] -> Either String [Complex Double]
applyTwo n c t gt v
  | c >= n || t >= n = Left "qubit index out of range"
  | c == t = Left "control and target must differ"
  | otherwise = case gt of
      CNOT -> Right [v !! flipBit i c t | i <- [0 .. length v - 1]]
      CZ -> Right [if bit i c == 1 && bit i t == 1 then -(v !! i) else v !! i | i <- [0 .. length v - 1]]
      SWAP -> Right [v !! swapBits i c t | i <- [0 .. length v - 1]]
      _ -> Left ("not a two-qubit gate: " ++ show gt)
  where
    bit i q = (i `div` (2 ^ q)) `mod` 2
    flipBit i cq tq = if bit i cq == 1 then i `xorBit` tq else i
    xorBit i q = if bit i q == 1 then i - 2 ^ q else i + 2 ^ q
    swapBits i q1 q2 =
      let b1 = bit i q1
          b2 = bit i q2
      in if b1 == b2 then i else (i `xorBit` q1) `xorBit` q2

applyToffoli :: Int -> Int -> Int -> Int -> [Complex Double] -> Either String [Complex Double]
applyToffoli n c1 c2 t v
  | c1 >= n || c2 >= n || t >= n = Left "qubit index out of range"
  | otherwise = Right
      [ if bit i c1 == 1 && bit i c2 == 1
          then v !! (if bit i t == 1 then i - 2 ^ t else i + 2 ^ t)
          else v !! i
      | i <- [0 .. length v - 1] ]
  where bit i q = (i `div` (2 ^ q)) `mod` 2

-- | Apply one Gate record to an n-qubit state. Returns a typed
-- (String) error for out-of-range indices, missing parameters, and
-- operations this reference does not implement (Measure, ControlledU,
-- QFT, QFTInverse).
applyGate :: Int -> Gate -> [Complex Double] -> Either String [Complex Double]
applyGate n g v
  | length v /= 2 ^ n = Left "state vector length does not match qubit count"
  | otherwise = case gateType g of
      CNOT -> case controlQubits g of
        [c] -> case targetQubits g of
          [t] -> applyTwo n (fromIntegral c) (fromIntegral t) CNOT v
          _ -> Left "CNOT needs exactly one target"
        _ -> Left "CNOT needs exactly one control"
      CZ -> case controlQubits g of
        [c] -> case targetQubits g of
          [t] -> applyTwo n (fromIntegral c) (fromIntegral t) CZ v
          _ -> Left "CZ needs exactly one target"
        _ -> Left "CZ needs exactly one control"
      SWAP -> case targetQubits g of
        [t1, t2] -> applyTwo n (fromIntegral t1) (fromIntegral t2) SWAP v
        _ -> Left "SWAP needs exactly two targets"
      Toffoli -> case (controlQubits g, targetQubits g) of
        ([c1, c2], [t]) -> applyToffoli n (fromIntegral c1) (fromIntegral c2) (fromIntegral t) v
        _ -> Left "Toffoli needs two controls and one target"
      ControlledRz -> case (controlQubits g, targetQubits g, parameter g) of
        ([c], [t], Just theta) -> applyControlledRz n (fromIntegral c) (fromIntegral t) theta v
        _ -> Left "ControlledRz needs one control, one target and a parameter"
      -- PUEIR-005: the recovered consumed controlled_phase
      -- convention: diag(1,1,1,e^{i theta}) on (control, target).
      -- This is NOT ControlledRz (see applyControlledPhase and the
      -- non-equivalence check in the PUEIR-005 driver).
      ControlledPhase -> case (controlQubits g, targetQubits g, parameter g) of
        ([c], [t], Just theta) -> applyControlledPhase n (fromIntegral c) (fromIntegral t) theta v
        _ -> Left "ControlledPhase needs one control, one target and a parameter"
      Measure -> Left "Measure is not a unitary operation"
      ControlledU -> Left "ControlledU has no defined matrix in the local model"
      QFT -> Left "QFT is not implemented in the reference"
      QFTInverse -> Left "QFTInverse is not implemented in the reference"
      gt -> case targetQubits g of
        [t]
          | fromIntegral t >= n -> Left "qubit index out of range"
          | otherwise -> case singleMatrix gt (parameter g) of
              Just m -> Right (applySingle n (fromIntegral t) m v)
              Nothing -> Left ("no single-qubit matrix for " ++ show gt)
        _ -> Left "single-qubit gate needs exactly one target"

-- | Controlled-Rz(theta): if the control bit is 1, apply Rz(theta)
-- to the target bit.
applyControlledRz :: Int -> Int -> Int -> Double -> [Complex Double] -> Either String [Complex Double]
applyControlledRz n c t theta v
  | c >= n || t >= n = Left "qubit index out of range"
  | c == t = Left "control and target must differ"
  | otherwise = Right
      [ let cb = (i `div` (2 ^ c)) `mod` 2
            tb = (i `div` (2 ^ t)) `mod` 2
        in if cb == 0 then v !! i
           else if tb == 0 then exp (0 :+ (- theta / 2)) * (v !! i)
           else exp (0 :+ (theta / 2)) * (v !! i)
      | i <- [0 .. length v - 1] ]

-- | Controlled-phase(theta): the recovered consumed controlled_phase
-- convention (PUEIR-005 section 1). The gate is diag(1,1,1,e^{i
-- theta}) on (control, target): only |11> gains the phase. The
-- angle is the source call's first argument (TFD: beta/2,
-- WormholeCoupling: mu). This is NOT ControlledRz: ControlledRz
-- multiplies |10> by e^{-i theta/2} and |11> by e^{i theta/2},
-- while ControlledPhase leaves |10> unchanged and multiplies |11>
-- by e^{i theta}; no parameter rescaling makes them equal, because
-- any rescaling that matches |11> still moves |10>. The PUEIR-002
-- adapter (controlled_phase -> ControlledRz) is superseded by
-- this gate; the non-equivalence is executed in the PUEIR-005
-- driver, not asserted.
applyControlledPhase :: Int -> Int -> Int -> Double -> [Complex Double] -> Either String [Complex Double]
applyControlledPhase n c t theta v
  | c >= n || t >= n = Left "qubit index out of range"
  | c == t = Left "control and target must differ"
  | otherwise = Right
      [ let cb = (i `div` (2 ^ c)) `mod` 2
            tb = (i `div` (2 ^ t)) `mod` 2
        in if cb == 1 && tb == 1 then exp (0 :+ theta) * (v !! i) else v !! i
      | i <- [0 .. length v - 1] ]

-- | Apply a gate list in order (composition).
applyCircuit :: Int -> [Gate] -> [Complex Double] -> Either String [Complex Double]
applyCircuit _ [] v = Right v
applyCircuit n (g : gs) v = case applyGate n g v of
  Left e -> Left e
  Right v' -> applyCircuit n gs v'
