{-# LANGUAGE DataKinds #-}
-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module NativeCompiler
  ( StageOut (..)
  , PipelineResult (..)
  , Fault (..)
  , demonholeN4Raw
  , demonholeRaw
  , encodeGatesRaw
  , encodeGateRaw
  , adaptResonance
  , adaptPrimeMask
  , adaptBoundary
  , boundaryToProgram
  , runPipeline
  , compileNative
  , wrapEvidenceChain
  , pipelinePayloads
  , pipelineFailedStage
  , stageEvidenceStrings
  , omegaWorldDigestInt
  , buildSealChain
  ) where
import Data.List (intercalate)
import Data.Ratio ((%))
import DemonHoleCirc (demonholeCount, demonholeGates)
import OmegaCompiler
import OmegaTransitions
import Quipper.Gates (Gate(..), gateTypeCode)
rzParamScale :: Double
rzParamScale = 1000000

-- | Encode one native Circ gate as integers:
-- [typeCode, nControls, controls..., nTargets, targets...,
--  hasParam, paramScaled]. typeCode is gateTypeCode (the
-- Go iota value: Hadamard 0, PauliX 1, T 5, Rz 10, CNOT 11,
-- SWAP 13, ...). paramScaled is round (theta * 1e6) for a
-- parameterized gate, else 0.
encodeGateRaw :: Gate -> [Integer]
encodeGateRaw g =
    let code = toInteger (gateTypeCode (gateType g))
        cs = map toInteger (controlQubits g)
        ts = map toInteger (targetQubits g)
        (hasP, pScaled) = case parameter g of
            Nothing -> (0, 0)
            Just theta -> (1, round (theta * rzParamScale))
    in [code, toInteger (length cs)]
        ++ cs
        ++ [toInteger (length ts)]
        ++ ts
        ++ [hasP, pScaled]

-- | Encode a gate list as the Raw "D:<n>:<ints>" payload
-- (S1's signed-decimal input format).
encodeGatesRaw :: [Gate] -> String
encodeGatesRaw gates =
    let ints = concatMap encodeGateRaw gates
    in "D:"
        ++ show (length ints)
        ++ ":"
        ++ intercalate "," (map show ints)

-- | The DemonHole N=4 frame as a Raw payload: the real
-- gate list from the PUEIR kernel (g = 1/2, beta = 1, the
-- driver2 canonical values), 148 logical gates. Fails if
-- the gate count is not 148 (the recurrence value).
demonholeN4Raw :: Either String String
demonholeN4Raw = demonholeRaw 4

demonholeRaw :: Int -> Either String String
demonholeRaw n
    | n `notElem` [1,2,4] = Left "demonholeRaw: expected N=1,2,4"
    | otherwise = case demonholeGates (1 % 2) (1 % 1) n of
        Left e -> Left (show e)
        Right gs | length gs == demonholeCount n -> Right (encodeGatesRaw gs)
                 | otherwise -> Left "demonholeRaw: count mismatch"

-- Both entry points use the canonical indexed pipeline.
compileNative :: Artifact 'Raw -> Either StageError (Artifact 'Exported)
compileNative = compileOmega

pipelinePayloads :: PipelineResult -> [String]
pipelinePayloads (PipelineOk outs _) = map soPayload outs
pipelinePayloads (PipelineFailed _ _ outs) = map soPayload outs

pipelineFailedStage :: PipelineResult -> Maybe Int
pipelineFailedStage (PipelineOk _ _) = Nothing
pipelineFailedStage (PipelineFailed n _ _) = Just n
