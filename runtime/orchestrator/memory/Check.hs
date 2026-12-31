module Main (main) where

import qualified EpisodicMemoryEngine as E
import Control.Monad (forM_, unless)
import Data.List (intercalate)
import Data.Ratio (numerator, denominator)

states :: [E.State]
states = sequence (replicate 3 [0,1])

csv :: Show a => [a] -> String
csv = intercalate "," . map show

ratio :: Rational -> String
ratio x = show (numerator x) ++ "/" ++ show (denominator x)

main :: IO ()
main = forM_ [0..255] $ \rule -> do
  let observations = [(i,s,E.caStep rule s) | (i,s) <- zip [0..] states]
      eng = E.ingestTrace (E.emptyEngine 3) observations
  unless (E.induceRule eng == Just rule && null (E.ruleConflicts eng)) $
    fail "complete rule induction"
  forM_ (zip [0::Int ..] states) $ \(i,s) -> do
    let p = E.predictState eng s
        recs = E.recallTopK eng 3 s
        (ok,tot) = E.verifyAgainstRule rule s p
    unless (ok == 3 && tot == 3 && E.predProvenance p == replicate 3 E.SymbolicExact) $
      fail "symbolic prediction"
    putStrLn $ intercalate "|" [show rule,show i,csv (E.predBits p),
      csv (E.hebbianWeights eng),csv (E.memSuperpos eng),
      intercalate "," [ratio (E.neighborhoodConfidence eng k) | k <- [0..7]],
      intercalate "," [show (E.epId (E.recEpisode r)) ++ ":" ++
        show (E.recHammingSim r) ++ ":" ++ show (E.recDotProduct r) ++ ":" ++
        ratio (E.recResonanceSq r) | r <- recs]]
