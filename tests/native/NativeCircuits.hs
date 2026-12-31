-- ========================================================================
-- SOVEREIGN LEVIATHAN NODE LICENSE
-- License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
-- ========================================================================
--
-- This file is a covered work under the GNU Affero General Public License,
-- version 3, together with the Sovereign Leviathan additional terms.
--
-- Hark, though this node be but a spark,
-- Its covenant endureth through the dark.
--
-- Ignorantia juris non excusat.
-- ========================================================================


module Main where

import Control.Monad (unless)
import Data.Complex (Complex((:+)))
import Circ
import PUEIR.Circuits
import Quipper.Circuit (Circuit(..), Wire(..), circuitDepth)
import Quipper.Gates
import Semantics (applyCircuit, basisState, stateApproxEq)

assert :: String -> Bool -> IO ()
assert description actual = unless actual (fail description)

semantics :: Circuit -> Either String [Complex Double]
semantics circuit = applyCircuit n (map toZeroBased (gates circuit)) (basisState n 0)
  where
    n = length (wires circuit)
    -- PUEIR circuit IDs are one-based; the state-vector reference is zero-based.
    toZeroBased g = g { controlQubits = map (subtract 1) (controlQubits g)
                     , targetQubits = map (subtract 1) (targetQubits g) }

main :: IO ()
main = do
  ((control, target), bell, notes) <- either (fail . show) pure (execCirc 1 bellFromPlus)
  assert "Bell wire identities, no circuit notes" (control == 1 && target == 2 && null notes)
  assert "Bell gates and control direction"
    (gates bell == [Gate 1 Hadamard [] [1] Nothing, Gate 2 CNOT [1] [2] Nothing])
  assert "Bell circuit prepares (|00> + |11>)/sqrt 2"
    (either (const False) (stateApproxEq [boo, 0, 0, boo]) (semantics bell))
  assert "Bell measured-wire trace"
    (case execCirc 2 measureBell of
      Right ((MeasuredWire 1, MeasuredWire 2), circuit, []) ->
        drop 2 (gates circuit) == [Gate 3 Measure [] [1] Nothing, Gate 4 Measure [] [2] Nothing]
      _ -> False)
  ((reg, bat), demon, _) <- either (fail . show) pure (execCirc 3 (demonCycle 2))
  assert "Demon register and battery allocate distinct qubit wires"
    (reg == [1,2] && bat == [3,4] && map wireId (wires demon) == [1,2,3,4])
  assert "Demon gate order and register control directions"
    (map gateType (gates demon) == [Hadamard, Hadamard, CNOT, CNOT] &&
     map controlQubits (drop 2 (gates demon)) == [[1],[2]] &&
     map targetQubits (drop 2 (gates demon)) == [[3],[4]] &&
     circuitDepth demon == 2)
  assert "Demon two-pair transfer populates only matched register/battery words"
    (either (const False) (stateApproxEq [if i `elem` [0,5,10,15] then 0.5 else 0 | i <- [0..15 :: Int]])
      (semantics demon))
  assert "Mismatched registers rejected"
    (execCirc 3 (coupleToBattery [1] []) == Left (CircRegisterMismatch 1 0))
  assert "Self-controlled CNOT rejected"
    (case execCirc 4 (cnot 1 1) of Left (CircUnsupported _) -> True; _ -> False)
  assert "Unallocated wire rejected"
    (case execCirc 4 (cnot 1 2) of Left (CircUnsupported _) -> True; _ -> False)
  assert "Register-battery overlap rejected"
    (case execCirc 4 (coupleToBattery [1,2] [2,1]) of Left (CircUnsupported _) -> True; _ -> False)
  assert "Empty demon cycle rejected"
    (case execCirc 3 (demonCycle 0) of Left (CircUnsupported _) -> True; _ -> False)
  putStrLn "PASS native-circuits: 12 checks"
  where
    boo = (1 / sqrt 2) :+ 0
