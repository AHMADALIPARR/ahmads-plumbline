-- | PUEIR-001 DemonHole integration.
-- Source: src/AhmadsPlumbline/DemonHole.hs (Quipper).
-- Types, signatures and behaviour recovered from that source:
--   DemonState { registerD :: [Qubit], registerSH :: [Qubit] }
--   WormholeParams { couplingG :: Double, betaTemp :: Double,
--                     errorEps :: Double }
--   gjw_entangler theta qD qSH = CNOT; RZ theta; CNOT
--   scramble_register [] = return; [_] = return;
--     (q1:q2:qs) = H q1; CNOT q1 q2; T q2;
--                  scramble (q2:qs); scramble (q1:qs)
--   invoke_demon_hole_rec:
--     [] [] = return
--     [qD] [qSH] = gjw (g*beta); swap
--     otherwise = split at n div 2; scramble both; recurse left;
--                 recurse right; cross-couple each pair with g/n;
--                 reverse_geometry (scramble both)
--   ahmad_plumbline_udh: error "Topology Error: Hilbert Space
--     Dimension Mismatch!" when lengths differ, else recurse.
-- Qubits are represented here as indices: D register 0..n-1,
-- SH register n..2n-1. That mapping is explicit and recorded; the
-- Quipper Qubit type is abstract and has no index in the source.
-- Parameters are Rational in PUEIR (exact where the fixture gives
-- rationals); the source uses Double. theta-base = g*beta and
-- theta-cross = g/n are verified against the source above.
-- reverse_geometry is represented, not silently expanded: the
-- unscramble step is a reversed gate list in which T is flagged
-- inverse (T-dagger). No Go GateType code exists for it, so Go
-- serialization of a circuit containing an inverse gate is BLOCKED.
module Pueir.DemonHole
  ( DemonParams (..)
  , DemonCircuit (..)
  , buildDemonHole
  , demonHoleTrace
  , geometryObligations
  , sykCouplings
  , SykCoupling (..)
  ) where

import Pueir.Circuit (mkGate, mkWire)
import Pueir.Types

-- | Wormhole parameters. Source fields are Double; PUEIR carries
-- Rational so fixture angles are exact. errorEps is recorded, not
-- used to change any gate (the source does not use it either).
data DemonParams = DemonParams
  { couplingG :: Rational
  , betaTemp :: Rational
  , errorEps :: Rational
  } deriving (Eq, Show)

-- | A DemonHole circuit with its recursion trace and the list of
-- gates that could not be lowered to primitive Go gates.
data DemonCircuit = DemonCircuit
  { demonCircuit :: Circuit
  , demonTrace :: [String]
  , demonInverseGates :: [Gate] -- T-dagger gates from reverse_geometry
  , demonThetaBase :: Rational
  , demonThetaCross :: Rational
  } deriving (Eq, Show)

thetaBase :: DemonParams -> Rational
thetaBase p = couplingG p * betaTemp p

thetaCross :: DemonParams -> Int -> Rational
thetaCross p n = couplingG p / fromIntegral n

-- | Build the DemonHole circuit for registers of size n.
-- Empty registers (n = 0): the source returns () with no gates;
-- PUEIR returns an empty circuit and records that, it does not
-- invent a gate. Unequal registers: Left, with the source's error
-- string. Odd n: splitAt (n div 2), exactly as the source.
buildDemonHole :: DemonParams -> Int -> Either String DemonCircuit
buildDemonHole _ n
  | n < 0 = Left "DemonHole: negative register size"
  | n == 0 =
      Right
        ( DemonCircuit
            (Circuit 1 [] [])
            ["empty registers: no gates (source returns ())"]
            []
            0
            0
        )
buildDemonHole params n = do
  let qD = [0 .. n - 1]
      qSH = [n .. 2 * n - 1]
      -- Wire IDs are 1-based: Go WireDeclaration.Validate rejects
      -- WireID 0. Gate targets remain 0-based qubit indices.
      wires =
        [ mkWire (fromIntegral (i + 1)) 0 1 False False | i <- qD ++ qSH ]
      (gates, invs, trace) = rec params qD qSH 1
      circuit = Circuit 1 gates wires
  Right
    ( DemonCircuit
        circuit
        trace
        invs
        (thetaBase params)
        (thetaCross params n)
    )

