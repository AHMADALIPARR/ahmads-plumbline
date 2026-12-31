{-# LANGUAGE DataKinds, GADTs, KindSignatures, RoleAnnotations #-}
-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module OmegaCompiler
  ( Phase (..)
  , Edge (..)
  , Stage
  , StageError (..)
  , Artifact
  , mkRaw
  , artifactPayload
  , runStage
  , stageSimdField
  , stagePolynomial
  , stageResonanceWord
  , stagePrimeMask
  , stageBoundaryLattice
  , stagePirtmCompile
  , stageBddEquivalence
  , stageQuantumLayer
  , stageLinearCheck
  , stageWormSeal
  , stageAgentGovernance
  , stagePaperExport
  , simdField
  , polynomial
  , resonanceWord
  , primeMask
  , boundaryLattice
  , pirtmCompile
  , bddEquivalence
  , quantumLayer
  , linearCheck
  , wormSeal
  , agentGovernance
  , paperExport
  , compileOmega
  , StageOut(..), PipelineResult(..), Fault(..), runPipeline, wrapEvidenceChain
  ) where
import OmegaTypes (StageError(..))
import OmegaTransitions
import OmegaKernel (bddPayload, linearPayload, sealPayload, governancePayload)
import OmegaSeal (StageSeal, encodeField)
import OmegaPaper (paperStage, evidenceChainMarker, encodeEvidenceChain)
import OmegaField (fieldStage)
import OmegaPoly (polyStage)
import OmegaResonance (resonanceStage)
import OmegaPrimeMask (primeMaskStage)
import OmegaBoundary (boundaryStage)
import OmegaPirtm (pirtmStage)
import OmegaQuantum (quantumStage)

data Phase
    = Raw
    | Field
    | Polynomial
    | Resonance
    | PrimeMask
    | Boundary
    | PIRTM
    | BDD
    | Quantum
    | Linear
    | Sealed
    | Governed
    | Exported

-- | The twelve transitions. Each constructor is the unique
-- witness that its source phase may advance to its target
-- phase. No other Edge exists.
data Edge (i :: Phase) (o :: Phase) where
    S1 :: Edge 'Raw 'Field
    S2 :: Edge 'Field 'Polynomial
    S3 :: Edge 'Polynomial 'Resonance
    S4 :: Edge 'Resonance 'PrimeMask
    S5 :: Edge 'PrimeMask 'Boundary
    S6 :: Edge 'Boundary 'PIRTM
    S7 :: Edge 'PIRTM 'BDD
    S8 :: Edge 'BDD 'Quantum
    S9 :: Edge 'Quantum 'Linear
    S10 :: Edge 'Linear 'Sealed
    S11 :: Edge 'Sealed 'Governed
    S12 :: Edge 'Governed 'Exported

data StageOut = StageOut { soStage :: Int, soPhase :: String, soPayload :: String } deriving (Show, Eq)

-- Nominal prevents Coerce from changing a phantom phase.
type role Artifact nominal
data Artifact (p :: Phase) where
    MkArtifact :: String -> String -> [StageOut] -> Artifact p

mkRaw :: String -> Artifact 'Raw
mkRaw raw = MkArtifact raw raw []

artifactPayload :: Artifact p -> String
artifactPayload (MkArtifact payload _ _) = payload

artifactRaw :: Artifact p -> String
artifactRaw (MkArtifact _ raw _) = raw

artifactTrace :: Artifact p -> [StageOut]
artifactTrace (MkArtifact _ _ outs) = outs

data Stage (i :: Phase) (o :: Phase) = Stage (Edge i o) (Artifact i -> Either StageError (Artifact o))

runStage :: Stage i o -> Artifact i -> Either StageError (Artifact o)
runStage (Stage _ f) = f

-- Private constructor path. The public functions select fixed transformations.
advance :: Int -> String -> (String -> Either StageError String) -> Artifact p -> Either StageError (Artifact q)
advance n phase transform (MkArtifact payload raw outs) = do
    output <- transform payload
    pure (MkArtifact output raw (outs ++ [StageOut n phase output]))

simdField :: Artifact 'Raw -> Either StageError (Artifact 'Field)
simdField = advance 1 "Field" fieldStage
polynomial :: Artifact 'Field -> Either StageError (Artifact 'Polynomial)
polynomial = advance 2 "Polynomial" polyStage
resonanceWord :: Artifact 'Polynomial -> Either StageError (Artifact 'Resonance)
resonanceWord = advance 3 "Resonance" resonanceStage
primeMask :: Artifact 'Resonance -> Either StageError (Artifact 'PrimeMask)
primeMask = advance 4 "PrimeMask" (\p -> adaptResonance p >>= primeMaskStage)
boundaryLattice :: Artifact 'PrimeMask -> Either StageError (Artifact 'Boundary)
boundaryLattice = advance 5 "Boundary" (\p -> adaptPrimeMask p >>= boundaryStage)
pirtmCompile :: Artifact 'Boundary -> Either StageError (Artifact 'PIRTM)
pirtmCompile = advance 6 "PIRTM" (\p -> adaptBoundary p >>= pirtmStage)
bddEquivalence :: Artifact 'PIRTM -> Either StageError (Artifact 'BDD)
bddEquivalence = advance 7 "BDD" bddPayload
quantumLayer :: Artifact 'BDD -> Either StageError (Artifact 'Quantum)
quantumLayer = advance 8 "Quantum" quantumStage

