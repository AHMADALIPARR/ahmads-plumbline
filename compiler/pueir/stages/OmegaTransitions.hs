-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module OmegaTransitions
  ( stageTransforms, stageInputs, replayTrace, adaptResonance, adaptPrimeMask, adaptBoundary
  , boundaryToProgram, stageEvidenceStrings, omegaWorldDigestInt, buildSealChain
  ) where
import Data.Bits (testBit)
import Data.List (foldl')
import OmegaBoundary (BoundaryPayload(..), boundaryStage, decodeBoundaryPayload)
import OmegaField (fieldStage)
import OmegaKernel (bddPayload)
import OmegaPirtm (PirtnProgram(..), TensorOp(..), encodeBoundary, pirtmStage)
import OmegaPoly (polyStage)
import OmegaPrimeMask (MaskedResonance(..), maskBits, maskDecode, primeMaskStage)
import OmegaQuantum (quantumStage)
import OmegaResonance (PhiVal(..), QPair(..), resDecode, resonanceStage)
import OmegaSeal (StageSeal, genesisSeal, sealHash, sealStage)
import OmegaTypes (StageError(..))
showQPair :: QPair -> String
showQPair q = show (qpNum q) ++ "/" ++ show (qpDen q)

-- | S3 -> S4: validate the full S3 resonance encoding with
-- S3's own resDecode (the approx field is checked against
-- the exact value, so a tampered approx is rejected), then
-- re-emit the short form "R:<a>/<b>" that S4 accepts.
-- The exact value (a, b) is preserved.
adaptResonance :: String -> Either StageError (String)
adaptResonance art = case resDecode (art) of
    Left err -> Left (StageFailed ("adaptResonance: " ++ err))
    Right (_word, PhiVal a b) ->
        Right ("R:" ++ showQPair a ++ ":" ++ showQPair b)

-- | S4 -> S5: validate the PM payload with S4's own
-- maskDecode, then emit "primemask:<maskBits>" for S5.
-- The masked values (ma, mb) are sealed in S4's output
-- but are not consumed by S5 (its input contract is the
-- mask word alone); that is recorded, not hidden.
adaptPrimeMask :: String -> Either StageError (String)
adaptPrimeMask art = case maskDecode (art) of
    Nothing ->
        Left
            (StageFailed
                "adaptPrimeMask: malformed PrimeMask payload")
    Just mr ->
        Right ("primemask:" ++ show (maskBits (mrMask mr)))

-- | S5 -> S6: map a verified boundary certificate's orbit
-- (anchor + orbit mask) to a PIRTM tensor program.
-- INTEGRATION-DEFINED mapping (not from Rust): 12 tensors
-- (indices 0..11); a base MatMul from the anchor, plus one
-- MatMul per set generator bit of the orbit mask, all
-- accumulating into tensor 11. All ops are MatMul (they
-- lower to CNOTs only, so S7 can lower the program).
-- (anchor, mask) determines the seed (urefApply mask anchor
-- = seed), so the program encodes the orbit path. The base
-- op guarantees a non-empty program even when the mask is 0.
-- No index is 11 except the output tensor, so no CNOT is
-- degenerate (control /= target).
boundaryToProgram :: BoundaryPayload -> PirtnProgram
boundaryToProgram bp =
    let a = bpAnchor bp
        m = bpOrbitMask bp
        baseOp = MatMul a ((a + 1) `mod` 6) 11
        bitOps =
            [ MatMul i ((i + 1) `mod` 11) 11
            | i <- [0 .. 10]
            , testBit m i
            ]
    in PirtnProgram 12 (baseOp : bitOps)

-- | S5 -> S6: parse and validate the boundary certificate
-- with S5's own decodeBoundaryPayload, then emit the orbit
-- program as the Boundary payload S6's decoder expects
-- ("PIRTMv1|n=<num_tensors>|<ops>").
adaptBoundary :: String -> Either StageError (String)
adaptBoundary art = case decodeBoundaryPayload (art) of
    Left err -> Left (StageFailed ("adaptBoundary: " ++ err))
    Right bp ->
        Right (encodeBoundary (boundaryToProgram bp))

omegaWorldDigestInt :: String
omegaWorldDigestInt =
    "c3e78ce0205adc2dbdcf715d16d8c0d60ace6232035403c14fea9636d5607834"

-- | The per-stage evidence strings, in stage order. S10's
-- evidence is "linearCheck:PASS" (the frozen wormSeal's
-- evidence for the stage-10 seal).
stageEvidenceStrings :: [String]
stageEvidenceStrings =
    [ "fieldStage:PASS"
    , "polyStage:PASS"
    , "resonanceStage:PASS"
    , "primeMask:PASS"
    , "boundaryLattice:certificate-verified"
    , "pirtmCompile:PASS"
    , "bddEquivalence:PASS"
    , "quantumStage:PASS"
    , "linearCheck:PASS"
    , "linearCheck:PASS"
    , "agentGovernance:PASS"
    , "paperExport:PASS"
    ]

-- | Build the chained seal list from the 12 stage payloads
-- in order: seal i chains from seal (i-1)'s hash (genesis
-- for i = 1), with the per-stage evidence, policy 1, and
-- the world digest. Implemented with foldl' (a library
-- combinator); this module defines no recursive function.
buildSealChain :: [String] -> [StageSeal]
buildSealChain payloads =
    reverse
        (snd
            (foldl'
                step
                (genesisSeal, [])
                (zip [1 ..] (zip payloads stageEvidenceStrings))))
  where
    step (prev, acc) (n, (payload, ev)) =
        let s = sealStage n prev payload ev 1 omegaWorldDigestInt
        in (sealHash s, s : acc)

-- The validated successor functions and the exact adapter functions used
-- by the typed pipeline. Trace replay checks each actual output independently.
stageInputs :: [String -> Either StageError String]
stageInputs = [Right, Right, Right, adaptResonance, adaptPrimeMask, adaptBoundary, Right, Right]

stageTransforms :: [String -> Either StageError String]
stageTransforms = [fieldStage, polyStage, resonanceStage, primeMaskStage,
                   boundaryStage, pirtmStage, bddPayload, quantumStage]

replayTrace :: String -> [String] -> [Bool]
replayTrace raw outputs =
    let (_, _, flags) = foldl' step (raw, True, []) (zip3 stageInputs stageTransforms outputs)
    in if length outputs == 8 then flags else replicate 8 False
  where
    step (previous, valid, flags) (adapter, transform, claimed) =
        let ok = valid && (adapter previous >>= transform) == Right claimed
        in (claimed, ok, flags ++ [ok])
