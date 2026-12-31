-- | PUEIR-003 Liquid Haskell integration.
-- Base only. No verifier is run here, because no working verifier
-- binary exists in the approved toolchain workspace:
--   * Z3 4.8.12 is installed and verified (z3 --version).
--   * liquidhaskell-0.8.10.7.1 library is present in the cabal
--     store; its source is unpacked in sedp-006-execution/liquid/.
--   * liquid-fixpoint-0.8.10.7 source is unpacked there; its
--     build log ends mid-build (no FIXPOINT_BUILD_EXIT).
--   * The only fixpoint binary on disk is a Mach-O (macOS)
--     executable, dated 2021-11-05, which cannot execute on
--     Linux (Exec format error). It is not a working verifier.
--   * No `liquid` executable exists anywhere in the workspace.
-- No new build is started here: the fixpoint build loop belongs
-- to the separately authorized toolchain chat, and PUEIR-003
-- section 4's no-duplicate-build rule is honoured by analogy.
-- What this module does is enumerate the actual verification
-- conditions from the original 185 annotations, so that when a
-- verifier exists, the obligations are already enumerated and
-- connected to the PUEIR obligations. Expression type checking
-- (Pueir.Elab) is NOT refinement verification, and is not
-- counted as such anywhere in this module.
module Pueir3.Liquid
  ( Annotation (..)
  , AnnotationKind (..)
  , enumerateAnnotations
  , annotationKind
  , liquidStatus
  ) where

import Data.List (isPrefixOf)

data AnnotationKind
  = LiquidOption
  | RefinementType
  | Predicate
  | FunctionSpec
  | Measure
  | OtherAnnotation
  deriving (Eq, Show)

data Annotation = Annotation
  { annFile :: FilePath
  , annLine :: Int
  , annKind :: AnnotationKind
  , annText :: String
  } deriving (Eq, Show)

-- | Classify one {-@ ... @-} line by its content.
annotationKind :: String -> AnnotationKind
annotationKind t
  | "LIQUID" `isPrefixOf` dropWhile (== ' ') t = LiquidOption
  | "predicate" `isPrefixOf` dropWhile (== ' ') t = Predicate
  | "measure" `isPrefixOf` dropWhile (== ' ') t = Measure
  | "type " `isPrefixOf` dropWhile (== ' ') t = RefinementType
  | "::" `elem` words t = FunctionSpec
  | otherwise = OtherAnnotation

-- | Enumerate every {-@ annotation in a file's lines.
enumerateAnnotations :: FilePath -> [String] -> [Annotation]
enumerateAnnotations file ls =
  [ Annotation file n (annotationKind (dropMarker line)) (take 120 (dropWhile (== ' ') (dropMarker line)))
  | (n, line) <- zip [1 ..] ls
  , "{-@" `isPrefixOf` dropWhile (== ' ') line
  ]
  where
    dropMarker line =
      let t = dropWhile (== ' ') line
       in drop 3 t

liquidStatus :: String
liquidStatus =
  "LIQUID_BLOCKED: no working verifier binary; fixpoint binary on disk is Mach-O (macOS), cannot execute on Linux; fixpoint build log incomplete; Z3 4.8.12 present; liquidhaskell library present in cabal store"
