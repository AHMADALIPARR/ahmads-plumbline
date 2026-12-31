-- | PUEIR-009 minimal test: can Liquid Haskell reflect a function
-- on a plain built-in tuple (not a user-defined data type)?
-- A Q(sqrt 2) element is (a_num, a_den, b_num, b_den), all Integers,
-- representing a = a_num/a_den, b = b_num/b_den.
module TupleTest where

-- | Multiply the b-coefficients: (n1/d1)*(n2/d2) = (n1*n2)/(d1*d2).
--   Returns the (num, den) of the product.
{-@ reflect fracMul @-}
fracMul :: (Integer, Integer) -> (Integer, Integer) -> (Integer, Integer)
fracMul (n1, d1) (n2, d2) = (n1 * n2, d1 * d2)

-- | (1/2)*(1/2) = (1,4). Verified by cross-multiplication: 1*2 == 4*1.
{-@ halfSq :: {v:(Integer, Integer) | fst v * 2 == snd v * 1} @-}
halfSq :: (Integer, Integer)
halfSq = fracMul (1, 2) (1, 2)
