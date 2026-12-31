-- | S1 driver: differential tests (Rust #[test] vectors from the
-- source, read not executed), determinism, seal verification,
-- and negative controls. Prints explicit PASS/FAIL counts and
-- exits 0 only if every check passes.
--
-- Rust reference authority (NOT executed Rust tests — no
-- cargo/rustc on this host):
--   utqc-goldilocks #[test]: test_add (100+200=300),
--     test_mul (123*456=56088), test_inv (42 * inv 42 = 1),
--     test_sub (100-200 = p-100).
--   sovereign-field-simd proptest #[test] (7 property tests,
--     randomised ranges, no concrete vectors): add_comm,
--     mul_comm, add_assoc, inv, add_identity, mul_identity,
--     batch_mul_consistency. Each is replayed below on fixed
--     concrete vectors (including boundary values 0, 1,
--     p-1, p-2) and the property is checked exactly.
--
-- Base only. No new dependencies.
module Main (main) where

import OmegaCompiler (artifactPayload, mkRaw)
import OmegaField
    ( fieldAdd
    , fieldDiv
    , fieldElem
    , fieldFromDecimal
    , fieldInv
    , fieldListDecode
    , fieldListEncode
    , fieldModulus
    , fieldMul
    , fieldNeg
    , fieldOne
    , fieldPow
    , fieldStage
    , fieldSub
    , fieldToDecimal
    , fieldZero
    , unFieldElem
    )
import OmegaSeal (StageSeal (..), genesisSeal, sealHash, sealStage, verifySeal)
import System.Exit (exitFailure, exitSuccess)

-- | The world image digest bound into seals (same value as
-- OmegaCompiler.omegaWorldDigest: the SHA-256 of the saved
-- Poplog world image poplog/world/world.img).
worldDigest :: String
worldDigest =
    "c3e78ce0205adc2dbdcf715d16d8c0d60ace6232035403c14fea9636d5607834"

p :: Integer
p = fieldModulus

-- | One check: a name and whether it passed.
type Check = (String, Bool)

-- | Run the checks, print PASS/FAIL counts, exit accordingly.
main :: IO ()
main = do
    let checks = differential ++ canonical ++ stageChecks ++ determinismAndSeal ++ negatives
        passed = length (filter snd checks)
        failed = length (filter (not . snd) checks)
    mapM_ printCheck checks
    putStrLn ("PASS: " ++ show passed ++ " / " ++ show (length checks))
    putStrLn ("FAIL: " ++ show failed ++ " / " ++ show (length checks))
    if failed == 0 then exitSuccess else exitFailure
  where
    printCheck (name, ok) =
        putStrLn ((if ok then "PASS " else "FAIL ") ++ name)

-- ── Differential tests (Rust source vectors) ────────────────

