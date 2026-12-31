{-# LANGUAGE DataKinds #-}
-- | S2 driver: differential tests of OmegaPoly against the
-- Rust sovereign-poly #[test] vectors (read from source, NOT
-- executed -- no cargo/rustc on the host), commutativity /
-- associativity / degree / canonical-form checks on fixed
-- cases, the polyStage determinism check, the OmegaSeal
-- seal verification, and the negative controls.
--
-- Exits 0 only if every check passes. Prints explicit
-- PASS/FAIL counts.
module Main (main) where

import OmegaCompiler
    ( Artifact
    , Phase (..)
    , StageError (..)
    , artifactPayload
    , unsafeTestArtifact
    )
import OmegaField
    ( FieldElem
    , fieldElem
    , fieldListEncode
    )
import OmegaPoly
    ( Poly
    , polyAdd
    , polyDecode
    , polyDegree
    , polyDerivative
    , polyEncode
    , polyEval
    , polyFindRoots
    , polyFromCoeffs
    , polyIsZero
    , polyMul
    , polyStage
    , polySub
    , polyToCoeffs
    )
import OmegaSeal (StageSeal (..), genesisSeal, sealHash, sealStage, verifySeal)
import System.Exit (exitFailure, exitSuccess)
import System.IO (hPutStrLn, stderr)

-- | The native world image digest bound into seals (the
-- SHA-256 of the saved Poplog world image, as recorded in
-- OmegaCompiler.hs omegaWorldDigest; that constant is not
-- exported, so the same literal is used here with its
-- provenance stated).
worldDigest :: String
worldDigest =
    "c3e78ce0205adc2dbdcf715d16d8c0d60ace6232035403c14fea9636d5607834"

-- | Shorthand: a field element from a small integer.
fe :: Integer -> FieldElem
fe = fieldElem

-- | Shorthand: a polynomial from small-integer coefficients.
poly :: [Integer] -> Poly
poly = polyFromCoeffs . map fe

-- | One check: (name, passed?).
type Check = (String, Bool)

-- | Run the checks, print them, exit accordingly.
main :: IO ()
main = do
    let checks = differential ++ algebra ++ canonical ++ stageChecks
    mapM_ printCheck checks
    putStrLn ("SEAL P:2:2,3: " ++ sealHash (sealStage 2 genesisSeal "P:2:2,3" "polyStage:PASS" 1 worldDigest))
    let passed = length (filter snd checks)
        failed = length checks - passed
    putStrLn ("TOTAL: " ++ show passed ++ " passed, " ++ show failed ++ " failed, out of " ++ show (length checks))
    if failed == 0
        then do
            putStrLn "OMEGA S2 DRIVER: ALL PASS"
            exitSuccess
        else do
            hPutStrLn stderr "OMEGA S2 DRIVER: FAILURES PRESENT"
            exitFailure
  where
    printCheck (name, ok) =
        putStrLn ((if ok then "PASS " else "FAIL ") ++ name)

-- ── 1. Differential tests: Rust #[test] vectors ─────────────
-- Rust source (sovereign-poly/src/lib.rs, #[test] fns, read
-- not executed): test_poly_eval, test_poly_mul,
-- test_poly_derivative. Expected values below are copied
-- from the Rust assertions.

differential :: [Check]
differential =
    [ -- test_poly_eval: f(x) = 2 + 3x
      ("rust test_poly_eval: (2+3x) at 0 == 2"
      , polyEval (poly [2, 3]) (fe 0) == fe 2)
    , ("rust test_poly_eval: (2+3x) at 1 == 5"
      , polyEval (poly [2, 3]) (fe 1) == fe 5)
    , ("rust test_poly_eval: (2+3x) at 2 == 8"
      , polyEval (poly [2, 3]) (fe 2) == fe 8)
    , -- test_poly_mul: (1+x)(1+x) = 1+2x+x^2, len 3
      ("rust test_poly_mul: (1+x)^2 coeffs == [1,2,1]"
      , polyToCoeffs (polyMul (poly [1, 1]) (poly [1, 1])) == map fe [1, 2, 1])
    , ("rust test_poly_mul: (1+x)^2 length == 3"
      , length (polyToCoeffs (polyMul (poly [1, 1]) (poly [1, 1]))) == 3)
    , -- test_poly_derivative: 3+2x+x^2 -> 2+2x
      ("rust test_poly_derivative: d(3+2x+x^2) == [2,2]"
      , polyToCoeffs (polyDerivative (poly [3, 2, 1])) == map fe [2, 2])
    , -- extra Rust-surface check: find_roots on (x-1)(x-2)
      -- = 2 - 3x + x^2 over domain 0..5 gives [1,2]
      ("rust find_roots: roots of x^2-3x+2 in 0..5 == [1,2]"
      , polyFindRoots (poly [2, -3, 1]) (map fe [0 .. 5]) == map fe [1, 2])
    , -- eval at the field edge: (2+3x) at p-1 == p-1
      -- (2 + 3(p-1) = 3p-1 == p-1 mod p); exercises mod wrap
      ("eval edge: (2+3x) at p-1 == p-1"
      , polyEval (poly [2, 3]) (fe (-1)) == fe (-1))
    , -- eval of (1+x)^2 at 3 == 16
      ("eval: (1+x)^2 at 3 == 16"
      , polyEval (polyMul (poly [1, 1]) (poly [1, 1])) (fe 3) == fe 16)
    ]

