-- | PUEIR-001 Go Turing serialization.
-- Implements, byte-for-byte, the per-record MarshalBinary /
-- UnmarshalBinary layouts in src/Quipper/Turing.go:
--   Gate:  GateID u32 BE, Type u16 BE, ControlCount u16 BE,
--          ControlQubits u32 BE each, TargetCount u16 BE,
--          TargetQubits u32 BE each, HasParameter bool (1 byte),
--          Parameter float64 BE.
--   Wire:  WireID u32, Type u16, BitWidth u16, NameLen u16,
--          NameHash 32 bytes, IsInput bool, IsOutput bool (44 bytes).
--   Circuit header: CircuitID, GateCount, WireCount, Depth,
--          QubitCount, ClassicalBitCount, all u32 BE (24 bytes).
-- The Go MarshalBinary for QuipperCircuit is header-only: it does
-- NOT encode gates or wires, so it cannot round-trip a circuit.
-- That is demonstrably insufficient (PUEIR-001 section 7), so this
-- module adds an explicit PUEIR framing envelope around those
-- Go-compatible records -- it does not replace the Go format, and
-- the envelope is labelled as such in every artifact:
--   magic 0x5149505F ("QIP_"), version 0x0001 (both from Turing.go),
--   circuit header, gates, wires,
--   SHA-256(payload) 32 bytes, CRC32(payload) u32 BE,
--   FNV-1a-64(payload) u64 BE.
-- Checksums are computed over the payload exactly as in
-- Turing.go ComputeCircuitHash for the header fields, extended here
-- to the full payload; checksum agreement is NOT claimed to
-- establish semantic equivalence.
-- Hashing reuses the SEDP-002 native Sha256 module (base only).
-- CRC32 and FNV-1a are implemented here from their definitions.
module Pueir.Turing
  ( magicHeader
  , versionQuipper
  , encodeGate
  , decodeGate
  , encodeWire
  , decodeWire
  , encodeCircuitFrame
  , decodeCircuitFrame
  , circuitHash
  , crc32
  , fnv1a64
  , wireName
  , wireNameHash
  ) where

