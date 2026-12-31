{-# LANGUAGE DataKinds #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE KindSignatures #-}
-- | GADT-indexed Omega compiler: a finite, typed,
-- evidence-carrying compiler DAG.
--
-- Twelve transitions, S1..S12, over thirteen phases. There
-- is deliberately NO constructor for Edge 'Raw 'Governed
-- (no skip), Edge 'Quantum 'Field (no backward step), or
-- Edge 'Sealed 'Sealed (no self-edge). The declared
-- transition graph therefore cannot skip a mandatory stage,
-- move backward, or transition into itself.
--
-- The Artifact constructors are private to this module
-- (the compiler authority). Only the type Artifact and the
-- smart constructors are exported: mkRaw is the sole entry
-- point (a Raw artifact from supplied bytes); every other
-- phase is reachable only through the stage functions.
-- unsafeTestArtifact is a TEST-ONLY escape hatch (see below).
--
-- The stage functions are wired to EXISTING implementations
-- where one exists. Where no callable existing Haskell
-- implementation exists, the stage returns
-- Left (StageUnimplemented ...) and the fact is reported;
-- a mock success is never returned.
--
-- Wiring (see the evidence file for the full table):
--   S7  bddEquivalence  -> Bdd.gateToBdd (sovereign-utqc Bdd)
--   S9  linearCheck     -> LinearObject.allocate/requireLive
--   S10 wormSeal        -> OmegaSeal.sealStage (native Sha256)
--   S11 agentGovernance -> Governance.requirePermission/castVote
--   S1, S2, S3, S4, S5, S6, S8, S12 -> Left (unimplemented).
-- In particular compileOmega stops at S1 (simdField has no
-- existing Haskell implementation), so the full pipeline
-- does not run end-to-end; the wired stages are verified
-- in isolation by the driver.
--
-- This module constrains the DECLARED stage graph. It does
-- not by itself prove the underlying implementations are
-- recursion-free; that is a separate static call-graph
-- audit (see the evidence file).
--
-- Base only. No new dependencies.
module OmegaCompiler
  ( Phase (..)
  , Edge (..)
  , Stage (..)
  , StageError (..)
  , Artifact
  , mkRaw
  , artifactPayload
  , unsafeTestArtifact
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
  ) where

import Bdd (BddNode, BoolGate (..), gateToBdd)
import Data.Char (isDigit, ord)
import Data.List (foldl')
import Governance
    ( AgentIdentity (..)
    , AgentRole (..)
    , Permission (..)
    , Vote (..)
    , castVote
    , newRecord
    , registerAgent
    , requireAuthorityValid
    , requirePermission
    )
import LinearObject
    ( OwnerCapability (..)
    , Registry
    , ResourceKind (..)
    , allocate
    , computeContentSeal
    , lookupRecord
    , requireLive
    )
import OmegaSeal (genesisSeal, sealStage, sealHash, verifySeal)

-- ── Phases and edges ────────────────────────────────────────

-- | The thirteen compiler phases. Raw is the supplied
-- input; Exported is the sealed theorem export.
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

-- ── Artifacts (constructors private) ────────────────────────

-- | A typed artifact. The payload is canonical bytes (a
-- String). The constructor MkArtifact is NOT exported: the
-- only way to manufacture an Artifact outside this module
-- is mkRaw (a Raw artifact) or unsafeTestArtifact (test
-- only). Every other phase is produced only by its stage
-- function, so a value of type Artifact 'Sealed is evidence
-- that the sealing stage ran (modulo the test-only escape
-- hatch, which the driver uses only in isolation).
data Artifact (p :: Phase) where
    MkArtifact :: String -> Artifact p

-- | The sole entry point: a Raw artifact from supplied
-- canonical bytes.
mkRaw :: String -> Artifact 'Raw
mkRaw = MkArtifact

-- | Read an artifact's canonical payload bytes.
artifactPayload :: Artifact p -> String
artifactPayload (MkArtifact payload) = payload

-- | TEST-ONLY escape hatch: manufacture an artifact at any
-- phase without passing through the stage pipeline. This
-- BYPASSES the validated interface. It exists only so the
-- driver can feed the wired stages directly in isolation
-- (the full pipeline stops at the first unimplemented
-- stage, S1). It is NOT part of the compiler authority and
-- must never be used to claim an artifact was produced by
-- the pipeline. Any artifact built with it carries no
-- pipeline evidence.
unsafeTestArtifact :: String -> Artifact p
unsafeTestArtifact = MkArtifact

-- ── Stage interface ─────────────────────────────────────────

-- | A stage failure. Unimplemented means no callable
-- existing implementation exists for the stage; Failed
-- means an implementation ran and rejected the input.
data StageError
    = StageUnimplemented String
    | StageFailed String
    deriving (Show, Eq)

-- | An indexed stage: its Edge witness plus the function
-- that carries an artifact from the source phase to the
-- target phase, failing (Either) at the first problem.
data Stage (i :: Phase) (o :: Phase) =
    Stage (Edge i o) (Artifact i -> Either StageError (Artifact o))

-- | Run one indexed stage.
runStage :: Stage i o -> Artifact i -> Either StageError (Artifact o)
runStage (Stage _ f) = f

-- | Lift a String error from an existing implementation
-- into a StageError.
liftStageError :: Either String a -> Either StageError a
liftStageError (Left err) = Left (StageFailed err)
liftStageError (Right x) = Right x

-- ── Compiler constants ──────────────────────────────────────

-- | The world the compiler binds seals and governance to.
omegaWorld :: String
omegaWorld = "plumbline-world"

-- | The world epoch the compiler operates at.
omegaEpoch :: Int
omegaEpoch = 1

-- | The constitutional policy version bound into seals
-- and governance records.
omegaPolicyVersion :: Int
omegaPolicyVersion = 1

-- | The native world image digest bound into seals and
-- governance records: the SHA-256 of the saved Poplog
-- world image (poplog/world/world.img), recorded in
-- poplog/world/world.img.sha256. The digest binds the
-- seal to that image; the image itself is retained in
-- the workspace. A hash alone cannot restore the world.
omegaWorldDigest :: String
omegaWorldDigest =
    "c3e78ce0205adc2dbdcf715d16d8c0d60ace6232035403c14fea9636d5607834"

-- ── Unimplemented stages ────────────────────────────────────
-- Each returns Left (StageUnimplemented ...), naming the
-- missing implementation. No mock success is returned.

-- | S1: Raw -> Field (SIMD field).
-- No existing Haskell SIMD-field implementation exists in
-- the workspace. The PUEIR ExactAlgebra is Q(sqrt 2), not
-- a SIMD field stage, and is not a callable Raw -> Field
-- transform.
simdField :: Artifact 'Raw -> Either StageError (Artifact 'Field)
simdField _ =
    Left
        (StageUnimplemented
            "simdField: no existing Haskell SIMD-field implementation")

-- | S2: Field -> Polynomial.
-- No existing Haskell polynomial-stage implementation
-- exists in the workspace.
polynomial :: Artifact 'Field -> Either StageError (Artifact 'Polynomial)
polynomial _ =
    Left
        (StageUnimplemented
            "polynomial: no existing Haskell polynomial-stage implementation")