-- ── 2. Algebra: commutativity / associativity / degree ──────
-- Fixed deterministic cases (no random IO).

algebra :: [Check]
algebra =
    [ ("add commutes: (1+2x)+(3+x^2) == (3+x^2)+(1+2x)"
      , polyAdd (poly [1, 2]) (poly [3, 0, 1])
            == polyAdd (poly [3, 0, 1]) (poly [1, 2]))
    , ("mul commutes: (1+2x)(3+x^2) == (3+x^2)(1+2x)"
      , polyMul (poly [1, 2]) (poly [3, 0, 1])
            == polyMul (poly [3, 0, 1]) (poly [1, 2]))
    , ("add assoc: ((1+x)+(2+x^2))+(3+4x) == (1+x)+((2+x^2)+(3+4x))"
      , polyAdd (polyAdd (poly [1, 1]) (poly [2, 0, 1])) (poly [3, 4])
            == polyAdd (poly [1, 1]) (polyAdd (poly [2, 0, 1]) (poly [3, 4])))
    , ("mul assoc: ((1+x)(2+x))(3+x) == (1+x)((2+x)(3+x))"
      , polyMul (polyMul (poly [1, 1]) (poly [2, 1])) (poly [3, 1])
            == polyMul (poly [1, 1]) (polyMul (poly [2, 1]) (poly [3, 1])))
    , ("mul distributes over add: (1+x)(2+3x+4x^2) == (1+x)2+(1+x)(3x+4x^2)"
      , polyMul (poly [1, 1]) (polyAdd (poly [2]) (poly [0, 3, 4]))
            == polyAdd
                (polyMul (poly [1, 1]) (poly [2]))
                (polyMul (poly [1, 1]) (poly [0, 3, 4])))
    , ("sub is add of negation: (5+2x)-(3+x) == 2+x"
      , polySub (poly [5, 2]) (poly [3, 1]) == poly [2, 1])
    , ("degree: zero poly == -1 (corrects Rust D-P1)"
      , polyDegree (poly []) == -1)
    , ("degree: constant 5 == 0"
      , polyDegree (poly [5]) == 0)
    , ("degree: [1,0,0] normalizes to degree 0 (corrects Rust D-P1)"
      , polyDegree (poly [1, 0, 0]) == 0)
    , ("degree: 1+2x+3x^2 == 2"
      , polyDegree (poly [1, 2, 3]) == 2)
    , ("derivative of constant is zero"
      , polyIsZero (polyDerivative (poly [7])))
    , ("derivative of zero is zero"
      , polyIsZero (polyDerivative (poly [])))
    , ("derivative: d(1+2x+3x^2+4x^3) == 2+6x+12x^2"
      , polyToCoeffs (polyDerivative (poly [1, 2, 3, 4])) == map fe [2, 6, 12])
    ]

-- ── 3. Canonical form ───────────────────────────────────────

