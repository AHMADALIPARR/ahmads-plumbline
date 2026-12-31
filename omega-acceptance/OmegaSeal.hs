-- | WORM seal binding for the Omega compiler DAG.
--
-- For each stage, the sealed record is
--   h_i = SHA256(encode(i, h_{i-1}, A_i, E_i, C_i, W_i))
-- where
--   i      = stage identity (1..12)
--   h_{i-1}= previous seal (genesis seal for the first stage)
--   A_i    = typed artifact (canonical payload bytes)
--   E_i    = verification evidence (a description string)
--   C_i    = constitutional policy version (an Int)
--   W_i    = native world image digest (a 64-hex SHA-256)
--
-- Encoding is canonical and LENGTH-PREFIXED: each field is
-- encoded as <decimal length>:<bytes>. This is the framing
-- established by the ERRANT-GGML WORM fix; whitespace
-- splitting is NOT used (a payload may contain spaces or
-- separator characters). All seal fields are ASCII, so
-- character count equals byte count.
--
-- Wall-clock timestamps are OUTSIDE deterministic seal
-- inputs. No timestamp is hashed. (A timestamp may be kept
-- as record metadata, but it is never part of the seal
-- input, so a seal is reproducible from its inputs alone.)
--
-- Limitation, stated openly: a hash alone cannot restore
-- the world. The world image digest W_i binds the seal to a
-- specific saved image, but the image itself must be
-- retained (or recoverable through a verified reconstruction
-- chain) for a restore to be possible. This module binds the
-- digest; it does not store or reconstruct the image.
--
-- Base only. Reuses the native SEDP-002 SHA-256
-- (Sha256.sha256Hex). No new dependencies.
module OmegaSeal
  ( StageSeal (..)
  , genesisSeal
  , encodeField
  , encodeRecord
  , sealStage
  , verifySeal
  , verifyChain
  ) where

import Data.Char (ord)
import Sha256 (sha256Hex)

-- | A sealed stage record. The hash is the SHA-256 of the
-- canonical length-prefixed encoding of the six fields.
data StageSeal = StageSeal
    { sealStageId :: Int
    , sealPrev :: String
    , sealArtifact :: String
    , sealEvidence :: String
    , sealPolicy :: Int
    , sealWorld :: String
    , sealHash :: String
    } deriving (Show, Eq)

-- | The genesis previous-seal: the SHA-256 of the empty
-- encoding. The first sealed stage chains from this value,
-- so a chain is well-defined even with no prior stage.
genesisSeal :: String
genesisSeal = sha256Hex []

-- | Encode one field as <decimal length>:<bytes>.
-- The field must be ASCII (all seal fields are).
encodeField :: String -> String
encodeField field = show (length field) ++ ":" ++ field

-- | Canonical length-prefixed encoding of the six seal
-- fields, in the fixed order (i, h_{i-1}, A_i, E_i, C_i, W_i).
encodeRecord
    :: Int    -- ^ stage identity i (1..12)
    -> String -- ^ previous seal h_{i-1} (64 hex)
    -> String -- ^ typed artifact A_i (canonical bytes)
    -> String -- ^ verification evidence E_i
    -> Int    -- ^ constitutional policy version C_i
    -> String -- ^ native world image digest W_i (64 hex)
    -> String
encodeRecord stageId prevSeal artifact evidence policy worldDigest =
    concat
        [ encodeField (show stageId)
        , encodeField prevSeal
        , encodeField artifact
        , encodeField evidence
        , encodeField (show policy)
        , encodeField worldDigest
        ]

-- | Seal one stage: h_i = SHA256(encode(i, h_{i-1}, A_i, E_i,
-- C_i, W_i)). Returns the full sealed record.
sealStage
    :: Int    -- ^ stage identity i (1..12)
    -> String -- ^ previous seal h_{i-1} (64 hex)
    -> String -- ^ typed artifact A_i (canonical bytes)
    -> String -- ^ verification evidence E_i
    -> Int    -- ^ constitutional policy version C_i
    -> String -- ^ native world image digest W_i (64 hex)
    -> StageSeal
sealStage stageId prevSeal artifact evidence policy worldDigest =
    StageSeal
        { sealStageId = stageId
        , sealPrev = prevSeal
        , sealArtifact = artifact
        , sealEvidence = evidence
        , sealPolicy = policy
        , sealWorld = worldDigest
        , sealHash =
            sha256Hex
                (map ord
                    (encodeRecord
                        stageId
                        prevSeal
                        artifact
                        evidence
                        policy
                        worldDigest))
        }

-- | Verify one sealed record by recomputation: the stored
-- hash must equal SHA256 of the canonical encoding of the
-- stored fields. A modified artifact, a corrupted seal, or
-- a tampered field is rejected (the recomputed hash differs).
verifySeal :: StageSeal -> Bool
verifySeal seal =
    sealHash seal
        == sha256Hex
            (map ord
                (encodeRecord
                    (sealStageId seal)
                    (sealPrev seal)
                    (sealArtifact seal)
                    (sealEvidence seal)
                    (sealPolicy seal)
                    (sealWorld seal)))

-- | Verify a whole chain: every seal must verify by
-- recomputation, every seal's previous hash must equal the
-- previous seal's hash (the chain links), and stage ids
-- must increase by exactly one between consecutive seals.
-- An empty chain verifies (vacuously). Implemented with
-- library combinators (map/zipWith/and/drop); this module
-- defines no recursive function.
verifyChain :: [StageSeal] -> Bool
verifyChain chain =
    and (map verifySeal chain)
        && and (zipWith links chain (drop 1 chain))
  where
    links prev cur =
        sealPrev cur == sealHash prev
            && sealStageId cur == sealStageId prev + 1
