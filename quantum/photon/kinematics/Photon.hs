-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where

import Control.Monad (unless)
import Data.Char (isDigit)
import Data.List (nub)
import System.Environment (getArgs)
import System.Exit (die)
import Text.Printf (printf)

data Photon = Photon !Double !Double !Double deriving (Show)
data Measurement = Measurement !Double !Double deriving (Show)
data Event = Event !String !String !Photon !Photon !Double ![Measurement]

finite :: Double -> Bool
finite x = not (isNaN x || isInfinite x)

split :: Char -> String -> [String]
split d s = case break (== d) s of
  (a, []) -> [a]
  (a, _:b) -> a : split d b

-- CSV schema is the CERN 5209 numeric record format, not generic quoted CSV.
decimal :: String -> Either String Measurement
decimal s =
  let t = case s of ('-':xs) -> xs; _ -> s
      parts = split '.' t
      digits x = not (null x) && all isDigit x
      precise = case parts of
        [a] -> if digits a then Just 0 else Nothing
        [a,b] -> if digits a && digits b then Just (length b) else Nothing
        _ -> Nothing
  in case (precise, reads s) of
       (Just n, [(x,"")]) | finite x -> Right (Measurement x (0.5 * 10 ** negate (fromIntegral n)))
       _ -> Left ("invalid decimal: " ++ s)

parse :: String -> Either String Event
parse row = case split ',' row of
  [run,ev,pt1,e1,p1,pt2,e2,p2,m] | all valid [run,ev] -> do
    ms <- mapM decimal [pt1,e1,p1,pt2,e2,p2,m]
    case ms of
      [Measurement a _,Measurement b _,Measurement c _,Measurement d _,Measurement e _,Measurement f _,Measurement ref _]
        | a > 0 && d > 0 && ref >= 0 && abs b <= 10 && abs e <= 10 && abs c <= 4 && abs f <= 4 ->
           Right (Event run ev (Photon a b c) (Photon d e f) ref ms)
      _ -> Left "out-of-domain photon record"
  _ -> Left "invalid photon schema"
  where valid x = not (null x) && all isDigit x

-- Stable equivalent of 2 pT1 pT2 (cosh deltaEta - cos deltaPhi).
mass :: Photon -> Photon -> Double
mass (Photon a b c) (Photon d e f) =
  2 * sqrt (a*d * (sinh ((b-e)/2)^ (2::Int) + sin ((c-f)/2)^ (2::Int)))

observables :: Photon -> Photon -> (Double,Double,Double,Double)
observables (Photon a b c) (Photon d e f) =
  let ea = a * cosh b; eb = d * cosh e
      cosOpening = tanh b * tanh e + cos (c-f)/(cosh b * cosh e)
  in (ea,eb,cosOpening,min ea eb / max ea eb)

-- Conditional enclosure for round-to-nearest at the printed decimal precision.
-- sin is 1-Lipschitz; sinh(abs x) is monotone on nonnegative x.
bounds :: [Measurement] -> (Double,Double)
bounds [Measurement p dp,Measurement e de,Measurement f df,
        Measurement q dq,Measurement g dg,Measurement h dh,Measurement _ _] =
  let x = abs (e-g)/2; dx = (de+dg)/2
      y = abs (sin ((f-h)/2)); dy = (df+dh)/2
      lo = (sinh (max 0 (x-dx)))^(2::Int) + (max 0 (y-dy))^(2::Int)
      hi = (sinh (x+dx))^(2::Int) + (min 1 (y+dy))^(2::Int)
  in (2*sqrt (max 0 (p-dp)*max 0 (q-dq)*lo), 2*sqrt ((p+dp)*(q+dq)*hi))
bounds _ = error "internal measurement arity"

close :: Double -> Double -> Bool
close x y = finite x && finite y && abs(x-y) <= 1e-9 * max 1 (max (abs x) (abs y))

controls :: Bool
controls =
  let a=Photon 50 0 0; b=Photon 50 0 pi
      c=Photon 30 0.4 0.7; d=Photon 60 (-0.2) (-2)
      rotate (Photon p e f) = Photon p e (f+0.75)
      boost (Photon p e f) = Photon p (e+1) f
      scale (Photon p e f) = Photon (2*p) e f
  in and [close (mass a b) 100, close (mass a a) 0,
          close (mass c d) (mass d c),
          close (mass c d) (mass (rotate c) (rotate d)),
          close (mass c d) (mass (boost c) (boost d)),
          close (2*mass c d) (mass (scale c) (scale d))]

main :: IO ()
main = do
  args <- getArgs
  path <- case args of [p] -> pure p; _ -> die "usage: photon-hs FILE.csv"
  unless controls (die "kinematics controls failed")
  contents <- readFile path
  events <- case lines contents of
    ("Run,Event,pt1,eta1,phi1,pt2,eta2,phi2,M":rows) | not (null rows) -> either die pure (mapM parse rows)
    _ -> die "unexpected CSV header or empty dataset"
  let ids = [(r,e) | Event r e _ _ _ _ <- events]
  unless (length ids == length (nub ids)) (die "duplicate event")
  putStrLn "run\tevent\tmass_GeV\tlisted_GeV\tabsolute_residual_GeV\trounding_low_GeV\trounding_high_GeV\twithin_conditional_rounding\tenergy1_GeV\tenergy2_GeV\tcos_opening\tenergy_ratio_min_over_max"
  mapM_ (\(Event r e a b ref ms) -> do
    let m = mass a b; (lo,hi) = bounds ms
        Measurement _ dr = last ms
        ok = ref+dr >= lo && ref-dr <= hi
        (ea,eb,cosOpening,ratio) = observables a b
    unless (all finite [m,lo,hi,ea,eb,cosOpening,ratio] && abs cosOpening <= 1+1e-12 && ratio > 0 && ratio <= 1) (die "invalid observables")
    printf "%s\t%s\t%.12f\t%.12f\t%.12f\t%.12f\t%.12f\t%s\t%.12f\t%.12f\t%.12f\t%.12f\n" r e m ref (abs(m-ref)) lo hi (if ok then "YES" else "NO") ea eb cosOpening ratio) events