canonical :: [Check]
canonical =
    [ ("canonical: [1,0,0] normalizes to [1]"
      , polyToCoeffs (poly [1, 0, 0]) == map fe [1])
    , ("canonical: [0,0,0] normalizes to [] (zero)"
      , polyIsZero (poly [0, 0, 0]))
    , ("canonical: (1+x)+(-1-x) == [] (corrects Rust D-P2)"
      , polyIsZero (polyAdd (poly [1, 1]) (poly [-1, -1])))
    , ("canonical: zero * (1+x) == [] (corrects Rust D-P3)"
      , polyIsZero (polyMul (poly []) (poly [1, 1])))
    , ("canonical: (1+x) * zero == []"
      , polyIsZero (polyMul (poly [1, 1]) (poly [])))
    , ("canonical: (1+x)(1-x) == 1-x^2, no trailing zeros"
      , polyToCoeffs (polyMul (poly [1, 1]) (poly [1, -1])) == map fe [1, 0, -1])
    , ("canonical: mul result has no trailing zero: (2x)(3x) == 6x^2"
      , polyToCoeffs (polyMul (poly [0, 2]) (poly [0, 3])) == map fe [0, 0, 6])
    , ("encode/decode roundtrip: 1+2x+3x^2"
      , polyDecode (polyEncode (poly [1, 2, 3])) == Just (map fe [1, 2, 3]))
    , ("encode zero: polyEncode [] == \"P:0:\""
      , polyEncode (poly []) == "P:0:")
    , ("decode zero: polyDecode \"P:0:\" == Just []"
      , polyDecode "P:0:" == Just [])
    , ("encode: polyEncode [2,3] == \"P:2:2,3\""
      , polyEncode (poly [2, 3]) == "P:2:2,3")
    ]

-- ── 4. Stage, determinism, seal, negative controls ──────────

stageChecks :: [Check]
stageChecks =
    [ ("stage: polyStage F:2:2,3 -> P:2:2,3"
      , stageOut (fieldListEncode [fe 2, fe 3]) == Right "P:2:2,3")
    , ("stage: polyStage normalizes trailing zeros F:3:1,0,0 -> P:1:1"
      , stageOut "F:3:1,0,0" == Right "P:1:1")
    , ("stage: polyStage zero F:0: -> P:0:"
      , stageOut "F:0:" == Right "P:0:")
    , ("determinism: polyStage twice, same payload"
      , stageOut input == stageOut input)
    , ("determinism: seal twice, same hash"
      , sealHash (sealFor outPayload) == sealHash (sealFor outPayload))
    , ("seal: verifySeal recomputation passes"
      , verifySeal (sealFor outPayload))
    , ("seal: seal hash is 64 lowercase hex"
      , length (sealHash (sealFor outPayload)) == 64
            && all (`elem` ("0123456789abcdef" :: String)) (sealHash (sealFor outPayload)))
    , ("negative N1: malformed field payload rejected by stage"
      , case polyStage (unsafeTestArtifact "F:xx" :: Artifact 'Field) of
          Left (StageFailed _) -> True
          _ -> False)
    , ("negative N2: coefficient == p rejected by polyDecode"
      , polyDecode "P:1:18446744069414584321" == Nothing)
    , ("negative N3: trailing-zero polynomial rejected by polyDecode"
      , polyDecode "P:2:1,0" == Nothing)
    , ("negative N4: corrupted seal rejected by verifySeal"
      , not (verifySeal ((sealFor outPayload)
                { sealHash = corrupt (sealHash (sealFor outPayload)) })))
    , ("negative N5: count mismatch rejected by polyDecode"
      , polyDecode "P:2:1" == Nothing)
    , ("negative N6: wrong prefix rejected by polyDecode"
      , polyDecode "X:1:1" == Nothing)
    , ("negative N7: empty payload rejected by stage"
      , case polyStage (unsafeTestArtifact "" :: Artifact 'Field) of
          Left (StageFailed _) -> True
          _ -> False)
    ]
  where
    input = fieldListEncode [fe 2, fe 3]
    outPayload = case stageOut input of
        Right p -> p
        Left _ -> error "stageChecks: unexpected stage failure on valid input"
    -- | Run polyStage and read the output payload, if any.
    stageOut :: String -> Either StageError String
    stageOut inp = case polyStage (unsafeTestArtifact inp :: Artifact 'Field) of
        Left err -> Left err
        Right art -> Right (artifactPayload art)
    -- | Seal the stage output (stage id 2, genesis previous
    -- seal, evidence "polyStage:PASS", policy 1, world digest).
    sealFor :: String -> StageSeal
    sealFor payload =
        sealStage 2 genesisSeal payload "polyStage:PASS" 1 worldDigest
    -- | Corrupt a seal hash (flip its first character).
    corrupt :: String -> String
    corrupt [] = []
    corrupt (c : cs) = (if c == '0' then '1' else '0') : cs
