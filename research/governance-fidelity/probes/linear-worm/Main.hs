-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where
import LinearWire
import WormGovernance

main :: IO ()
main = do
    let serial = [SingleGate 0, SingleGate 0, SingleGate 0, DoubleGate 0 1, SingleGate 1, SingleGate 1]
        c = GovernanceCheckpoint "ordinary-local-fixture-digest" "missing-fixture.img" "" 1 "operator" "compile" "sample" "" "" "" "" 0 ""
        c0 = sealCheckpoint c
        c1 = sealCheckpoint (c { cpPreviousSeal = cpSeal c0, cpWorldEpoch = 1 })
    putStrLn $ "linear_single=" ++ show (checkCircuit 1 [SingleGate 0])
    putStrLn $ "linear_sequential=" ++ show (checkCircuit 1 [SingleGate 0, SingleGate 0])
    putStrLn $ "linear_unused=" ++ show (checkCircuit 1 [])
    putStrLn $ "affine_unused=" ++ show (setKind 0 Affine (newTracker 1) >>= verifyNoLeaks)
    putStrLn $ "control_only=" ++ show (checkCircuit 2 [DoubleGate 0 1])
    putStrLn $ "bad_target=" ++ show (checkCircuit 1 [SingleGate 2])
    putStrLn $ "bad_control=" ++ show (checkCircuit 1 [DoubleGate 2 0])
    putStrLn $ "aliased_control_target_depth=" ++ show (wireDepth 1 [DoubleGate 0 0])
    putStrLn $ "depth_parallel=" ++ show (wireDepth 2 [SingleGate 0, SingleGate 1])
    putStrLn $ "depth_synchronized=" ++ show (wireDepth 2 serial)
    putStrLn $ "genuine_checkpoint=" ++ show (verifyCheckpoint c0)
    putStrLn $ "changed_epoch_verifies=" ++ show (verifyCheckpoint (c0 { cpWorldEpoch = 1 }))
    putStrLn $ "genuine_chain=" ++ show (verifyChain [c0, c1])
    putStrLn $ "image_reference_check_without_existing_image=" ++ show (verifyImageRecoverable (cpWorldImageHash c0) c0)
