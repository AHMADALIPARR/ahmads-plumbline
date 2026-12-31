-- | PUEIR-001 native backend registry (section 5).
-- Every adapter declares its input/output types, native source,
-- entrypoint, supported/unsupported operators, compiler identity
-- and execution evidence. An unavailable backend returns BLOCKED.
-- No Haskell approximation is reported as native execution.
module Pueir.Backend
  ( BackendStatus (..)
  , BackendAdapter (..)
  , backendRegistry
  ) where

data BackendStatus
  = BackendAvailable String -- evidence
  | BackendBlocked String -- reason
  deriving (Eq, Show)

data BackendAdapter = BackendAdapter
  { backendName :: String
  , inputExpressionType :: String
  , outputExpressionType :: String
  , nativeSourcePath :: String
  , nativeEntrypoint :: String
  , supportedOperators :: [String]
  , unsupportedOperators :: [String]
  , compilerIdentity :: String
  , executionEvidence :: String
  , backendStatus :: BackendStatus
  } deriving (Eq, Show)

-- | Registry, from primary source evidence (SEDP-006 execution
-- record, 2026-12-30; PUEIR-009 consolidation). Dex compiler NOT
-- found; Liquid verifier IS available (0.8.10.7.1, fixpoint
-- 0.8.10.7, Z3 4.8.12) and has discharged 2 obligations
-- (REF-014 WorkBudget, REF-015 GameOfLifeBinder, both LIQUID:
-- SAFE); REF-013 (CNOTTheorem) is Blocked. Go present (go1.22.2)
-- but Turing.go line 1 is a bare "/" so the original does not
-- compile -- the isolated header-fixed copy is the Go authority
-- here, recorded as such.
backendRegistry :: [BackendAdapter]
backendRegistry =
  [ BackendAdapter
      { backendName = "Dex"
      , inputExpressionType = "PUEIR array expression (compose/identity/tensor/outer/scan/bell/ghz/cnot/cellular-automaton/rule-30/rule-90/game-of-life/l-system)"
      , outputExpressionType = "Dex array result"
      , nativeSourcePath = "array/dex/original/*.dex"
      , nativeEntrypoint = "dex compiler (not found)"
      , supportedOperators =
          [ "compose"
          , "identity"
          , "tensor"
          , "outer-product"
          , "scan"
          , "bell-state"
          , "ghz-state"
          , "cnot"
          , "cellular-automaton"
          , "rule-30"
          , "rule-90"
          , "game-of-life"
          , "l-system"
          ]
      , unsupportedOperators =
          [ "game-of-life (Dex mooreStep/lifeStep are identity placeholders in source)"
          , "rule-30 amplitude table (rule30Amp gets 8/16 neighbourhoods wrong in source)"
          , "qcaStep norm preservation (source does not preserve L2 norm)"
          ]
      , compilerIdentity = "Dex compiler: NOT FOUND (SEDP-006: Stack binary gone, LLVM 12 not installable on Ubuntu 24.04)"
      , executionEvidence = "none"
      , backendStatus = BackendBlocked "Dex compiler not found; 0 Dex modules executed (SEDP-006)"
      }
  , BackendAdapter
      { backendName = "Go Turing"
      , inputExpressionType = "PUEIR typed circuit"
      , outputExpressionType = "Go Turing binary frame"
      , nativeSourcePath = "archive/upstream/quipper/Turing.go"
      , nativeEntrypoint = "QuipperGate/QuipperCircuit MarshalBinary/UnmarshalBinary"
      , supportedOperators = ["gate records", "wire declarations", "circuit manifests", "instruction records", "SHA-256/CRC32/FNV checksums", "error-code enumeration", "trace validation"]
      , unsupportedOperators = ["inverse gates (T-dagger has no Go GateType code)", "controlled_phase (no Go GateType code; SYK TFD uses it)"]
      , compilerIdentity = "go1.22.2 linux/amd64; original Turing.go fails go build at 1:1 (bare '/' header line); header-fixed copy in isolated workspace is byte-identical below line 1"
      , executionEvidence = "pueir-001/go/verify.go (isolated copy)"
      , backendStatus = BackendAvailable "Go cross-check via isolated header-fixed copy; see go/verify.go output"
      }
  , BackendAdapter
      { backendName = "Liquid Haskell"
      , inputExpressionType = "PUEIR refinement obligation"
      , outputExpressionType = "Liquid verification result"
      , nativeSourcePath = "verify/refinement/Liquid/*.hs (185 refinement annotations)"
      , nativeEntrypoint = "liquid verifier (0.8.10.7.1, fixpoint 0.8.10.7, Z3 4.8.12)"
      , supportedOperators = ["refinement obligations (REF-014 WorkBudget, REF-015 GameOfLifeBinder discharged)"]
      , unsupportedOperators = ["CNOTTheorem (REF-013, calcDeg unbound)", "exact algebra formal discharge (reflection cannot lift data-type deconstruction)"]
      , compilerIdentity = "liquid 0.8.10.7.1 / fixpoint 0.8.10.7 / Z3 4.8.12 (PUEIR-009)"
      , executionEvidence = "LIQUID: SAFE (GameOfLifeBinder, WorkBudget); LIQUID: ERROR (CNOTTheorem, preserved)"
      , backendStatus = BackendAvailable "Liquid verifier available; 2 obligations discharged (REF-014, REF-015)"
      }
  , BackendAdapter
      { backendName = "Haskell reference (PUEIR kernel)"
      , inputExpressionType = "PUEIR typed expression"
      , outputExpressionType = "PUEIR typed expression / circuit"
      , nativeSourcePath = "pueir-001/src/Pueir/*.hs"
      , nativeEntrypoint = "Pueir.Main harness"
      , supportedOperators = ["parser/printer round trips", "exact rational arithmetic", "matrix compose/tensor", "DemonHole circuit construction", "Go framing encode/decode", "OpenQASM emission (supported gates only)"]
      , unsupportedOperators = ["native Dex execution", "native quantum execution", "Liquid verification"]
      , compilerIdentity = "GHC 8.10.7, base only"
      , executionEvidence = "pueir-001/output/report.txt"
      , backendStatus = BackendAvailable "Haskell reference evaluation only; explicitly not native Dex or quantum execution"
      }
  ]
