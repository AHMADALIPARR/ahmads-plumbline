-- | Shared Dex output-value parser (PUEIR-005 section 4, PUEIR-006).
-- Base only. This is the single Dex value parser for the native
-- circuit workspace: driver5 (fixtures5) and driver6 (PUEIR-004)
-- both import it. No duplicate parsers.
--
-- Parses the values Dex prints after "> " in script output:
-- True/False, numbers, [..] lists, (..) tuples (read as DList).
-- Dex prints integer-valued floats as "19."; the number parser
-- tolerates the trailing dot.
module DexValue
  ( DexVal (..)
  , parseDexVal
  , dexResultLines
  , toBools
  , toBools2
  , toBools3
  , toNums
  , toNums2
  , flattenBools
  , flattenKron
  , dexTol
  , numApproxEq
  , numApproxEq2
  ) where

import Data.List (isPrefixOf)

data DexVal = DBool Bool | DNum Double | DList [DexVal]
  deriving (Eq, Show)

-- | Parse a Dex printed value: True/False, a number, a list, or a
-- tuple (Dex prints tuples with parentheses; they are read as a
-- DList so the truth-table comparisons work).
parseDexVal :: String -> Maybe DexVal
parseDexVal s = case parseVal (dropWhile (== ' ') s) of
  Just (v, rest) | all (== ' ') rest -> Just v
  _ -> Nothing
  where
    parseVal [] = Nothing
    parseVal ('[' : rest) = parseList rest []
    parseVal ('(' : rest) = parseTuple rest []
    parseVal s'@(c : _)
      | "True" `isPrefixOf` s' = Just (DBool True, drop 4 s')
      | "False" `isPrefixOf` s' = Just (DBool False, drop 5 s')
      | c == '-' || (c >= '0' && c <= '9') = parseNum s'
      | otherwise = Nothing
    parseList s' acc = case dropWhile (== ' ') s' of
      (']' : rest) -> Just (DList (reverse acc), rest)
      _ -> case parseVal (dropWhile (== ' ') s') of
        Nothing -> Nothing
        Just (v, rest) -> case dropWhile (== ' ') rest of
          (',' : rest') -> parseList rest' (v : acc)
          (']' : rest') -> Just (DList (reverse (v : acc)), rest')
          _ -> Nothing
    parseTuple s' acc = case dropWhile (== ' ') s' of
      (')' : rest) -> Just (DList (reverse acc), rest)
      _ -> case parseVal (dropWhile (== ' ') s') of
        Nothing -> Nothing
        Just (v, rest) -> case dropWhile (== ' ') rest of
          (',' : rest') -> parseTuple rest' (v : acc)
          (')' : rest') -> Just (DList (reverse (v : acc)), rest')
          _ -> Nothing
    parseNum s' =
      let (num, rest) = span (\x -> (x >= '0' && x <= '9') || x == '.' || x == '-' || x == 'e' || x == 'E' || x == '+') s'
      in case reads num :: [(Double, String)] of
        [(d, "")] -> Just (DNum d, rest)
        _ -> case reads (num ++ "0") :: [(Double, String)] of
          [(d, "")] -> Just (DNum d, rest)
          _ -> Nothing

-- | The "> " result lines of a Dex script output, without the prefix.
dexResultLines :: String -> [String]
dexResultLines content =
  [ drop 2 line | line <- lines content, "> " `isPrefixOf` line ]

toBools :: DexVal -> Maybe [Bool]
toBools (DList xs) = mapM (\v -> case v of DBool b -> Just b; _ -> Nothing) xs
toBools _ = Nothing

toBools2 :: DexVal -> Maybe [[Bool]]
toBools2 (DList xs) = mapM toBools xs
toBools2 _ = Nothing

toBools3 :: DexVal -> Maybe [[[Bool]]]
toBools3 (DList xs) = mapM toBools2 xs
toBools3 _ = Nothing

toNums :: DexVal -> Maybe [Double]
toNums (DList xs) = mapM (\v -> case v of DNum d -> Just d; _ -> Nothing) xs
toNums _ = Nothing

toNums2 :: DexVal -> Maybe [[Double]]
toNums2 (DList xs) = mapM toNums xs
toNums2 _ = Nothing

-- | Flatten any nesting of DList/DBool into a flat [Bool], in
-- order. Used for the PUEIR-004 Life512 9-dimensional result.
flattenBools :: DexVal -> Maybe [Bool]
flattenBools (DBool b) = Just [b]
flattenBools (DList xs) = concat <$> mapM flattenBools xs
flattenBools _ = Nothing

-- | Flatten a Dex 4-index tensor value to a 4x4 matrix:
-- row (i1*2+i2), column (j1*2+j2).
flattenKron :: DexVal -> Maybe [[Double]]
flattenKron v = case v of
  DList i1s -> do
    rows <- mapM (\i1 -> case i1 of
      DList i2s -> mapM (\i2 -> case i2 of
        DList j1s -> mapM (\j1 -> case j1 of
          DList j2s -> mapM (\j2 -> case j2 of DNum d -> Just d; _ -> Nothing) j2s
          _ -> Nothing) j1s
        _ -> Nothing) i2s
      _ -> Nothing) i1s
    -- rows is [[[[d]]]] indexed [i1][i2][j1][j2]; flatten to 4x4.
    let get i1 i2 j1 j2 = (rows !! i1) !! i2 !! j1 !! j2
    return [[ get i1 i2 j1 j2 | j1 <- [0, 1], j2 <- [0, 1] ] | i1 <- [0, 1], i2 <- [0, 1] ]
  _ -> Nothing

-- | Dex Float is Float32; expected values are compared with this
-- tolerance.
dexTol :: Double
dexTol = 1e-6

numApproxEq :: [Double] -> [Double] -> Bool
numApproxEq a b = length a == length b && and (zipWith (\x y -> abs (x - y) < dexTol) a b)

numApproxEq2 :: [[Double]] -> [[Double]] -> Bool
numApproxEq2 a b = length a == length b && and (zipWith numApproxEq a b)
