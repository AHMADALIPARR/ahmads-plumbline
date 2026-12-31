-- | Adapter connecting the runnable native pipeline to the
-- canonical frozen OmegaCompiler interface (closure item 4).
--
-- The frozen compileOmega still stops at S1: its stage
-- bodies are Left StageUnimplemented, and this module does
-- NOT change that, does NOT copy or rewrite any frozen
-- module, and does NOT create a duplicate compiler. What
-- this module does is present runPipeline / compileNative
-- (the 12-stage pipeline that chains the real stage
-- functions through the frozen GADT/Phase types) under the
-- canonical interface's type:
--   compileOmegaNative :: Artifact 'Raw
--                      -> Either StageError (Artifact 'Exported)
-- the same type as frozen compileOmega. The connection is
-- verified, not asserted: frozenStagesAgree re-runs the
-- frozen wired stage functions (S7 bddEquivalence, S9
-- linearCheck, S10 wormSeal, S11 agentGovernance) on the
-- pipeline's own recorded intermediate payloads and checks
-- their outputs are identical to the pipeline's recorded
-- outputs -- so the pipeline's S7/S9/S10/S11 steps ARE the
-- frozen functions, not reimplementations. And
-- frozenCompileOmegaStopsAtS1 asserts the frozen pipeline
-- still stops at S1 (the frozen state is preserved).
--
-- ARTIFACT CONSTRUCTION (stated plainly, as in
-- NativeCompiler): MkArtifact is private to OmegaCompiler,
-- so the pipeline's artifacts are built through the
-- unsafeTestArtifact hatch, not MkArtifact. This adapter
-- does not change that and does not claim otherwise; the
-- adapter's authority is the frozen GADT types (a value of
-- type Artifact 'Exported can only be produced through the
-- typed stage chain) plus the frozen-stage agreement check
-- below. Moving the stages into OmegaCompiler so they run
-- under MkArtifact remains outstanding work for the
-- compiler owner; it is NOT done here.
--
-- ARCHITECTURAL BOUNDARY (Ahmad, 2026-12-30 22:04 PST):
-- this adapter connects the Omega compiler stages ONLY.
-- It does NOT pull the panic-mode FSM into the Omega DAG,
-- does NOT build a shared driver or a combined recursion
-- audit merging the FSM into the compiler's acyclicity
-- accounting, and does NOT touch the FSM. The FSM's
-- step/drain indirect recursion -- StateMachine.hs line
-- 181 (drain m = foldl step ... (machineBuffer m): drain
-- invokes step through a fold) and line 201 (inside step:
-- then drain m': step calls drain) -- belongs in the
-- persistent world controller, outside the nonrecursive
-- Omega compiler DAG. The Lisp world can undergo repeated
-- recovery cycles; each individual compiler transaction
-- must still satisfy its acyclic stage contract. Omega
-- determines whether computation is lawful; the Plumbline
-- FSM determines whether the world is stable enough to
-- continue computing. This module enforces that boundary
-- by importing nothing from the FSM and auditing nothing
-- about it: the Omega DAG covers the compiler stages only.
-- File: ~/workspace/ahmads-plumbline-panic-pr6/panic-mode-fsm/StateMachine.hs.
--
-- Base only. No new dependencies.
{-# LANGUAGE DataKinds #-}

module OmegaAdapter
  ( compileOmegaNative
  , frozenCompileOmegaStopsAtS1
  , frozenStagesAgree
  ) where

import NativeCompiler
    ( PipelineResult (..)
    , StageOut (..)
    , buildSealChain
    , compileNative
    , wrapEvidenceChain
    )
import OmegaCompiler
    ( Artifact
    , Phase (..)
    , StageError (..)
    , agentGovernance
    , artifactPayload
    , bddEquivalence
    , compileOmega
    , linearCheck
    , unsafeTestArtifact
    , wormSeal
    )

-- | The runnable pipeline under the canonical interface's
-- type: the same type as frozen compileOmega, backed by
-- runPipeline (the real 12-stage pipeline). The frozen
-- compileOmega is untouched and still stops at S1; this
-- is the adapter entry point, not a replacement of it.
compileOmegaNative :: Artifact 'Raw -> Either StageError (Artifact 'Exported)
compileOmegaNative = compileNative

-- | Assert the frozen pipeline still stops at S1: frozen
-- compileOmega on any Raw input returns Left with a
-- StageUnimplemented error. The frozen state is preserved
-- by this closure; the adapter does not change it.
frozenCompileOmegaStopsAtS1 :: Artifact 'Raw -> Bool
frozenCompileOmegaStopsAtS1 raw =
    case compileOmega raw of
      Left (StageUnimplemented _) -> True
      _ -> False

-- | The pipeline's S7/S9/S10/S11 steps ARE the frozen
-- stage functions: re-run each frozen wired stage on the
-- pipeline's own recorded intermediate payloads and check
-- the outputs are identical to the pipeline's recorded
-- outputs. S9's input is the chain-wrapped Quantum
-- payload, reconstructed here exactly as the pipeline
-- builds it (first 8 seals of the integration chain over
-- the recorded S1-S8 payloads). False on any disagreement
-- or on a failed pipeline.
frozenStagesAgree :: PipelineResult -> Bool
frozenStagesAgree (PipelineFailed _ _ _) = False
frozenStagesAgree (PipelineOk outs _) =
    -- Pattern-match the 12 payloads by position (no (!!):
    -- Liquid cannot prove the index bounds for a list whose
    -- length it only knows is >= 0, and the length guard
    -- does not flow into the where-clause checks).
    case map soPayload outs of
      [p1, p2, p3, p4, p5, p6, p7, p8, p9, p10, p11, _] ->
          s7Agrees && s9Agrees && s10Agrees && s11Agrees
        where
          -- S7: frozen bddEquivalence on the recorded PIRTM
          -- payload equals the recorded BDD payload.
          s7Agrees =
              case bddEquivalence (unsafeTestArtifact p6) of
                Right a -> artifactPayload a == p7
                Left _ -> False
          -- S9: frozen linearCheck on the chain-wrapped
          -- Quantum payload (reconstructed as the pipeline
          -- builds it) equals the recorded Linear payload.
          s9Agrees =
              let chain8 =
                      take 8 (buildSealChain [p1, p2, p3, p4, p5, p6, p7, p8])
                  wrapped = wrapEvidenceChain chain8 p8
               in case linearCheck (unsafeTestArtifact wrapped) of
                    Right a -> artifactPayload a == p9
                    Left _ -> False
          -- S10: frozen wormSeal on the recorded Linear
          -- payload equals the recorded Sealed payload.
          s10Agrees =
              case wormSeal (unsafeTestArtifact p9) of
                Right a -> artifactPayload a == p10
                Left _ -> False
          -- S11: frozen agentGovernance on the recorded
          -- Sealed payload equals the recorded Governed
          -- payload.
          s11Agrees =
              case agentGovernance (unsafeTestArtifact p10) of
                Right a -> artifactPayload a == p11
                Left _ -> False
      _ -> False
