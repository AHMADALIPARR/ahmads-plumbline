-- | SHA-256 (FIPS 180-4), implemented from scratch using GHC and base
-- only. No cryptographic packages. Word32 arithmetic wraps modulo
-- 2^32, as the algorithm requires.
-- SEDP-002 section 2: SHA-256 implementation.
module Sha256
  ( sha256Hex
  , sha256Bytes
  , readFileBytes
  ) where

import Control.Exception (evaluate)
import Data.Bits (complement, rotateR, shiftL, shiftR, xor, (.&.), (.|.))
import Data.Char (ord)
import Data.List (foldl')
import Data.Word (Word32)
import Numeric (showHex)
import System.IO (hClose, hGetContents, openBinaryFile, IOMode (ReadMode))

-- | SHA-256 of a byte list (each Int in 0..255). Returns 32 bytes.
sha256Bytes :: [Int] -> [Int]
sha256Bytes input = concatMap word32ToBytes finalH
  where
    padded = pad input
    blocks = chunksOf 64 padded
    finalH = foldl' compress h0 blocks

-- | SHA-256 as 64 lowercase hex characters.
sha256Hex :: [Int] -> String
sha256Hex bs = concatMap byteHex (sha256Bytes bs)

byteHex :: Int -> String
byteHex b =
  let h = showHex (b .&. 0xFF) ""
   in if length h == 1 then '0' : h else h

-- | Read a file as raw bytes (each Int in 0..255). The handle is in
-- binary mode, so no locale decoding is applied. Only base is used.
readFileBytes :: FilePath -> IO [Int]
readFileBytes path = do
  h <- openBinaryFile path ReadMode
  s <- hGetContents h
  let bs = map ord s
  _ <- evaluate (length bs)
  hClose h
  return bs

-- ---------------------------------------------------------------------------
-- Constants
-- ---------------------------------------------------------------------------

h0 :: [Word32]
h0 =
  [ 0x6a09e667
  , 0xbb67ae85
  , 0x3c6ef372
  , 0xa54ff53a
  , 0x510e527f
  , 0x9b05688c
  , 0x1f83d9ab
  , 0x5be0cd19
  ]

-- First 32 bits of the fractional parts of the cube roots of the first
-- 64 primes.
kTable :: [Word32]
kTable =
  [ 0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5
  , 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5
  , 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3
  , 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174
  , 0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc
  , 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da
  , 0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7
  , 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967
  , 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13
  , 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85
  , 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3
  , 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070
  , 0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5
  , 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3
  , 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208
  , 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
  ]

-- ---------------------------------------------------------------------------
-- Padding and block handling
-- ---------------------------------------------------------------------------

-- | Append 0x80, zero bytes until length == 56 (mod 64), then the
-- 8-byte big-endian bit length.
pad :: [Int] -> [Int]
pad input =
  let bitLen = length input * 8
      withOne = input ++ [0x80]
      zeroCount = (56 - (length withOne `mod` 64)) `mod` 64
      zeros = replicate zeroCount 0
      lenBytes =
        [ (bitLen `shiftR` 56) .&. 0xFF
        , (bitLen `shiftR` 48) .&. 0xFF
        , (bitLen `shiftR` 40) .&. 0xFF
        , (bitLen `shiftR` 32) .&. 0xFF
        , (bitLen `shiftR` 24) .&. 0xFF
        , (bitLen `shiftR` 16) .&. 0xFF
        , (bitLen `shiftR` 8) .&. 0xFF
        , bitLen .&. 0xFF
        ]
   in withOne ++ zeros ++ lenBytes

chunksOf :: Int -> [a] -> [[a]]
chunksOf _ [] = []
chunksOf n xs =
  let (h, t) = splitAt n xs
   in h : chunksOf n t

word32ToBytes :: Word32 -> [Int]
word32ToBytes w =
  [ fromIntegral ((w `shiftR` 24) .&. 0xFF)
  , fromIntegral ((w `shiftR` 16) .&. 0xFF)
  , fromIntegral ((w `shiftR` 8) .&. 0xFF)
  , fromIntegral (w .&. 0xFF)
  ]

bytesToWord32 :: [Int] -> Word32
bytesToWord32 [b0, b1, b2, b3] =
  (fromIntegral b0 `shiftL` 24)
    .|. (fromIntegral b1 `shiftL` 16)
    .|. (fromIntegral b2 `shiftL` 8)
    .|. fromIntegral b3
bytesToWord32 _ = 0

-- ---------------------------------------------------------------------------
-- Compression
-- ---------------------------------------------------------------------------

s0 :: Word32 -> Word32
s0 x = rotateR x 7 `xor` rotateR x 18 `xor` (x `shiftR` 3)

s1 :: Word32 -> Word32
s1 x = rotateR x 17 `xor` rotateR x 19 `xor` (x `shiftR` 10)

bigS0 :: Word32 -> Word32
bigS0 x = rotateR x 2 `xor` rotateR x 13 `xor` rotateR x 22

bigS1 :: Word32 -> Word32
bigS1 x = rotateR x 6 `xor` rotateR x 11 `xor` rotateR x 25

ch :: Word32 -> Word32 -> Word32 -> Word32
ch x y z = (x .&. y) `xor` (complement x .&. z)

maj :: Word32 -> Word32 -> Word32 -> Word32
maj x y z = (x .&. y) `xor` (x .&. z) `xor` (y .&. z)

-- | Extend the 16 block words to the 64-word message schedule.
schedule :: [Word32] -> [Word32]
schedule w16 = go w16 16
  where
    go ws i
      | i >= 64 = ws
      | otherwise =
          let wim2 = ws !! (i - 2)
              wim7 = ws !! (i - 7)
              wim15 = ws !! (i - 15)
              wim16 = ws !! (i - 16)
              wi = s1 wim2 + wim7 + s0 wim15 + wim16
           in go (ws ++ [wi]) (i + 1)

-- | Compress one 64-byte block into the running hash state.
compress :: [Word32] -> [Int] -> [Word32]
compress h block =
  let w16 = map bytesToWord32 (chunksOf 4 block)
      w = schedule w16
      [a0, b0, c0, d0, e0, f0, g0, h0v] = h
      (a, b, c, d, e, f, g, hh) =
        foldl' roundFn (a0, b0, c0, d0, e0, f0, g0, h0v) (zip kTable w)
   in zipWith (+) h [a, b, c, d, e, f, g, hh]
  where
    roundFn (a, b, c, d, e, f, g, hh) (k, wi) =
      let t1 = hh + bigS1 e + ch e f g + k + wi
          t2 = bigS0 a + maj a b c
       in (t1 + t2, a, b, c, d + t1, e, f, g)
