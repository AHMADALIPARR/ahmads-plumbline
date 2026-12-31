-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where
import Bdd
import HologramRuntime
import Data.Either (isLeft, isRight)
import Data.List (sort)

result :: Show a => String -> a -> IO ()
result key value = putStrLn (key ++ "\t" ++ show value)

runGate :: BoolGate -> [[Bool]] -> Maybe [Bool]
runGate gate assignments = fmap (\node -> map (evaluate node) assignments) (gateToBdd gate)

main :: IO ()
main = do
  let assignments = [[a,b] | a <- [False,True], b <- [False,True]]
  result "B01_EQ_GATE_SAME" (structuralEquivalent [CnotGate 0 1] [CnotGate 0 1])
  result "B02_EQ_GATE_DIFF" (structuralEquivalent [CnotGate 0 1] [NonBooleanGate "SWAP"])
  result "B03_DOUBLE_NOT_VS_EMPTY" (structuralEquivalent [PauliXGate 0,PauliXGate 0] [])
  result "B04_MISSING" (evaluate (variable 1 (terminal False) (terminal True)) [])
  result "B05_NEGATIVE_IDX" (evaluate (variable (-1) (terminal False) (terminal True)) [True])
  result "B06_X" (runGate (PauliXGate 0) assignments)
  result "B07_CNOT" (runGate (CnotGate 0 1) assignments)
  result "B08_CNOT_TARGET_REFERENCE" [control /= target | [control,target] <- assignments]
  result "B09_H" (gateToBdd (NonBooleanGate "Hadamard"))
  result "B10_SWAP" (gateToBdd (NonBooleanGate "SWAP"))
  result "B11_Z" (gateToBdd (NonBooleanGate "PauliZ"))
  result "H01_DEFAULT_ORIGINAL_FIELDS" (cfgWormSeal defaultConfig, cfgAgentGovernance defaultConfig, cfgMaxSteps defaultConfig)
  result "H02_DEFAULT_ADDED_FIELDS" (cfgMaxResources defaultConfig,cfgLeaseEpochs defaultConfig)
  let rt = newRuntime defaultConfig 9 1
  let falseCfg = defaultConfig {cfgWormSeal=False,cfgAgentGovernance=False}
  result "H03_FALSE_CONSTRUCTOR" (cfgWormSeal (rtConfig (newRuntime falseCfg 9 1)),cfgAgentGovernance (rtConfig (newRuntime falseCfg 9 1)))
  result "H04_DISABLE_DEFAULTS" (isLeft (disableControl "worm_seal" defaultConfig),isLeft (disableControl "agent_governance" defaultConfig))
  result "H05_DISABLE_ALREADY_FALSE" (isRight (disableControl "worm_seal" falseCfg),isRight (disableControl "agent_governance" falseCfg))
  result "H06_BUDGET_TOO_BIG" (consumeSteps 1000001 rt)
  result "H07_NEGATIVE_COUNT" (fmap rtStepsUsed (consumeSteps (-1) rt))
  result "H08_INT_OVERFLOW" (fmap rtStepsUsed (consumeSteps maxBound (rt {rtStepsUsed=1})))
  result "H09_TERMINATED_RESOURCE" (fmap rtResourcesLive (allocateResource (rt {rtTerminated=True})))
  result "H10_TERMINATED_STEPS" (isLeft (consumeSteps 1 (rt {rtTerminated=True})))
  result "H11_RESOURCE_BOUND" (isLeft (allocateResource (rt {rtResourcesLive=1024})))
  result "H12_NEGATIVE_CONFIG" (cfgMaxSteps (rtConfig (newRuntime (defaultConfig {cfgMaxSteps=(-4)}) 0 1)))
  result "H13_PUBLIC_REPLACE_CONFIG" (fmap rtStepsUsed (consumeSteps 1000001 (rt {rtConfig=defaultConfig {cfgMaxSteps=1000001}})))
  result "H14_LEASE_UNUSED" (fmap rtStepsUsed (consumeSteps 1 (newRuntime (defaultConfig {cfgLeaseEpochs=0}) 9 1)))
  let sealed = rt {rtCheckpointSeals=["auth"],rtStepsUsed=99,rtResourcesLive=3}
  result "H15_SAVE_FIELDS" (saveWorld sealed)
  result "H16_RESTORE_BAD_POLICY" (isLeft (restoreWorld 2 ["auth"] 9 sealed))
  result "H17_RESTORE_FORGED_SEAL" (fmap (\(r,epochs) -> (rtCheckpointSeals r,rtEpoch r,epochs)) (restoreWorld 1 ["bogus"] 5 sealed))
  result "H18_RESTORE_NONMONOTONIC_EPOCH" (fmap (\(r,epochs) -> (rtEpoch r,rtStepsUsed r,rtResourcesLive r,epochs)) (restoreWorld 1 ["auth"] (-1) sealed))
  result "H19_END_UNVERIFIED_STRING" (fmap rtTerminated (endWorld "Governor" rt))
  result "H20_END_DEMON" (isLeft (endWorld "Demon" rt))
  result "H21_MAX_BOUND" (maxBound::Int)
