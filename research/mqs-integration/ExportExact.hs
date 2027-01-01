-- SPDX-License-Identifier: MPL-2.0
-- Direct adapter to PR #51; no new Haskell algebra implementation.
module Main where
import ExactAnyon (Gen, Mat(..), coeff, compile)
import Control.Monad (forM_)
main :: IO ()
main = forM_ [0..6] $ \n ->
  forM_ (zip [0::Int ..] (sequence (replicate n ([minBound..maxBound] :: [Gen])))) $ \(code,word) ->
    let Mat a b c d = compile word
    in putStrLn (unwords (map show ([toInteger n,toInteger code] ++ concatMap coeff [a,b,c,d])))
