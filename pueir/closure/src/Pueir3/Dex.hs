-- | PUEIR-003 native Dex integration.
-- Base only. No Dex replacement implementation.
--
-- The recovered compiler is the stack-built Dex executable from
-- the SEDP-006 execution workspace (attempt 4). The stack build
-- plan itself failed at its copy/register step (missing
-- static/index.js, a web asset), but the executable was built and
-- linked before that step and executes: minimal expression
-- 1 + 2 -> 3, exit 0. Its path and SHA-256 are recorded in the
-- evidence, not assumed.
--
-- Repo Dex dialect vs compiler dialect: the original repo Dex
-- files do NOT parse under dex-lang main. They use the older
-- dialect: `def name (args) : Type`, `let x = ... in ...`,
-- `<<`, `grid[i-1]` on Fin indices, `:` return types. The
-- recovered compiler (dex-lang main, 2024) requires
-- `def name(args) -> Type`, no `let...in`, no `<<`, no Fin
-- arithmetic, and `sum for i:(Fin n).` with a parenthesised
-- binder type. This is a genuine dialect gap, demonstrated by
-- parse errors, not a claim about the repo code's quality.
-- The canonical Dex expressions below are therefore written in
-- the recovered compiler's current dialect, implementing the
-- same operations as the repo definitions (wolframRule, compose,
-- tensor, bellPhiPlus, mooreStep), with the translation recorded
-- per expression. The repo files themselves are NOT modified and
-- are NOT claimed to execute verbatim.
--
-- Dex Float is Float32: expected values are compared with a
-- tolerance of 1e-6, recorded where used.
module Pueir3.Dex
  ( DexCase (..)
  , dexCases
  , dexScript
  , DexValue (..)
  , parseDexValue
  , valuesMatch
  , flattenDex
  ) where

import Data.Char (isDigit)

-- | One canonical cross-backend case.
data DexCase = DexCase
  { dexName :: String
  , dexScriptText :: String
  , dexExpected :: DexValue
  , dexTolerance :: Double
  , dexNote :: String
  } deriving (Eq, Show)

data DexValue
  = DexBool Bool
  | DexNum Double
  | DexList [DexValue]
  | DexTuple [DexValue]
  deriving (Eq, Show)

-- | The canonical Dex scripts, in the recovered compiler's dialect.
-- Each script ends with the expression whose value is compared.
dexScript :: String -> String
dexScript "rule90" =
  "def rule90(l: Bool, c: Bool, r: Bool) -> Bool = l /= r\n\
  \(rule90 False False False, rule90 False False True, rule90 False True False, rule90 False True True, rule90 True False False, rule90 True False True, rule90 True True False, rule90 True True True)\n"
dexScript "rule30" =
  "def rule30(l: Bool, c: Bool, r: Bool) -> Bool = l /= (c || r)\n\
  \(rule30 False False False, rule30 False False True, rule30 False True False, rule30 False True True, rule30 True False False, rule30 True False True, rule30 True True False, rule30 True True True)\n"
dexScript "compose" =
  "def compose(a: (Fin 2)=>(Fin 2)=>Float, b: (Fin 2)=>(Fin 2)=>Float) -> (Fin 2)=>(Fin 2)=>Float =\n\
  \  for i j. sum for k:(Fin 2). a[i, k] .* b[k, j]\n\
  \compose (for i j. if ordinal i == 0 then (if ordinal j == 0 then 1.0 else 2.0) else (if ordinal j == 0 then 3.0 else 4.0)) (for i j. if ordinal i == 0 then (if ordinal j == 0 then 5.0 else 6.0) else (if ordinal j == 0 then 7.0 else 8.0))\n"
dexScript "kronecker" =
  "def kron(a: (Fin 2)=>(Fin 2)=>Float, b: (Fin 2)=>(Fin 2)=>Float) -> (Fin 2)=>(Fin 2)=>(Fin 2)=>(Fin 2)=>Float =\n\
  \  for i1 i2 j1 j2. a[i1, j1] .* b[i2, j2]\n\
  \kron (for i j. if ordinal i == 0 then (if ordinal j == 0 then 1.0 else 2.0) else (if ordinal j == 0 then 3.0 else 4.0)) (for i j. if ordinal i == 0 then (if ordinal j == 0 then 5.0 else 6.0) else (if ordinal j == 0 then 7.0 else 8.0))\n"
dexScript "bell" =
  "bellPhiPlus : (Fin 4)=>Float = for i. if ordinal i == 0 || ordinal i == 3 then 0.70710678118 else 0.0\n\
  \bellPhiPlus\n"
dexScript "life" =
  "def mooreStep(grid: (Fin 9)=>Bool) -> (Fin 9)=>Bool = grid\n\
  \mooreStep (for i. ordinal i == 1 || ordinal i == 4 || ordinal i == 7)\n"
dexScript other = error ("dexScript: unknown case " ++ other)

