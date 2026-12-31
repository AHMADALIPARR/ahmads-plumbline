-- Minimal test: can Liquid Haskell prove len [0..n-1] == n?
module LenRangeTest where

{-@ rangeLen :: n:{v:Int | v >= 0} -> {v:[Int] | len v == n} @-}
rangeLen :: Int -> [Int]
rangeLen n = [0 .. n - 1]

{-@ rangeLenPos :: n:{v:Int | v > 0} -> {v:[Int] | len v > 0} @-}
rangeLenPos :: Int -> [Int]
rangeLenPos n = [0 .. n - 1]
