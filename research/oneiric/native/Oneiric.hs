-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Bounded scenario adapters; all cellular arithmetic comes from qualified engines.
module Oneiric where
import qualified EpisodicMemoryEngine as E
import qualified Main as T
import qualified Scaling90 as S
import Data.List (foldl', group, sort, intercalate)
import Data.Ratio ((%))
import System.Environment (getArgs)
import Control.Monad (forM_, unless)

type Ring = E.State
render :: Ring -> String
render = T.render
row :: [String] -> IO ()
row = T.row
bits :: Int -> String -> Ring
bits w x = T.bits w (read x)

loadTraining :: FilePath -> IO E.MemoryEngine
loadTraining p = do
  rs <- map words . lines <$> readFile p
  pure (foldl' observe (E.emptyEngine 3) rs)
  where observe e [t,s,n] = E.ingestEpisode e (read t) (map (read . (:[])) s) (map (read . (:[])) n)
        observe _ _ = error "invalid episode"

queries :: FilePath -> IO [(String,Int,Int,Int)]
queries p = map parse . lines <$> readFile p
  where parse l = case words l of
          [a,w,x,h] -> (a,read w,read x,read h)
          _ -> error "invalid query"

prediction :: E.MemoryEngine -> Ring -> Int -> Maybe Ring
prediction e s h = case E.induceRule e of
  Nothing -> Nothing
  Just _ -> go h s
  where go 0 x = Just x
        go k x = let p = E.predictState e x in
          if all (== E.SymbolicExact) (E.predProvenance p)
          then go (k-1) (E.predBits p) else Nothing
fmt :: Maybe Ring -> String
fmt = maybe "ABSTAIN" render

main :: IO ()
main = do
  args <- getArgs
  case args of
    ["fixtures"] -> do
      forM_ [0..7] $ \i -> let s = T.bits 3 i in row [show i,render s,render (E.caStep 90 s)]
    ["queries"] -> forM_ [(w,x,h) | w <- [5,7::Int], x <- [0..2^w-1::Int], h <- [1,3,5::Int]] $ \(w,x,h) ->
      row [intercalate "_" ["Q",show w,show x,show h],show w,show x,show h]
    ["predict",training,q] -> do
      e <- loadTraining training
      qs <- queries q
      forM_ qs $ \(i,w,x,h) -> do
        let s = bits w (show x)
        row [i,fmt (prediction e s h),fmt (prediction (E.emptyEngine 3) s h),render s]
    ["reference",q] -> do
      qs <- queries q
      forM_ qs $ \(i,w,x,h) -> do
        let s = T.bits w x
            p = S.poly w (toInteger h) s
        unless (p == T.jump (toInteger h) s && p == iterate (E.caStep 90) s !! h) (error "reference mismatch")
        row [i,render p]
    ["controls"] -> do
      forM_ [5,7] $ \w -> do
        let ss = map (T.bits w) [0..2^w-1]
            t = S.poly w 1
            fibers = group (sort (map t ss))
        forM_ (zip [0::Int ..] ss) $ \(i,s) -> do
          unless (E.caStep 204 s == s && E.caStep 240 (E.caStep 170 s) == s) (error "identity/inverse")
          unless (t s == t (map (1-) s)) (error "complement")
          row ["IDENTITY_INVERSE_COLLISION",show w,show i,render (E.caStep 204 s),render (E.caStep 240 (E.caStep 170 s)),render (t s)]
        row ["INFORMATION",show w,show (length ss),show (length fibers),show (length (head fibers))]
        unless (all ((==2).length) fibers) (error "nonuniform fibers")
        forM_ (zip [0::Int ..] ss) $ \(i,y) -> do
          let starts = [s | s <- ss, head s == 0, S.poly w 3 s == y]
              without = [s | s <- ss, head s == 0]
          forM_ starts $ \s -> unless (last (scanl (\x _ -> E.caStep 90 x) s [1..3::Int]) == y) (error "boundary")
          row ["BOUNDARY",show w,show i,show (length without),show (length starts),intercalate "," (map render starts)]
      let phase = 89 % 2462 :: Rational
      row ["PHASE_CONTROL",show (phase /= phase),show ((0 % 1) /= phase)]
      let anchor = const (0::Rational); disturb = const (1::Rational); theta = anchor (7::Int)
      row ["ANCHOR_CONTROL",show (id theta==0),show (disturb theta==0)]
      row ["EXPERIENTIAL_MAPPING","ABSTAIN"]
    _ -> error "usage: fixtures|queries|predict TRAIN QUERIES|reference QUERIES|controls"