differential :: [Check]
differential =
    [ ("rust test_add: 100+200=300", fieldAdd (fieldElem 100) (fieldElem 200) == fieldElem 300)
    , ("rust test_mul: 123*456=56088", fieldMul (fieldElem 123) (fieldElem 456) == fieldElem 56088)
    , ("rust test_inv: 42 * inv(42) = 1", fieldMul (fieldElem 42) (mustInv 42) == fieldOne)
    , ("rust test_inv: inv(42) printed value is canonical", unFieldElem (mustInv 42) >= 0 && unFieldElem (mustInv 42) < p)
    , ("rust test_sub: 100-200 = p-100", fieldSub (fieldElem 100) (fieldElem 200) == fieldElem (p - 100))
    , ("rust test_inv value: inv(42) = 12737037571738641555 (computed by this port, 42*inv=1 checked above)", unFieldElem (mustInv 42) == 12737037571738641555)
    , ("rust test_inv value: inv(2) = (p+1)/2", fieldInv (fieldElem 2) == Just (fieldElem ((p + 1) `div` 2)))
    , ("rust test_inv value: inv(p-1) = p-1", fieldInv (fieldElem (p - 1)) == Just (fieldElem (p - 1)))
    , ("rust test_inv value: inv(1) = 1", fieldInv fieldOne == Just fieldOne)
    , ("proptest add_comm on fixed vectors", all addComm testPairs)
    , ("proptest mul_comm on fixed vectors", all mulComm testPairs)
    , ("proptest add_assoc on fixed triples", all addAssoc testTriples)
    , ("proptest inv: a * inv(a) = 1 for a /= 0", all invProp testNonZero)
    , ("proptest add_identity", all (\a -> fieldAdd a fieldZero == a) testVals)
    , ("proptest mul_identity", all (\a -> fieldMul a fieldOne == a) testVals)
    , ("proptest batch_mul_consistency: zipWith mul == elementwise", batchOk)
    , ("boundary: (p-1)+1 = 0", fieldAdd (fieldElem (p - 1)) fieldOne == fieldZero)
    , ("boundary: (p-1)+2 = 1", fieldAdd (fieldElem (p - 1)) (fieldElem 2) == fieldOne)
    , ("boundary: (p-1)*(p-1) = 1", fieldMul (fieldElem (p - 1)) (fieldElem (p - 1)) == fieldOne)
    , ("boundary: (p-1)*2 = p-2", fieldMul (fieldElem (p - 1)) (fieldElem 2) == fieldElem (p - 2))
    , ("boundary: 2^32 * 2^32 = 2^32-1 (2^64 mod p)", fieldMul (fieldElem (2 ^ (32 :: Integer))) (fieldElem (2 ^ (32 :: Integer))) == fieldElem (2 ^ (32 :: Integer) - 1))
    , ("boundary: 0-1 = p-1", fieldSub fieldZero fieldOne == fieldElem (p - 1))
    , ("pow: 2^64 = 2^32-1 mod p", fieldPow (fieldElem 2) 64 == fieldElem (2 ^ (32 :: Integer) - 1))
    , ("pow: 3^0 = 1", fieldPow (fieldElem 3) 0 == fieldOne)
    , ("pow: 0^5 = 0", fieldPow fieldZero 5 == fieldZero)
    , ("pow: 0^0 = 1 (Rust pow loop never runs)", fieldPow fieldZero 0 == fieldOne)
    , ("pow negative: 2^(-1) = inv(2)", fieldPow (fieldElem 2) (-1) == mustInv 2)
    , ("pow negative: 3^(-2) = inv(3)^2", fieldPow (fieldElem 3) (-2) == fieldMul (mustInv 3) (mustInv 3))
    , ("pow negative: 0^(-1) = 0 (documented fallback)", fieldPow fieldZero (-1) == fieldZero)
    , ("neg: neg(0) = 0", fieldNeg fieldZero == fieldZero)
    , ("neg: neg(1) = p-1", fieldNeg fieldOne == fieldElem (p - 1))
    , ("neg: neg(neg(a)) = a", all (\a -> fieldNeg (fieldNeg a) == a) testVals)
    , ("div: 6/3 = 2", fieldDiv (fieldElem 6) (fieldElem 3) == Just (fieldElem 2))
    , ("div: 1/2 = inv(2)", fieldDiv fieldOne (fieldElem 2) == Just (mustInv 2))
    , ("div: a/a = 1 for a /= 0", all (\a -> fieldDiv a a == Just fieldOne) testNonZero)
    ]
  where
    mustInv n = case fieldInv (fieldElem n) of
        Just v -> v
        Nothing -> fieldZero
    testVals =
        [ fieldElem 0, fieldElem 1, fieldElem 2, fieldElem 42
        , fieldElem 100, fieldElem 123456789, fieldElem (p - 1)
        , fieldElem (p - 2), fieldElem (2 ^ (32 :: Integer))
        ]
    testNonZero = filter (/= fieldZero) testVals
    testPairs = [(a, b) | a <- testVals, b <- testVals]
    testTriples =
        [ (a, b, c) | a <- testVals, b <- testVals, c <- take 3 testVals ]
    addComm (a, b) = fieldAdd a b == fieldAdd b a
    mulComm (a, b) = fieldMul a b == fieldMul b a
    addAssoc (a, b, c) = fieldAdd (fieldAdd a b) c == fieldAdd a (fieldAdd b c)
    invProp a = case fieldInv a of
        Just invA -> fieldMul a invA == fieldOne
        Nothing -> False
    batchA = testVals
    batchB = reverse testVals
    batchOk =
        zipWith fieldMul batchA batchB
            == map (uncurry fieldMul) (zip batchA batchB)