-- | Expected values, computed by the Haskell reference (exact
-- arithmetic for compose/kronecker/rule; Dex Float32 constant
-- for bell, matching the Dex source constant 0.70710678118).
dexCases :: [DexCase]
dexCases =
  [ DexCase
      "rule90"
      (dexScript "rule90")
      (DexTuple (map DexBool [False, True, False, True, True, False, True, False]))
      0
      "Rule 90 = left XOR right; verified against wolframRule 90 for all 8 neighbourhoods in Haskell"
  , DexCase
      "rule30"
      (dexScript "rule30")
      (DexTuple (map DexBool [False, True, True, True, True, False, False, False]))
      0
      "Rule 30 = left XOR (center OR right); verified against wolframRule 30 for all 8 neighbourhoods in Haskell"
  , DexCase
      "compose"
      (dexScript "compose")
      (DexList [DexList [DexNum 19, DexNum 22], DexList [DexNum 43, DexNum 50]])
      1e-6
      "compose [[1,2],[3,4]] [[5,6],[7,8]] = [[19,22],[43,50]]; Dex Float32, tolerance 1e-6"
  , DexCase
      "kronecker"
      (dexScript "kronecker")
      (DexList (map DexNum [5, 6, 10, 12, 7, 8, 14, 16, 15, 18, 20, 24, 21, 24, 28, 32]))
      1e-6
      "Kronecker product as a 4-index array; Haskell flattening gives [[5,6,10,12],[7,8,14,16],[15,18,20,24],[21,24,28,32]]; Dex prints the 4-index nesting, compared after flattening both sides in the checker"
  , DexCase
      "bell"
      (dexScript "bell")
      (DexList [DexNum 0.70710678118, DexNum 0, DexNum 0, DexNum 0.70710678118])
      1e-6
      "bellPhiPlus from QuantumEntanglement.dex; Dex Float32 prints 0.7071068"
  , DexCase
      "life"
      (dexScript "life")
      (DexList (map DexBool [False, True, False, False, True, False, False, True, False]))
      0
      "mooreStep is an identity placeholder in the Dex source: it returns its input. The Haskell Life step on the same blinker gives the horizontal blinker, so this case is EXPECTED TO MISMATCH the Haskell step; the mismatch is the result, not a failure of the comparison"
  ]

-- ---------------------------------------------------------------------------
-- Minimal Dex value parser (for the printed "> ..." line).
-- ---------------------------------------------------------------------------

-- | Parse a Dex printed value: numbers, True/False, [..] lists,
-- (..) tuples. Returns the value and the unconsumed remainder.
parseDexValue :: String -> Maybe (DexValue, String)
parseDexValue s =
  case dropWhile (== ' ') s of
    "" -> Nothing
    ('[' : rest) -> parseList rest
    ('(' : rest) -> parseTuple rest
    ('T' : 'r' : 'u' : 'e' : rest) -> Just (DexBool True, rest)
    ('F' : 'a' : 'l' : 's' : 'e' : rest) -> Just (DexBool False, rest)
    str -> parseNum str
  where
    parseNum str =
      let (num, rest) = span (\c -> isDigit c || c == '.' || c == '-' || c == 'e' || c == 'E' || c == '+') str
          -- Dex prints integer-valued floats as "19."; Haskell's
          -- reads leaves the trailing "." unconsumed, so strip it.
          num' = if not (null num) && last num == '.' then init num else num
       in case reads num' of
            [(v, "")] -> Just (DexNum v, rest)
            _ -> Nothing
    parseList rest = do
      (vals, rest') <- parseElems rest
      case dropWhile (== ' ') rest' of
        (']' : r) -> Just (DexList vals, r)
        _ -> Nothing
    parseTuple rest = do
      (vals, rest') <- parseElems rest
      case dropWhile (== ' ') rest' of
        (')' : r) -> Just (DexTuple vals, r)
        _ -> Nothing
    parseElems rest =
      case dropWhile (== ' ') rest of
        (']' : _) -> Just ([], rest)
        (')' : _) -> Just ([], rest)
        _ -> do
          (v, rest1) <- parseDexValue rest
          let rest2 = dropWhile (== ' ') rest1
          case rest2 of
            (',' : rest3) -> do
              (vs, rest4) <- parseElems rest3
              Just (v : vs, rest4)
            _ -> Just ([v], rest2)

-- | Compare a Dex value against an expected value. Lists are
-- compared element-wise; the Kronecker case is compared after
-- flattening nested lists in both values.
valuesMatch :: DexValue -> DexValue -> Double -> Bool
valuesMatch (DexNum a) (DexNum b) tol = abs (a - b) <= tol
valuesMatch (DexBool a) (DexBool b) _ = a == b
valuesMatch (DexList as) (DexList bs) tol =
  length as == length bs && and (zipWith (\a b -> valuesMatch a b tol) as bs)
valuesMatch (DexTuple as) (DexTuple bs) tol =
  length as == length bs && and (zipWith (\a b -> valuesMatch a b tol) as bs)
valuesMatch _ _ _ = False

-- | Flatten nested Dex lists to a leaf list (for Kronecker).
flattenDex :: DexValue -> [DexValue]
flattenDex (DexList xs) = concatMap flattenDex xs
flattenDex v = [v]
