-- | PUEIR-001 shared typed representation.
-- Base only. This module defines data only; validation and evaluation
-- live in Pueir.Elab, Pueir.Circuit and Pueir.DemonHole.
-- Gate / circuit types mirror src/Quipper/Gates.hs and
-- src/Quipper/Circuit.hs (20 gate types, codes 0..19) and the Go
-- Turing.go GateType iota order. They do NOT import Quipper.
module Pueir.Types
  ( Ty (..)
  , TExpr (..)
  , GateType (..)
  , gateTypeCode
  , fromGateTypeCode
  , Gate (..)
  , Wire (..)
  , Circuit (..)
  , Manifest (..)
  , Trace (..)
  , TuringError (..)
  , turingErrorCode
  , GeomExpr (..)
  , Obligation (..)
  , ObligationStatus (..)
  , Env
  ) where

import Data.Word (Word16, Word32)

-- ---------------------------------------------------------------------------
-- Types
-- ---------------------------------------------------------------------------

data Ty
  = TyInt
  | TyRat
  | TyBool
  | TyString
  | TySymbol
  | TyVec Ty
  | TyMat Int Int -- rows, cols (exact rational entries)
  | TyTens [Int] -- shape
  | TyFun Ty Ty
  | TyCircuit
  | TyGeometry
  | TyRefinement
  | TyTrace
  | TyManifest
  | TyUnit
  deriving (Eq, Show)

-- ---------------------------------------------------------------------------
-- Typed expressions
-- ---------------------------------------------------------------------------

data TExpr
  = TInt Integer
  | TRat Rational
  | TBool Bool
  | TStr String
  | TSym String
  | TVec [TExpr]
  | TMat [[TExpr]] -- rows of exact rational expressions
  | TTens [Int] [TExpr]
  | TLam String Ty TExpr
  | TApp TExpr TExpr
  | TLet String TExpr TExpr
  | TIf TExpr TExpr TExpr
  | TCompose TExpr TExpr
  | TIdentity Int
  | TContract TExpr TExpr
  | TCircuit Circuit
  | TGeometry GeomExpr
  | TRefinement Obligation
  | TRec String TExpr -- recursion: (rec f body), body may refer to f
  | TTrace [String]
  | TManifest Manifest
  | TUnit
  deriving (Eq, Show)

type Env = [(String, (Ty, TExpr))]

-- ---------------------------------------------------------------------------
-- Gates and circuits (mirroring Quipper.Gates / Quipper.Circuit)
-- ---------------------------------------------------------------------------

-- | Gate types in the exact order of Gates.hs and Turing.go.
-- S and SGate, T and TGate are distinct constructors in the source;
-- their duplication is preserved, not repaired here.
data GateType
  = Hadamard
  | PauliX
  | PauliY
  | PauliZ
  | S
  | T
  | SGate
  | TGate
  | Rx
  | Ry
  | Rz
  | CNOT
  | CZ
  | SWAP
  | Toffoli
  | Measure
  | ControlledU
  | ControlledRz
  | QFT
  | QFTInverse
  deriving (Eq, Show, Enum, Bounded)

gateTypeCode :: GateType -> Word16
gateTypeCode = fromIntegral . fromEnum

fromGateTypeCode :: Word16 -> Maybe GateType
fromGateTypeCode n
  | n <= fromIntegral (fromEnum (maxBound :: GateType)) = Just (toEnum (fromIntegral n))
  | otherwise = Nothing

-- | A typed gate. `gateInverse` is a PUEIR-only flag: True means the
-- gate is the inverse required by reverse_geometry (e.g. T-dagger).
-- No Go GateType code exists for an inverse gate; Go serialization
-- rejects gateInverse == True. It is never silently mapped to T.
data Gate = Gate
  { gateId :: Word32
  , gateType :: GateType
  , controlQubits :: [Word32]
  , targetQubits :: [Word32]
  , parameter :: Maybe Rational -- exact angle; Double only at Go boundary
  , gateInverse :: Bool
  } deriving (Eq, Show)

-- | Wire declaration. The Go format also carries a name and its
-- SHA-256; the name is derived by convention (q<i> / c<i>, see
-- Turing.go NewQubit / NewClassicalBit) and is not stored here.
data Wire = Wire
  { wireId :: Word32
  , wireType :: Word16 -- 0 qubit, 1 classical, 2 mixed
  , bitWidth :: Word16
  , isInput :: Bool
  , isOutput :: Bool
  } deriving (Eq, Show)

data Circuit = Circuit
  { circuitId :: Word32
  , gates :: [Gate]
  , wires :: [Wire]
  } deriving (Eq, Show)

data Manifest = Manifest
  { manifestId :: Word32
  , jobId :: Word32
  , manifestCircuitId :: Word32
  , instructionCount :: Word32
  , maxRetries :: Word16
  } deriving (Eq, Show)

data Trace = Trace
  { traceId :: Word32
  , traceCircuitId :: Word32
  , totalShots :: Word32
  , successCount :: Word32
  } deriving (Eq, Show)

-- | Error codes matching Turing.hs / Turing.go, in the same order.
data TuringError
  = ErrNone
  | ErrInvalidMagic
  | ErrUnsupportedVersion
  | ErrChecksumMismatch
  | ErrGateCountMismatch
  | ErrWireCountMismatch
  | ErrEmptyCircuit
  | ErrInvalidGate
  | ErrDuplicateWire
  | ErrQubitCountMismatch
  deriving (Eq, Show, Enum, Bounded)

turingErrorCode :: TuringError -> Word16
turingErrorCode = fromIntegral . fromEnum

-- ---------------------------------------------------------------------------
-- Geometry (symbolic only; see Pueir.DemonHole)
-- ---------------------------------------------------------------------------

-- | Symbolic Morris-Thorne geometry. b(r) and Phi(r) are uninterpreted
-- symbols: the repository defines no shape or redshift function, so
-- none is chosen here. A required model that is absent is an
-- obligation, not a silently supplied function.
data GeomExpr
  = GVar String
  | GConst Rational
  | GFunc String [GeomExpr] -- uninterpreted function application, e.g. b(r)
  | GAdd GeomExpr GeomExpr
  | GSub GeomExpr GeomExpr
  | GMul GeomExpr GeomExpr
  | GDiv GeomExpr GeomExpr
  | GSqrt GeomExpr
  | GMorrisThorne
      { throatRadius :: GeomExpr -- r0
      , shapeFunc :: GeomExpr -- b(r), uninterpreted
      , redshiftFunc :: GeomExpr -- Phi(r), uninterpreted
      , dzdrBranch :: Int -- +1 or -1, explicit branch selection
      }
  deriving (Eq, Show)

-- ---------------------------------------------------------------------------
-- Refinement obligations
-- ---------------------------------------------------------------------------

data ObligationStatus
  = ObligationUnverified -- recorded, Liquid not run
  | ObligationDischarged -- only by an actual Liquid run (none here)
  | ObligationBlocked String
  deriving (Eq, Show)

data Obligation = Obligation
  { obligationId :: String
  , obligationSource :: String
  , obligationPredicate :: String
  , obligationStatus :: ObligationStatus
  } deriving (Eq, Show)