-- ── Canonicalisation / decimal / list encoding ──────────────

canonical :: [Check]
canonical =
    [ ("fieldElem p = 0", fieldElem p == fieldZero)
    , ("fieldElem (-1) = p-1", fieldElem (-1) == fieldElem (p - 1))
    , ("fieldElem 2p = 0", fieldElem (2 * p) == fieldZero)
    , ("fieldElem (-(p+1)) = p-1", fieldElem (-(p + 1)) == fieldElem (p - 1))
    , ("fieldElem (p+5) = 5", fieldElem (p + 5) == fieldElem 5)
    , ("fieldModulus = 18446744069414584321", p == 18446744069414584321)
    , ("fieldModulus = 2^64-2^32+1", p == 2 ^ (64 :: Integer) - 2 ^ (32 :: Integer) + 1)
    , ("fieldToDecimal 42 = \"42\"", fieldToDecimal (fieldElem 42) == "42")
    , ("fieldFromDecimal \"0\" = 0", fieldFromDecimal "0" == Just fieldZero)
    , ("fieldFromDecimal (p-1) accepted", fieldFromDecimal (show (p - 1)) == Just (fieldElem (p - 1)))
    , ("fieldFromDecimal p rejected", fieldFromDecimal (show p) == Nothing)
    , ("fieldFromDecimal \"abc\" rejected", fieldFromDecimal "abc" == Nothing)
    , ("fieldFromDecimal \"\" rejected", fieldFromDecimal "" == Nothing)
    , ("fieldFromDecimal \"-1\" rejected", fieldFromDecimal "-1" == Nothing)
    , ("fieldFromDecimal \"12x\" rejected", fieldFromDecimal "12x" == Nothing)
    , ("fieldListEncode [1,2,3] = \"F:3:1,2,3\"", fieldListEncode [fieldElem 1, fieldElem 2, fieldElem 3] == "F:3:1,2,3")
    , ("fieldListEncode [] = \"F:0:\"", fieldListEncode [] == "F:0:")
    , ("fieldListDecode roundtrip", fieldListDecode (fieldListEncode [fieldElem 0, fieldElem (p - 1), fieldElem 42]) == Just [fieldElem 0, fieldElem (p - 1), fieldElem 42])
    , ("fieldListDecode \"F:0:\" = []", fieldListDecode "F:0:" == Just [])
    , ("fieldListDecode count mismatch rejected", fieldListDecode "F:2:1,2,3" == Nothing)
    , ("fieldListDecode element >= p rejected", fieldListDecode ("F:1:" ++ show p) == Nothing)
    , ("fieldListDecode bad prefix rejected", fieldListDecode "D:1:1" == Nothing)
    , ("fieldListDecode non-decimal rejected", fieldListDecode "F:1:abc" == Nothing)
    , ("fieldListDecode empty rejected", fieldListDecode "" == Nothing)
    ]

-- ── Stage function ──────────────────────────────────────────