-- | S3: Polynomial -> Resonance.
-- The resonance bridge is Clojure (resonance.clj, not
-- executed under Haskell) and ResonanceVerify.hs is a
-- Main driver that verifies one fixed TRS value; it is not
-- a callable Polynomial -> Resonance transform.
resonanceWord :: Artifact 'Polynomial -> Either StageError (Artifact 'Resonance)
resonanceWord _ =
    Left
        (StageUnimplemented
            "resonanceWord: no callable Haskell Polynomial -> Resonance transform (Clojure resonance not executed; ResonanceVerify is a fixed-value Main driver)")

-- | S4: Resonance -> PrimeMask.
-- No existing Haskell prime-mask implementation exists in
-- the workspace.
primeMask :: Artifact 'Resonance -> Either StageError (Artifact 'PrimeMask)
primeMask _ =
    Left
        (StageUnimplemented
            "primeMask: no existing Haskell prime-mask implementation")

-- | S5: PrimeMask -> Boundary.
-- No existing Haskell boundary-lattice implementation
-- exists; the geometry obligations (b(r), Phi(r), throat,
-- embedding) are outstanding (0 verified).
boundaryLattice :: Artifact 'PrimeMask -> Either StageError (Artifact 'Boundary)
boundaryLattice _ =
    Left
        (StageUnimplemented
            "boundaryLattice: no existing Haskell boundary-lattice implementation (geometry obligations outstanding)")

-- | S6: Boundary -> PIRTM.
-- PIRTM is a specification, not an implemented Haskell
-- stage, in the workspace.
pirtmCompile :: Artifact 'Boundary -> Either StageError (Artifact 'PIRTM)
pirtmCompile _ =
    Left
        (StageUnimplemented
            "pirtmCompile: no existing Haskell Boundary -> PIRTM implementation (PIRTM is a specification only)")