import Data.Bits (shiftL, shiftR, xor, (.&.), (.|.))
import Data.List (foldl')
import Data.Word (Word16, Word32, Word64)
import GHC.Float (castDoubleToWord64, castWord64ToDouble)

import Pueir.Types
import Sha256 (sha256Bytes)

magicHeader :: Word32
magicHeader = 0x5149505F

versionQuipper :: Word16
versionQuipper = 0x0001

-- ---------------------------------------------------------------------------
-- Big-endian primitives. Bytes are [Int] in 0..255.
-- ---------------------------------------------------------------------------

encU16 :: Word16 -> [Int]
encU16 w = [fromIntegral (w `shiftR` 8), fromIntegral (w .&. 0xFF)]

encU32 :: Word32 -> [Int]
encU32 w =
  [ fromIntegral ((w `shiftR` 24) .&. 0xFF)
  , fromIntegral ((w `shiftR` 16) .&. 0xFF)
  , fromIntegral ((w `shiftR` 8) .&. 0xFF)
  , fromIntegral (w .&. 0xFF)
  ]

encU64 :: Word64 -> [Int]
encU64 w =
  [ fromIntegral ((w `shiftR` 56) .&. 0xFF)
  , fromIntegral ((w `shiftR` 48) .&. 0xFF)
  , fromIntegral ((w `shiftR` 40) .&. 0xFF)
  , fromIntegral ((w `shiftR` 32) .&. 0xFF)
  , fromIntegral ((w `shiftR` 24) .&. 0xFF)
  , fromIntegral ((w `shiftR` 16) .&. 0xFF)
  , fromIntegral ((w `shiftR` 8) .&. 0xFF)
  , fromIntegral (w .&. 0xFF)
  ]

encBool :: Bool -> [Int]
encBool True = [1]
encBool False = [0]

encDouble :: Double -> [Int]
encDouble d = encU64 (castDoubleToWord64 d)

-- | Rational parameter to Double at the Go boundary. This is an
-- explicit, recorded conversion: a rational that is not exactly
-- representable in binary64 is rounded by castDoubleToWord64's
-- underlying conversion. Fixture angles (1, 1/2, 2) are exact.
paramToDouble :: Maybe Rational -> Double
paramToDouble Nothing = 0.0
paramToDouble (Just r) = fromRational r

-- ---------------------------------------------------------------------------
-- Reader
-- ---------------------------------------------------------------------------

newtype Reader a = Reader { runReader :: [Int] -> Either String (a, [Int]) }

instance Functor Reader where
  fmap f (Reader r) = Reader $ \bs -> do
    (a, rest) <- r bs
    Right (f a, rest)

instance Applicative Reader where
  pure a = Reader $ \bs -> Right (a, bs)
  (Reader rf) <*> (Reader ra) = Reader $ \bs -> do
    (f, rest) <- rf bs
    (a, rest') <- ra rest
    Right (f a, rest')

instance Monad Reader where
  (Reader r) >>= f = Reader $ \bs -> do
    (a, rest) <- r bs
    runReader (f a) rest

instance MonadFail Reader where
  fail msg = Reader $ \_ -> Left msg

takeN :: Int -> Reader [Int]
takeN n = Reader $ \bs ->
  if length bs < n
    then Left ("short input: need " ++ show n ++ " bytes, have " ++ show (length bs))
    else Right (take n bs, drop n bs)

getU16 :: Reader Word16
getU16 = do
  [a, b] <- takeN 2
  pure (fromIntegral a `shiftL` 8 .|. fromIntegral b)

getU32 :: Reader Word32
getU32 = do
  [a, b, c, d] <- takeN 4
  pure
    ( fromIntegral a `shiftL` 24
        .|. fromIntegral b `shiftL` 16
        .|. fromIntegral c `shiftL` 8
        .|. fromIntegral d
    )

getU64 :: Reader Word64
getU64 = do
  bs <- takeN 8
  pure (foldl' (\acc b -> acc `shiftL` 8 .|. fromIntegral b) 0 bs)

getBool :: Reader Bool
getBool = do
  [b] <- takeN 1
  pure (b /= 0)

getDouble :: Reader Double
getDouble = castWord64ToDouble <$> getU64

-- ---------------------------------------------------------------------------
-- Gate / wire records (Go-compatible)
-- ---------------------------------------------------------------------------

encodeGate :: Gate -> Either String [Int]
encodeGate g
  | gateInverse g = Left ("Go serialization: inverse gate has no GateType code: " ++ show (gateType g))
  | otherwise =
      Right $
        encU32 (gateId g)
          ++ encU16 (gateTypeCode (gateType g))
          ++ encU16 (fromIntegral (length (controlQubits g)))
          ++ concatMap encU32 (controlQubits g)
          ++ encU16 (fromIntegral (length (targetQubits g)))
          ++ concatMap encU32 (targetQubits g)
          ++ encBool (parameter g /= Nothing)
          ++ encDouble (paramToDouble (parameter g))

decodeGate :: [Int] -> Either String (Gate, [Int])
decodeGate bs = runReader reader bs
  where
    reader = do
      gid <- getU32
      tcode <- getU16
      gt <- case fromGateTypeCode tcode of
        Just x -> pure x
        Nothing -> Reader $ \_ -> Left ("unknown gate type code: " ++ show tcode)
      cc <- getU16
      ctrls <- mapM (const getU32) [1 .. fromIntegral cc :: Int]
      tc <- getU16
      tgts <- mapM (const getU32) [1 .. fromIntegral tc :: Int]
      hasP <- getBool
      p <- getDouble
      let param = if hasP then Just (toRational p) else Nothing
      pure (Gate gid gt ctrls tgts param False)

-- | Wire name by Go convention: q<i> for qubits, c<i> for classical.
wireName :: Wire -> String
wireName w
  | wireType w == 0 = "q" ++ show (wireId w)
  | otherwise = "c" ++ show (wireId w)

wireNameHash :: Wire -> [Int]
wireNameHash w = sha256Bytes (map fromEnum (wireName w))

encodeWire :: Wire -> [Int]
encodeWire w =
  encU32 (wireId w)
    ++ encU16 (wireType w)
    ++ encU16 (bitWidth w)
    ++ encU16 (fromIntegral (length (wireName w)))
    ++ wireNameHash w
    ++ encBool (isInput w)
    ++ encBool (isOutput w)

decodeWire :: [Int] -> Either String (Wire, [Int])
decodeWire bs = runReader reader bs
  where
    reader = do
      wid <- getU32
      wt <- getU16
      bw <- getU16
      _nameLen <- getU16
      _hash <- takeN 32
      i <- getBool
      o <- getBool
      pure (Wire wid wt bw i o)

-- ---------------------------------------------------------------------------
-- Checksums
-- ---------------------------------------------------------------------------

-- | CRC-32/IEEE, as used by Turing.go (crc32.ChecksumIEEE).
crc32 :: [Int] -> Word32
crc32 bs = complement32 (foldl' step 0xFFFFFFFF bs)
  where
    complement32 x = x `xor` 0xFFFFFFFF
    step crc b =
      let c = crc `xor` fromIntegral b
       in foldl' (\acc _ -> if acc .&. 1 == 1 then (acc `shiftR` 1) `xor` 0xEDB88320 else acc `shiftR` 1) c [1 .. 8 :: Int]

-- | FNV-1a 64-bit, as used by Turing.go (fnv.New64a).
fnv1a64 :: [Int] -> Word64
fnv1a64 = foldl' step 14695981039346656037
  where
    step h b = (h `xor` fromIntegral b) * 1099511628211

-- | (SHA-256 hex, CRC32, FNV-1a 64) over a payload.
circuitHash :: [Int] -> (String, Word32, Word64)
circuitHash bs =
  ( concatMap byteHex (sha256Bytes bs)
  , crc32 bs
  , fnv1a64 bs
  )
  where
    byteHex b =
      let h = showHexByte (b .&. 0xFF)
       in if length h == 1 then '0' : h else h
    showHexByte x = showHex x ""
    showHex = numericShowHex
    numericShowHex :: Int -> String -> String
    numericShowHex n s
      | n < 16 = [hexDigit n] ++ s
      | otherwise = numericShowHex (n `div` 16) ([hexDigit (n `mod` 16)] ++ s)
    hexDigit d
      | d < 10 = toEnum (fromEnum '0' + d)
      | otherwise = toEnum (fromEnum 'a' + d - 10)

-- ---------------------------------------------------------------------------
-- Framed circuit (Go records + PUEIR envelope)
-- ---------------------------------------------------------------------------

encodeCircuitFrame :: Circuit -> Word32 -> Either String [Int]
encodeCircuitFrame c depth = do
  gateBytes <- mapM encodeGate (gates c)
  let header =
        encU32 (circuitId c)
          ++ encU32 (fromIntegral (length (gates c)))
          ++ encU32 (fromIntegral (length (wires c)))
          ++ encU32 depth
          ++ encU32 (fromIntegral (length (filter (\w -> bitWidth w == 1) (wires c))))
          ++ encU32 (fromIntegral (length (filter (\w -> bitWidth w > 1) (wires c))))
      payload =
        encU32 magicHeader
          ++ encU16 versionQuipper
          ++ header
          ++ concat gateBytes
          ++ concatMap encodeWire (wires c)
      (shaHex, crc, fnv) = circuitHash payload
      shaBytes = hexToBytes shaHex
  Right (payload ++ shaBytes ++ encU32 crc ++ encU64 fnv)

hexToBytes :: String -> [Int]
hexToBytes [] = []
hexToBytes (a : b : rest) = hexVal a * 16 + hexVal b : hexToBytes rest
  where
    hexVal ch
      | ch >= '0' && ch <= '9' = fromEnum ch - fromEnum '0'
      | ch >= 'a' && ch <= 'f' = fromEnum ch - fromEnum 'a' + 10
      | otherwise = 0
hexToBytes _ = []

decodeCircuitFrame :: [Int] -> Either String (Circuit, Manifest, Trace)
decodeCircuitFrame bs = do
  -- Trailing checksums: SHA-256 32 bytes, CRC32 4, FNV 8 = 44 bytes.
  if length bs < 44 + 4 + 2 + 24
    then Left "frame too short"
    else do
      let (payload, trailer) = splitAt (length bs - 44) bs
          (shaBytes, rest1) = splitAt 32 trailer
          (crcBytes, fnvBytes) = splitAt 4 rest1
          (shaHex, crc, fnv) = circuitHash payload
      if shaBytes /= hexToBytes shaHex
        then Left "checksum mismatch: SHA-256"
        else if crcBytes /= encU32 crc
          then Left "checksum mismatch: CRC32"
          else if fnvBytes /= encU64 fnv
            then Left "checksum mismatch: FNV-1a"
            else do
              (result, rest) <- runReader frameReader payload
              if null rest
                then Right result
                else Left "trailing bytes after circuit frame"
  where
    frameReader = do
      magic <- getU32
      if magic /= magicHeader
        then Reader $ \_ -> Left "invalid magic header"
        else do
          ver <- getU16
          if ver /= versionQuipper
            then Reader $ \_ -> Left "unsupported version"
            else do
              cid <- getU32
              gcount <- getU32
              wcount <- getU32
              _depth <- getU32
              _qubits <- getU32
              _classical <- getU32
              gs <- mapM (const decodeGateFromReader) [1 .. fromIntegral gcount :: Int]
              ws <- mapM (const decodeWireFromReader) [1 .. fromIntegral wcount :: Int]
              let circuit = Circuit cid gs ws
                  manifest = Manifest 1 1 cid (fromIntegral gcount) 3
                  trace = Trace 1 cid 0 0
              pure (circuit, manifest, trace)
    decodeGateFromReader = Reader $ \rest -> decodeGate rest
    decodeWireFromReader = Reader $ \rest -> decodeWire rest