wrapEvidenceChain :: String -> [StageSeal] -> String -> String
wrapEvidenceChain raw seals circ =
    evidenceChainMarker ++ encodeField (encodeField raw ++ encodeEvidenceChain seals) ++ circ

linearCheck :: Artifact 'Quantum -> Either StageError (Artifact 'Linear)
linearCheck art =
    advance 9 "Linear" (\p -> linearPayload
        (wrapEvidenceChain (artifactRaw art) (buildSealChain (map soPayload (artifactTrace art))) p)) art
wormSeal :: Artifact 'Linear -> Either StageError (Artifact 'Sealed)
wormSeal = advance 10 "Sealed" sealPayload
agentGovernance :: Artifact 'Sealed -> Either StageError (Artifact 'Governed)
agentGovernance = advance 11 "Governed" governancePayload
paperExport :: Artifact 'Governed -> Either StageError (Artifact 'Exported)
paperExport = advance 12 "Exported" paperStage

stageSimdField :: Stage 'Raw 'Field
stageSimdField = Stage S1 simdField

stagePolynomial :: Stage 'Field 'Polynomial
stagePolynomial = Stage S2 polynomial

stageResonanceWord :: Stage 'Polynomial 'Resonance
stageResonanceWord = Stage S3 resonanceWord

stagePrimeMask :: Stage 'Resonance 'PrimeMask
stagePrimeMask = Stage S4 primeMask

stageBoundaryLattice :: Stage 'PrimeMask 'Boundary
stageBoundaryLattice = Stage S5 boundaryLattice

stagePirtmCompile :: Stage 'Boundary 'PIRTM
stagePirtmCompile = Stage S6 pirtmCompile

stageBddEquivalence :: Stage 'PIRTM 'BDD
stageBddEquivalence = Stage S7 bddEquivalence

stageQuantumLayer :: Stage 'BDD 'Quantum
stageQuantumLayer = Stage S8 quantumLayer

stageLinearCheck :: Stage 'Quantum 'Linear
stageLinearCheck = Stage S9 linearCheck

stageWormSeal :: Stage 'Linear 'Sealed
stageWormSeal = Stage S10 wormSeal

stageAgentGovernance :: Stage 'Sealed 'Governed
stageAgentGovernance = Stage S11 agentGovernance

stagePaperExport :: Stage 'Governed 'Exported
stagePaperExport = Stage S12 paperExport

data PipelineResult = PipelineOk [StageOut] (Artifact 'Exported)
                    | PipelineFailed Int StageError [StageOut]

data Fault = CorruptInput (String -> String) | ForceError String

-- Fault inputs are sent directly to the payload decoder, never assigned an
-- Artifact. Even a valid alternate injected payload cannot produce an artifact.
next :: Maybe (Int, Fault) -> Int -> (String -> Either StageError String) ->
        (String -> Either StageError String) ->
        (Artifact p -> Either StageError (Artifact q)) ->
        Artifact p -> (Artifact q -> PipelineResult) -> PipelineResult
next fault n adapter transform trans art continue =
    case fault of
      Just (target, f) | target == n -> PipelineFailed n (injected f) (artifactTrace art)
      _ -> case trans art of
             Left e -> PipelineFailed n e (artifactTrace art)
             Right b -> continue b
  where
    injected (ForceError msg) = StageFailed msg
    injected (CorruptInput f) =
        case adapter (artifactPayload art) >>= transform . f of
          Left e -> e
          Right _ -> StageFailed "injected valid alternate payload cannot produce an artifact"

runPipeline :: Maybe (Int, Fault) -> Artifact 'Raw -> PipelineResult
runPipeline fault a0 =
    next fault 1 Right fieldStage simdField a0 $ \a1 ->
    next fault 2 Right polyStage polynomial a1 $ \a2 ->
    next fault 3 Right resonanceStage resonanceWord a2 $ \a3 ->
    next fault 4 adaptResonance primeMaskStage primeMask a3 $ \a4 ->
    next fault 5 adaptPrimeMask boundaryStage boundaryLattice a4 $ \a5 ->
    next fault 6 adaptBoundary pirtmStage pirtmCompile a5 $ \a6 ->
    next fault 7 Right bddPayload bddEquivalence a6 $ \a7 ->
    next fault 8 Right quantumStage quantumLayer a7 $ \a8 ->
    next fault 9 Right linearPayload linearCheck a8 $ \a9 ->
    next fault 10 Right sealPayload wormSeal a9 $ \a10 ->
    next fault 11 Right governancePayload agentGovernance a10 $ \a11 ->
    next fault 12 Right paperStage paperExport a11 $ \a12 ->
    PipelineOk (artifactTrace a12) a12

compileOmega :: Artifact 'Raw -> Either StageError (Artifact 'Exported)
compileOmega raw = case runPipeline Nothing raw of
    PipelineOk _ a -> Right a
    PipelineFailed _ e _ -> Left e