-- ── Wired stage S7: PIRTM -> BDD ────────────────────────────

-- | Parse one gate token of the PIRTM payload encoding.
-- Gates are separated by ';' (a space is also a separator).
--   X<n>    -> PauliXGate n   (Boolean NOT on qubit n)
--   C<c>,<t> -> CnotGate c t  (Boolean CNOT)
-- Anything else is a NonBooleanGate token, which
-- Bdd.gateToBdd rejects (returns Nothing).
parseGate :: String -> BoolGate
parseGate token =
    case token of
      'X' : rest
        | not (null rest) && all isDigit rest ->
            PauliXGate (digitsToInt rest)
        | otherwise -> NonBooleanGate token
      'C' : rest ->
        case break (== ',') rest of
          (cs, ',' : ts)
            | not (null cs)
                && not (null ts)
                && all isDigit cs
                && all isDigit ts ->
                CnotGate (digitsToInt cs) (digitsToInt ts)
            | otherwise -> NonBooleanGate token
          _ -> NonBooleanGate token
      _ -> NonBooleanGate token

-- | Parse the PIRTM payload into a gate sequence.
-- Semicolons are treated as separators (via words).
parseGates :: String -> [BoolGate]
parseGates payload = map parseGate (words (map toSpace payload))
  where
    toSpace ';' = ' '
    toSpace c = c

-- | Convert a decimal digit string to an Int. The input
-- must be non-empty and all digits (checked by the caller).
digitsToInt :: String -> Int
digitsToInt = foldl' step 0
  where
    step acc c = acc * 10 + (ord c - ord '0')

-- | S7: PIRTM -> BDD, wired to the existing sovereign-utqc
-- Bdd module. Each PIRTM gate is lowered to a BDD node by
-- Bdd.gateToBdd (Boolean gates only). A non-Boolean gate
-- makes gateToBdd return Nothing and the stage fails; an
-- empty gate sequence also fails. The BDD artifact payload
-- is the Show encoding of the resulting BDD nodes.
-- This is structural lowering (gate -> BDD node), not a
-- claim of general semantic equivalence; Bdd labels its
-- comparison structural, and so does this stage.
bddEquivalence :: Artifact 'PIRTM -> Either StageError (Artifact 'BDD)
bddEquivalence art =
    let gates = parseGates (artifactPayload art)
     in case gates of
          [] -> Left (StageFailed "bddEquivalence: empty gate sequence")
          _ ->
            case sequence (map gateToBdd gates) of
              Nothing ->
                Left
                    (StageFailed
                        "bddEquivalence: non-Boolean gate in PIRTM payload (Bdd.gateToBdd returned Nothing)")
              Just nodes ->
                Right (MkArtifact (show (nodes :: [BddNode])))

-- ── Unimplemented stage S8 ──────────────────────────────────

-- | S8: BDD -> Quantum.
-- The PUEIR kernel (Circuit/DemonHole) is the quantum
-- layer, but it does not accept a BDD input: there is no
-- existing BDD -> Circ adapter, and the kernel builds
-- circuits from its own specification, not from a BDD.
-- So this stage is unimplemented (no adapter), not mocked.
quantumLayer :: Artifact 'BDD -> Either StageError (Artifact 'Quantum)
quantumLayer _ =
    Left
        (StageUnimplemented
            "quantumLayer: no existing BDD -> Circ adapter (PUEIR kernel does not accept a BDD input)")

-- ── Wired stage S9: Quantum -> Linear ───────────────────────

-- | S9: Quantum -> Linear, wired to the existing
-- LinearObject ownership enforcement. The quantum
-- artifact's payload is allocated as a LinearObject
-- resource (unique ownership, content seal, live
-- lifecycle) in a fresh registry, and the allocation is
-- verified live. The payload passes through unchanged;
-- the Linear phase is the evidence that the ownership
-- check ran and passed. The resource kind is ModelKind
-- (a compiled model artifact); the owner is the compiler
-- capability "omega-compiler".
linearCheck :: Artifact 'Quantum -> Either StageError (Artifact 'Linear)
linearCheck art = do
    let payload = artifactPayload art
        contentSeal =
            computeContentSeal ModelKind omegaWorld omegaEpoch payload
        objectId = "omega-quantum-" ++ contentSeal
        capability = OwnerCapability "omega-compiler"
    reg <-
        liftStageError
            (allocate
                objectId
                ModelKind
                capability
                omegaWorld
                omegaEpoch
                payload
                ([] :: Registry))
    record <-
        case lookupRecord objectId reg of
          Nothing ->
            Left
                (StageFailed
                    "linearCheck: allocated record not found in registry")
          Just rec -> Right rec
    _ <- liftStageError (requireLive record)
    Right (MkArtifact payload)

