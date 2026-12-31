-- | PUEIR-003 geometry recovery.
-- Base only. No invented physical definitions.
--
-- Search performed 2026-12-30 over the repository (all .hs, .md,
-- .dex, .svg, .txt, .ua, .lisp, .rkt, excluding vendor/ and
-- dist-newstyle/):
--   b(r)          -- no definition found anywhere
--   Phi(r)        -- no definition found anywhere
--   r0            -- only as an SVG label "r_0" and README caption
--   z(r)          -- only as an SVG label "z(r)"
--   throat        -- "sub-throats" (a code comment in DemonHole.hs,
--                    about recursion, not a throat condition) and
--                    "throat radius r0" in the SVG description
--   embedding     -- "Morris-Thorne embedding diagram" (SVG title),
--                    "Pauli embedding" (Majorana.hs, unrelated)
--   dz/dr, shape function, redshift, embedding equations
--                 -- no equations found anywhere
-- The only geometry in the repo is the SVG diagram
-- docs/svg/wormhole-geometry.svg: two cubic Bezier curves, the
-- labels r, r_0, z(r), and the description "Idealized spatial
-- embedding of a traversable wormhole with throat radius r0 and
-- asymptotic regions", plus the README caption "Morris-Thorne
-- embedding diagram. Labels r, r_0, z(r). Theoretical geometry
-- only." No numerical values, no functions, no conditions.
-- Conclusion: b(r) and Phi(r) remain uninterpreted symbols.
-- Any model that supplies them would be a NEW EXTENSION, not
-- recovered original functionality, and none is supplied here.
module Pueir3.Geometry
  ( GeometrySearchFinding (..)
  , geometrySearchFindings
  , geometryObligationsVerified
  ) where

import Pueir.DemonHole (geometryObligations)
import Pueir.Types (Obligation (..), ObligationStatus (..))

data GeometrySearchFinding = GeometrySearchFinding
  { findingTerm :: String
  , findingResult :: String
  , findingSource :: String
  } deriving (Eq, Show)

geometrySearchFindings :: [GeometrySearchFinding]
geometrySearchFindings =
  [ GeometrySearchFinding "b(r)" "ABSENT: no definition in any source or document" "searched: src/, README.md, docs/, *.dex, *.ua"
  , GeometrySearchFinding "Phi(r)" "ABSENT: no definition in any source or document" "searched: src/, README.md, docs/, *.dex, *.ua"
  , GeometrySearchFinding "r0" "LABEL ONLY: SVG text 'r_0', SVG desc 'throat radius r0'" "docs/svg/wormhole-geometry.svg"
  , GeometrySearchFinding "z(r)" "LABEL ONLY: SVG text 'z(r)', no function" "docs/svg/wormhole-geometry.svg"
  , GeometrySearchFinding "throat conditions" "ABSENT: no b(r0)=r0 condition in source; only the word 'sub-throats' in a recursion comment" "archive/upstream/haskell/AhmadsPlumbline/DemonHole.hs:77"
  , GeometrySearchFinding "embedding equations" "ABSENT: no dz/dr equation in source; only SVG Bezier curves and the title 'Morris-Thorne embedding diagram'" "docs/svg/wormhole-geometry.svg"
  , GeometrySearchFinding "shape function" "ABSENT: no shape function defined" "searched: src/, README.md, docs/"
  , GeometrySearchFinding "redshift function" "ABSENT: no redshift function defined" "searched: src/, README.md, docs/"
  ]

-- | Geometry obligations verified: 0. All six GEO obligations
-- from PUEIR-001 remain Unverified or Blocked.
geometryObligationsVerified :: Int
geometryObligationsVerified = length (filter discharged geometryObligations)
  where
    discharged o = case obligationStatus o of
      ObligationDischarged -> True
      _ -> False
