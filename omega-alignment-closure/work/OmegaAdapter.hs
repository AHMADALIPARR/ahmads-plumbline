{-# LANGUAGE DataKinds #-}
-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module OmegaAdapter (compileOmegaNative, canonicalCompileAgrees, frozenStagesAgree) where
import NativeCompiler (PipelineResult(..), StageOut(..), runPipeline)
import OmegaCompiler (Artifact, Phase(..), StageError, compileOmega, artifactPayload)
import OmegaKernel (bddPayload, linearPayload, sealPayload, governancePayload)
import OmegaPaper (splitEvidenceChain, chainFlags)

compileOmegaNative :: Artifact 'Raw -> Either StageError (Artifact 'Exported)
compileOmegaNative = compileOmega

canonicalCompileAgrees :: Artifact 'Raw -> Bool
canonicalCompileAgrees raw = case (compileOmega raw, runPipeline Nothing raw) of
    (Right a, PipelineOk _ b) -> artifactPayload a == artifactPayload b
    _ -> False

frozenStagesAgree :: PipelineResult -> Bool
frozenStagesAgree (PipelineFailed _ _ _) = False
frozenStagesAgree (PipelineOk outs _) = case map soPayload outs of
    [_,_,_,_,_,p6,p7,p8,p9,p10,p11,_] ->
        bddPayload p6 == Right p7 && linearPayload p9 == Right p9 &&
        sealPayload p9 == Right p10 && governancePayload p10 == Right p11 &&
        case splitEvidenceChain p9 of
          Right (Just (raw,seals),circ) -> circ == p8 && and (chainFlags raw seals circ)
          _ -> False
    _ -> False