-- | Recursive expansion, mirroring invoke_demon_hole_rec.
-- Returns (gates, inverse gates, trace). Gate ids are assigned
-- sequentially from the given starting id.
rec :: DemonParams -> [Int] -> [Int] -> Int -> ([Gate], [Gate], [String])
rec _ [] [] _ = ([], [], ["base: empty"])
rec params [qD] [qSH] gid =
  let theta = thetaBase params
      gjw =
        [ mkGate (fromIntegral gid) CNOT [fromIntegral qD] [fromIntegral qSH] Nothing
        , mkGate (fromIntegral (gid + 1)) Rz [] [fromIntegral qSH] (Just theta)
        , mkGate (fromIntegral (gid + 2)) CNOT [fromIntegral qD] [fromIntegral qSH] Nothing
        ]
      swapGate = mkGate (fromIntegral (gid + 3)) SWAP [] [fromIntegral qD, fromIntegral qSH] Nothing
   in (gjw ++ [swapGate], [], ["base n=1: gjw theta-base=" ++ show theta ++ "; swap"])
rec params qD qSH gid =
  let n = length qD
      half = n `div` 2
      (qDLeft, qDRight) = splitAt half qD
      (qSHLeft, qSHRight) = splitAt half qSH
      (scrD, scrDInv, _) = scramble qD gid
      next1 = gid + length scrD
      (scrSH, scrSHInv, _) = scramble qSH next1
      next2 = next1 + length scrSH
      (leftGates, leftInv, leftTrace) = rec params qDLeft qSHLeft next2
      next3 = next2 + length leftGates
      (rightGates, rightInv, rightTrace) = rec params qDRight qSHRight next3
      next4 = next3 + length rightGates
      thetaC = thetaCross params n
      cross =
        zipWith
          (\(qd, qsh) k ->
             [ mkGate (fromIntegral (k + 0)) CNOT [fromIntegral qd] [fromIntegral qsh] Nothing
             , mkGate (fromIntegral (k + 1)) Rz [] [fromIntegral qsh] (Just thetaC)
             , mkGate (fromIntegral (k + 2)) CNOT [fromIntegral qd] [fromIntegral qsh] Nothing
             ])
          (zip qD qSH)
          [next4, next4 + 3 ..]
      crossGates = concat cross
      next5 = next4 + length crossGates
      -- reverse_geometry (scramble): reverse the scramble gate list;
      -- a T gate in that reversed list is its inverse. H and CNOT
      -- are self-inverse, so only T is flagged. Unscramble gates
      -- get fresh ids starting at next5.
      (unscrD, next6) = reassignIds (reverse (map invertT scrD)) next5
      (unscrSH, _) = reassignIds (reverse (map invertT scrSH)) next6
      trace =
        [ "recurse n=" ++ show n ++ ": scramble both registers"
        , "recurse left n=" ++ show (length qDLeft)
        , "recurse right n=" ++ show (length qDRight)
        , "cross-couple theta-cross=" ++ show thetaC
        , "unscramble both registers (reverse_geometry; T -> T-dagger)"
        ]
          ++ leftTrace
          ++ rightTrace
      invs = filter gateInverse (unscrD ++ unscrSH) ++ leftInv ++ rightInv
   in ( scrD ++ scrSH ++ leftGates ++ rightGates ++ crossGates ++ unscrD ++ unscrSH
      , invs
      , trace
      )

invertT :: Gate -> Gate
invertT g
  | gateType g == T = g { gateInverse = True }
  | otherwise = g