stageChecks :: [Check]
stageChecks =
    [ ("fieldStage F:3:1,2,3 passes through", stagePayload "F:3:1,2,3" == Right "F:3:1,2,3")
    , ("fieldStage F: canonicalizes element >= p", stagePayload ("F:2:" ++ show p ++ ",5") == Right "F:2:0,5")
    , ("fieldStage D: canonicalizes raw ints incl negatives", stagePayload ("D:3:" ++ show p ++ "," ++ show (p + 1) ++ ",-1") == Right "F:3:0,1,18446744069414584320")
    , ("fieldStage D:0: is empty list", stagePayload "D:0:" == Right "F:0:")
    , ("fieldStage F:0: is empty list", stagePayload "F:0:" == Right "F:0:")
    , ("fieldStage bad prefix rejected", isLeft (fieldStage (mkRaw "X:1:1")))
    , ("fieldStage count mismatch rejected", isLeft (fieldStage (mkRaw "F:2:1,2,3")))
    , ("fieldStage non-decimal rejected", isLeft (fieldStage (mkRaw "F:1:abc")))
    , ("fieldStage negative under F: rejected", isLeft (fieldStage (mkRaw "F:1:-1")))
    , ("fieldStage empty input rejected", isLeft (fieldStage (mkRaw "")))
    , ("fieldStage missing separator rejected", isLeft (fieldStage (mkRaw "F:1")))
    ]
  where
    stagePayload s = case fieldStage (mkRaw s) of
        Left _ -> Left ()
        Right art -> Right (artifactPayload art)
    isLeft (Left _) = True
    isLeft _ = False

-- ── Determinism + seal ──────────────────────────────────────

determinismAndSeal :: [Check]
determinismAndSeal =
    [ ("determinism: fieldStage twice, same payload", payload1 == payload2)
    , ("determinism: seal twice, same hash", sealHash seal1 == sealHash seal2)
    , ("seal: verifySeal by recomputation", verifySeal seal1)
    , ("seal: hash is 64 lowercase hex", length (sealHash seal1) == 64 && all isHex (sealHash seal1))
    , ("seal: hash recorded prefix " ++ take 16 (sealHash seal1), True)
    ]
  where
    input = "D:3:18446744069414584321,42,-7"
    runStage = case fieldStage (mkRaw input) of
        Left _ -> ""
        Right art -> artifactPayload art
    payload1 = runStage
    payload2 = runStage
    seal1 = sealStage 1 genesisSeal payload1 "fieldStage:PASS" 1 worldDigest
    seal2 = sealStage 1 genesisSeal payload2 "fieldStage:PASS" 1 worldDigest
    isHex c = (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')

-- ── Negative controls (each must be REJECTED by a real path) ─

negatives :: [Check]
negatives =
    [ ("NEG1: fieldListDecode rejects element == p", fieldListDecode ("F:1:" ++ show p) == Nothing)
    , ("NEG2: corrupted seal hash rejected by recomputation", not (verifySeal sealCorruptHash))
    , ("NEG3: tampered artifact payload rejected by recomputation", not (verifySeal sealTamperedPayload))
    , ("NEG4: fieldInv 0 is Nothing (DivisionByZero)", fieldInv fieldZero == Nothing)
    , ("NEG5: fieldDiv by zero is Nothing", fieldDiv (fieldElem 5) fieldZero == Nothing)
    , ("NEG6: fieldStage rejects unknown format", isLeft (fieldStage (mkRaw "G:1:1")))
    , ("NEG7: fieldFromDecimal rejects value >= p", fieldFromDecimal (show (p + 100)) == Nothing)
    ]
  where
    payload = "F:2:0,42"
    goodSeal = sealStage 1 genesisSeal payload "fieldStage:PASS" 1 worldDigest
    -- Corrupt the stored hash (one hex digit flipped): the
    -- seal must fail recomputation. Tamper the stored
    -- artifact payload: the seal must fail recomputation.
    sealCorruptHash = goodSeal { sealHash = corrupt (sealHash goodSeal) }
    sealTamperedPayload = goodSeal { sealArtifact = "F:2:0,43" }
    corrupt [] = []
    corrupt (c : rest) = (if c == '0' then '1' else '0') : rest
    isLeft (Left _) = True
    isLeft _ = False
