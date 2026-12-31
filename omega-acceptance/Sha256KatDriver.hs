-- | SHA-256 known-answer tests (KAT) for the native SEDP-002
-- implementation.
--
-- Computes SHA-256 of the NIST/FIPS 180-4 standard vectors
-- using the native Sha256.sha256Hex and compares to the
-- published digests. Exit 0 only if ALL vectors match.
--
-- Vectors (FIPS 180-4 / NIST):
--   "" (empty) -> e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855
--   "abc"      -> ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
--   "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq" (56 bytes)
--              -> 248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1
--   1,000,000 x 'a' (generated here, not stored)
--              -> cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0
--
-- A mismatch means the native SHA-256 is wrong and the
-- Omega seals are not trustworthy; it must be reported
-- plainly, with the computed vs expected digest.
--
-- Base only. No new dependencies.
module Main where

import Data.Char (ord)
import Sha256 (sha256Hex)
import System.Exit (exitFailure, exitSuccess)

-- | One known-answer test: name, input bytes, expected digest.
data Kat = Kat String [Int] String

-- | Run one KAT, printing the computed vs expected digest.
-- Returns True only on an exact match.
runKat :: Kat -> IO Bool
runKat (Kat name input expected) = do
    let computed = sha256Hex input
        ok = computed == expected
    putStrLn ("  " ++ (if ok then "PASS  " else "FAIL  ") ++ name)
    putStrLn ("        computed: " ++ computed)
    putStrLn ("        expected: " ++ expected)
    return ok

main :: IO ()
main = do
    putStrLn "SHA-256 KNOWN-ANSWER TESTS (native SEDP-002 Sha256)"
    results <- sequence
        [ runKat (Kat "empty string"
            []
            "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
        , runKat (Kat "\"abc\""
            (map ord "abc")
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        , runKat (Kat "56-byte NIST vector"
            (map ord "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq")
            "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1")
        , runKat (Kat "1,000,000 x 'a' (generated)"
            (replicate 1000000 (ord 'a'))
            "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0")
        ]
    let passed = length (filter id results)
        total = length results
    putStrLn ("SHA256_KAT: " ++ show passed ++ "/" ++ show total ++ " matched")
    if passed == total
        then do
            putStrLn "SHA256_KAT: ALL PASS"
            exitSuccess
        else do
            putStrLn "SHA256_KAT: FAILURES PRESENT (native SHA-256 is wrong; seals not trustworthy)"
            exitFailure
