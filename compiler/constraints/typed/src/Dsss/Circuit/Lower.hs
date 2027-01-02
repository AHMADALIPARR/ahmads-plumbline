-- Bounded combinational derivative. See adjacent LICENSE.
{-# LANGUAGE GADTs #-}
module Dsss.Circuit.Lower (compile) where
import Dsss.Circuit.DSL
import qualified LifeGrammar as L

compile :: Circuit i o -> Either String [L.Expr]
compile c
  | ni < 1 || ni > 9 || no < 1 || no > 9 = Left "width outside bounded grammar"
  | otherwise = lower c [L.Var k | k <- [0..fromInteger ni-1]]
  where (ni,no) = widths c

lower :: Circuit i o -> [L.Expr] -> Either String [L.Expr]
lower c xs
  | toInteger (length xs) /= ni || no > 9 || ni > 9 = Left "width mismatch or bound"
  | otherwise = case c of
      Id -> Right xs
      Not -> Right (map neg xs)
      And -> binary (\a b -> L.mkT a (L.Lit (-1)) b)
      Or -> binary (\a b -> L.mkT a b (L.Lit 1))
      Xor -> binary (\a b -> L.mkT a b (neg b))
      Split -> Left "Split semantics not qualified"
      Join -> Left "Join semantics not qualified"
      Reg -> Left "Reg requires clocked state semantics"
      a :***: b -> let (l,r)=splitAt (fromInteger (fst (widths a))) xs
                   in (++) <$> lower a l <*> lower b r
      a :>>>: b -> lower a xs >>= lower b
  where
    (ni,no) = widths c
    neg a = L.mkT a (L.Lit 1) (L.Lit (-1))
    binary :: (L.Expr -> L.Expr -> L.Expr) -> Either String [L.Expr]
    binary f = let (a,b)=splitAt (length xs `div` 2) xs in Right (zipWith f a b)