-- ── Wired stage S10: Linear -> Sealed ───────────────────────

-- | S10: Linear -> Sealed, wired to OmegaSeal (native
-- SEDP-002 SHA-256, canonical length-prefixed encoding).
-- The stage seals the Linear artifact: stage id 10, the
-- genesis previous-seal (the pipeline's earlier stages
-- are unimplemented and produce no seal, so the chain
-- starts at genesis here), evidence "linearCheck:PASS"
-- (the artifact being at phase Linear is the evidence
-- that linearCheck ran and passed), policy version 1, and
-- the native world image digest. The seal is verified by
-- recomputation before the Sealed artifact is produced.
-- The Sealed payload carries the seal and the original
-- payload.
wormSeal :: Artifact 'Linear -> Either StageError (Artifact 'Sealed)
wormSeal art =
    let payload = artifactPayload art
        sealed =
            sealStage
                10
                genesisSeal
                payload
                "linearCheck:PASS"
                omegaPolicyVersion
                omegaWorldDigest
     in if verifySeal sealed
          then
            Right
                (MkArtifact
                    ("seal:" ++ sealHash sealed ++ "|payload:" ++ payload))
          else Left (StageFailed "wormSeal: seal verification failed")

-- ── Wired stage S11: Sealed -> Governed ─────────────────────

-- | S11: Sealed -> Governed, wired to the existing
-- sovereign-utqc Governance module. A designated governor
-- agent ("omega-governor", role Governor, permissions
-- PermGovern and PermVote, authority valid at epoch 1) is
-- registered, its authority and PermGovern permission are
-- required, and it casts a vote bound to the sealed
-- artifact, the world image digest, the policy version
-- and the epoch. The vote is cast by the designated
-- compiler governance authority, not by an external agent;
-- that is stated here, not hidden. The Governed payload
-- is the sealed payload unchanged.
agentGovernance :: Artifact 'Sealed -> Either StageError (Artifact 'Governed)
agentGovernance art = do
    let payload = artifactPayload art
        governor =
            AgentIdentity
                { agentName = "omega-governor"
                , agentRole = Governor
                , agentPermissions = [PermGovern, PermVote]
                , agentGrantedEpoch = 0
                , agentExpiresEpoch = 100
                }
    registry <- liftStageError (registerAgent governor [])
    _ <- liftStageError (requireAuthorityValid omegaEpoch governor)
    _ <- liftStageError (requirePermission PermGovern governor)
    let record =
            newRecord
                payload
                omegaWorldDigest
                omegaPolicyVersion
                omegaEpoch
        vote =
            Vote
                { voteAgent = "omega-governor"
                , voteApproved = True
                , voteReason = "omega-seal-verified"
                , voteArtifact = payload
                , voteImageHash = omegaWorldDigest
                , votePolicyVersion = omegaPolicyVersion
                , voteEpoch = omegaEpoch
                }
    _ <- liftStageError (castVote registry vote record)
    Right (MkArtifact payload)

-- ── Unimplemented stage S12 ─────────────────────────────────

-- | S12: Governed -> Exported (paper export and final
-- release). No existing paper-export implementation
-- exists in the workspace; the sealed theorem export is
-- a document, not a compiled stage.
paperExport :: Artifact 'Governed -> Either StageError (Artifact 'Exported)
paperExport _ =
    Left
        (StageUnimplemented
            "paperExport: no existing paper-export implementation (sealed theorem export not implemented)")

-- ── Indexed stage values ────────────────────────────────────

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

-- ── The static pipeline ─────────────────────────────────────

-- | The Omega compilation pipeline: a completely static
-- composition. Either terminates the pipeline at the first
-- failure. These stage functions are connected to the
-- existing implementations named above (S7, S9, S10, S11);
-- the rest return Left (unimplemented). In particular the
-- pipeline stops at S1 today, because simdField has no
-- existing Haskell implementation.
compileOmega :: Artifact 'Raw -> Either StageError (Artifact 'Exported)
compileOmega raw =
        simdField raw
    >>= polynomial
    >>= resonanceWord
    >>= primeMask
    >>= boundaryLattice
    >>= pirtmCompile
    >>= bddEquivalence
    >>= quantumLayer
    >>= linearCheck
    >>= wormSeal
    >>= agentGovernance
    >>= paperExport
