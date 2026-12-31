-- SOVEREIGN LEVIATHAN NODE LICENSE
-- License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
{-# OPTIONS_GHC -Wall -Werror #-}
module Numerical
  ( Precision(..), Mode(..), equivalent, finiteEqual, parseDecimal
  ) where

import Data.Char (isSpace)
import Data.List (isInfixOf)
import Data.Ratio ((%), denominator)
import Pueir3.Dex (DexValue(..), parseDexValue)

data Precision = Binary32 | Binary64 deriving (Eq,Show)
data Mode = ExactBool | ExactInteger | Floating Precision Rational Rational deriving (Eq,Show)
data Shape = Boolean Bool | Number | List [Shape] | Tuple [Shape] deriving (Eq,Show)

shape :: DexValue -> Shape
shape (DexBool a) = Boolean a
shape (DexNum _) = Number
shape (DexList a) = List (map shape a)
shape (DexTuple a) = Tuple (map shape a)

numberCount :: Shape -> Int
numberCount Number = 1
numberCount (Boolean _) = 0
numberCount (List a) = sum (map numberCount a)
numberCount (Tuple a) = sum (map numberCount a)

allNumbers :: Shape -> Bool
allNumbers Number = True
allNumbers (Boolean _) = False
allNumbers (List a) = all allNumbers a
allNumbers (Tuple a) = all allNumbers a

allBooleans :: Shape -> Bool
allBooleans Number = False
allBooleans (Boolean _) = True
allBooleans (List a) = all allBooleans a
allBooleans (Tuple a) = all allBooleans a

digits :: String -> Bool
digits s = not (null s) && all (\c -> c >= '0' && c <= '9') s

signed :: String -> (Integer,String)
signed ('-':s) = (-1,s)
signed ('+':s) = (1,s)
signed s = (1,s)

-- Exact decimal lexemes; no binary64 round trip for integral values.
-- A bounded decimal grammar also prevents pathological expValue allocation.
parseDecimal :: String -> Maybe Rational
parseDecimal s
  | length s > 80 = Nothing
  | otherwise = do
      let (sign,body) = signed s
          (mant,expTail) = break (\c -> c=='e' || c=='E') body
          (whole,dotTail) = break (=='.') mant
      frac <- case dotTail of
        [] -> Just ""
        '.':f | null f || digits f -> Just f
        _ -> Nothing
      if not (digits whole) || length whole + length frac > 64 then Nothing else do
        expValue <- case expTail of
          [] -> Just 0
          _:e -> let (sgn,ds) = signed e
                 in if digits ds && length ds <= 3 then Just (sgn * read ds) else Nothing
        if abs expValue > 400 then Nothing else
          let coefficient = sign * read (whole ++ frac) :: Integer
              power = expValue - toInteger (length frac)
          in Just (if power >= 0 then (coefficient*10^power)%1 else coefficient%10^(-power))

parseValue :: String -> Maybe (Shape,[Rational])
parseValue raw
  | length raw > 1048576 = Nothing
  | otherwise = do
      let compact = filter (not . isSpace) raw
      if any (`isInfixOf` compact) [",]",",)","[,","(,"] then Nothing else pure ()
      (v,remaining) <- parseDexValue raw
      if not (all isSpace remaining) then Nothing else pure ()
      let tokens = words (map (\c -> if elem c "[],()" then ' ' else c) raw)
      values <- mapM parseDecimal (filter (\x -> x/="True" && x/="False") tokens)
      let sh = shape v
      if length values == numberCount sh then Just (sh,values) else Nothing

finite :: RealFloat a => a -> Bool
finite x = not (isNaN x || isInfinite x)

-- Exact rational arithmetic over finite decoded values avoids overflow in
-- subtraction or tolerance multiplication. Nonfinite operands always reject.
finiteEqual :: Rational -> Rational -> Double -> Double -> Bool
finiteEqual atol rtol a b =
  atol >= 0 && rtol >= 0 && finite a && finite b &&
    let x=toRational a; y=toRational b
    in abs (x-y) <= atol + rtol * max (abs x) (abs y)

decodePrecision :: Precision -> Rational -> Maybe Double
decodePrecision Binary32 r =
  let x = fromRational r :: Float
  in if finite x && (r == 0 || x /= 0) then Just (realToFrac x) else Nothing
decodePrecision Binary64 r =
  let x = fromRational r :: Double
  in if finite x && (r == 0 || x /= 0) then Just x else Nothing

equivalent :: Mode -> String -> String -> Bool
equivalent mode expected observed = case (parseValue expected,parseValue observed) of
  (Just (s,as),Just (t,bs)) | s==t && length as==length bs ->
    case mode of
      ExactBool -> allBooleans s && null as && null bs
      ExactInteger -> allNumbers s && all ((==1) . denominator) (as++bs) && as==bs
      Floating precision atol rtol -> allNumbers s && atol >= 0 && rtol >= 0 &&
        and (zipWith (comparePair precision atol rtol) as bs)
  _ -> False
  where
    comparePair precision atol rtol a b =
      case (decodePrecision Binary64 a,decodePrecision precision b) of
        (Just x,Just y) -> finiteEqual atol rtol x y
        _ -> False
