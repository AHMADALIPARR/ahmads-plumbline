{-# LANGUAGE ScopedTypeVariables #-}
-- | PUEIR-009 length-preserving enumeration constructor.
-- Replaces the opaque [0..n-1] range (whose length Liquid Haskell
-- cannot prove) with a native recursive constructor whose length is
-- formally verified: len (buildN n f) = n.
-- Structural recursion; the termination measure is [n - i].
module BuildNTest where

-- | Build a list of length n by applying f to indices 0..n-1.
--   The function f is only applied to valid indices (0 <= i < n).
{-@ buildN :: forall a. n:{v:Int | v >= 0} -> (i:{v:Int | 0 <= v && v < n} -> a) -> {v:[a] | len v == n} @-}
buildN :: forall a. Int -> (Int -> a) -> [a]
buildN n f = go 0
  where
    {-@ go :: i:{v:Int | 0 <= v && v <= n} -> {v:[a] | len v == n - i} / [n - i] @-}
    go :: Int -> [a]
    go i
      | i >= n    = []
      | otherwise = f i : go (i + 1)

-- | A smoke test: buildN 3 (identity) has length 3.
{-@ testLen :: {v:[Int] | len v == 3} @-}
testLen :: [Int]
testLen = buildN 3 (\i -> i)