-- | Assign fresh sequential gate ids to a gate list.
reassignIds :: [Gate] -> Int -> ([Gate], Int)
reassignIds [] next = ([], next)
reassignIds (g : gs) next =
  let (rest, next') = reassignIds gs (next + 1)
   in (g { gateId = fromIntegral next } : rest, next')

-- | Scramble expansion, mirroring scramble_register.
-- (q1:q2:qs) = H q1; CNOT q1 q2; T q2; scramble (q2:qs);
-- scramble (q1:qs). The second recursive call re-enters with q1
-- followed by qs, exactly as the source does.
scramble :: [Int] -> Int -> ([Gate], [Gate], [String])
scramble [] _ = ([], [], ["scramble: empty"])
scramble [_] _ = ([], [], ["scramble: singleton"])
scramble (q1 : q2 : qs) gid =
  let g1 = mkGate (fromIntegral gid) Hadamard [] [fromIntegral q1] Nothing
      g2 = mkGate (fromIntegral (gid + 1)) CNOT [fromIntegral q1] [fromIntegral q2] Nothing
      g3 = mkGate (fromIntegral (gid + 2)) T [] [fromIntegral q2] Nothing
      (rest1, _, _) = scramble (q2 : qs) (gid + 3)
      (rest2, _, _) = scramble (q1 : qs) (gid + 3 + length rest1)
   in ([g1, g2, g3] ++ rest1 ++ rest2, [], ["scramble"])

demonHoleTrace :: DemonCircuit -> [String]
demonHoleTrace = demonTrace

-- ---------------------------------------------------------------------------
-- Geometry obligations (PUEIR-001 section 10)
-- ---------------------------------------------------------------------------

-- | Morris-Thorne geometry obligations. No shape function b(r) or
-- redshift function Phi(r) is defined in the repository (only the
-- SVG labels r, r0, z(r) in the README), so both are registered as
-- uninterpreted obligations, not supplied.
geometryObligations :: [Obligation]
geometryObligations =
  [ Obligation "GEO-001" "README §13 / docs/svg/wormhole-geometry.svg" "throat condition: b(r0) = r0" ObligationUnverified
  , Obligation "GEO-002" "PUEIR-001 §10" "domain: r >= r0" ObligationUnverified
  , Obligation "GEO-003" "PUEIR-001 §10" "domain: r - b(r) > 0 for dz/dr = ±sqrt(b(r)/(r-b(r))) to be real" ObligationUnverified
  , Obligation "GEO-004" "PUEIR-001 §10" "shape function b(r) is absent from the repository; register as a new mathematical obligation, do not choose one" (ObligationBlocked "no b(r) in source")
  , Obligation "GEO-005" "PUEIR-001 §10" "redshift function Phi(r) is absent from the repository; register as a new mathematical obligation, do not choose one" (ObligationBlocked "no Phi(r) in source")
  , Obligation "GEO-006" "PUEIR-001 §10" "branch selection for dz/dr (±) must be explicit per evaluation" ObligationUnverified
  ]

-- ---------------------------------------------------------------------------
-- SYK couplings (PUEIR-001 section 11)
-- ---------------------------------------------------------------------------

-- | A coupling from Quipper.SYK.Couplings.generateCouplings.
-- The source comment says "Gaussian"; the actual hash is uniform:
--   hash = ((seed*1664525 + a*1013904223 + b*22695477
--            + c*214013 + d*2531011) mod 1000) / 1000 - 0.5
--   value = hash * sqrt(6 / (n*(n-1)*(n-2)*(n-3)))
-- The sqrt factor is irrational, so the value is kept symbolic
-- (hash integer + symbolic scale), never as a rounded Double.
data SykCoupling = SykCoupling
  { sykIndices :: (Int, Int, Int, Int)
  , sykHashNumerator :: Integer -- (hash*1000) - 500, i.e. value*1000 before scaling
  , sykScale :: String -- "sqrt(6/(n*(n-1)*(n-2)*(n-3)))" symbolic
  } deriving (Eq, Show)

sykCouplings :: Int -> Int -> [SykCoupling]
sykCouplings seed n =
  [ SykCoupling (i, j, k, l) (hashNum (seed, i, j, k, l)) scale
  | i <- [0 .. n - 1]
  , j <- [i + 1 .. n - 1]
  , k <- [j + 1 .. n - 1]
  , l <- [k + 1 .. n - 1]
  ]
  where
    scale = "sqrt(6/(" ++ show n ++ "*" ++ show (n - 1) ++ "*" ++ show (n - 2) ++ "*" ++ show (n - 3) ++ "))"
    hashNum (s, a, b, c, d) =
      let h = (s * 1664525 + a * 1013904223 + b * 22695477 + c * 214013 + d * 2531011) `mod` 1000
       in fromIntegral h - 500
