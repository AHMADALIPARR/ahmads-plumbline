-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Validation (main) where

import qualified Main as K
import OmegaResonance (phiApprox,phiPower,phiSub,phiOne,phiAdd,phiMul)
import Control.Monad (unless)
import Data.List (nub,foldl')
import System.Environment (getArgs)
import System.Exit (die)
import Text.Printf (printf)

data Row = Row { identity :: (String,String,String), kind :: String, splitName :: String,
                 fileName :: String, first :: K.Photon, second :: K.Photon,
                 errors :: (Double,Double), weight :: Double, rootMass :: Double, rootRatio :: Double,
                 trigger85 :: Maybe Bool }
center :: Double
center = phiApprox (phiSub (phiPower 1) phiOne)

finite :: Double -> Bool
finite = K.finite

number :: String -> Either String Double
number s = case reads s of
  [(x,"")] | finite x -> Right x
  _ -> Left ("invalid numeric field: " ++ s)

parseRow :: String -> Either String Row
parseRow s = case K.split '\t' s of
  [dataset,splitName',uri,_,r,l,e,p1,h1,f1,er1,p2,h2,f2,er2,c1,c2,w,m,q,t,_,_]
    | dataset `elem` ["CMS30554","CMS34121"] && splitName' `elem` ["development","heldout"] -> do
      xs <- mapM number [p1,h1,f1,er1,p2,h2,f2,er2,c1,c2,w,m,q]
      case xs of
        [a,b,c,d,f,g,h,i,k,j,w',m',q']
          | a>=75 && f>=75 && a>=f && d>=0 && i>=0 && k>=2 && j>=2 &&
            abs b<2.5 && abs g<2.5 && not (gap b||gap g) &&
            m'>=150 && m'<500 && q'>0 && q'<=1 &&
            w'/=0 && (dataset/="CMS30554"||w'==1) ->
            Right (Row (r,l,e) dataset splitName' uri (K.Photon a b c) (K.Photon f g h) (d,i) w' m' q' (case t of "1"->Just True;"0"->Just False;_->Nothing))
        _ -> Left "selected-event invariant failed"
  _ -> Left "invalid event TSV"
  where gap x = abs x>1.4442 && abs x<1.566

pt :: K.Photon -> Double
pt (K.Photon x _ _) = x
ratio :: K.Photon -> K.Photon -> Double
ratio a b = min (pt a) (pt b) / max (pt a) (pt b)

window :: Double -> Double -> Bool
window c q = q >= c-0.02 && q < c+0.02
primary :: Double -> Bool
primary q = abs (q-center)<0.02

-- Signed-weight shape estimate; never invoke as a calibrated SM test.
fraction :: [(Double,Bool)] -> Maybe (Double,Double)
fraction xs =
  let (sw,sy)=foldl' (\(a,b) (w,y)->(a+w,b+if y then w else 0)) (0,0) xs
      p=sy/sw
      v=sum [w*w*((if y then 1 else 0)-p)^ (2::Int) | (w,y)<-xs]/(sw*sw)
  in if null xs || sw<=0 || not (finite p && finite v) || p<0 || p>1 then Nothing else Just (p,sqrt v)

varied :: Double -> Row -> Maybe Double
varied sign row =
  let a=first row;b=second row;(ea,eb,_,_)=K.observables a b;(da,db)=errors row
      x=pt a*(1+sign*da/ea);y=pt b*(1-sign*db/eb)
  in if x>0 && y>0 && finite x && finite y then Just (min x y/max x y) else Nothing

emit :: String -> [(Double,Bool)] -> IO ()
emit key xs = case fraction xs of
  Nothing -> putStrLn (key++"\tUNAVAILABLE\tUNAVAILABLE")
  Just (p,se) -> printf "%s\t%.12f\t%.12f\n" key p se

main :: IO ()
main = do
  let exactCenter = phiSub (phiPower 1) phiOne
  unless (phiAdd (phiMul exactCenter exactCenter) exactCenter == phiOne) (die "reciprocal-root identity failed")
  args <- getArgs
  case args of
    ["--self-test"] -> do
      let a=K.Photon 150 0 0; b=K.Photon 100 0 pi
          fixture=Row ("0","0","0") "SYNTHETIC" "development" "none" a b (1,1) 1 (K.mass a b) (ratio a b) Nothing
          signed = fraction [(2,True),(-1,True),(3,False)]
      unless (K.close (ratio a b) (2/3) && primary center && not (primary (center+0.03)) &&
        window (center-0.08) (center-0.08) &&
        maybe False (\(p,_) -> K.close p 0.25) signed &&
        fraction [(1,True),(-1,False)]==Nothing &&
        maybe False (< ratio a b) (varied 1 fixture))
        (die "synthetic validation control failed")
      unless (binomial 2 0.5==[0.25,0.5,0.25] && K.close (sum (binomial 600 0.03)) 1 && all (>=0) (binomial 5123 0.05)) (die "binomial planning control failed")
      putStrLn "SYNTHETIC_VALIDATION_CONTROLS=10/10"
    [p] -> analyze False p
    ["--development",p] -> analyze True p
    ["--power",p] -> case number p of
      Right p0 | p0>0 && p0<0.9 -> powerPlan p0
      _ -> die "invalid prompt fraction"
    _ -> die "usage: photon-validation selected.tsv | --self-test"

analyze :: Bool -> FilePath -> IO ()
analyze pooled path = do
  contents <- readFile path
  rows <- case lines contents of
    (h:rs) | take 7 (K.split '\t' h)==["dataset","split","file","entry","run","lumi","event"] && not (null rs) -> either die pure (mapM parseRow rs)
    _ -> die "empty or invalid selected TSV"
  let a=head rows; identities=map identity rows
  unless (all (\r -> kind r==kind a && splitName r==splitName a && (pooled || fileName r==fileName a)) rows && length (nub identities)==length rows) (die "mixed batch or duplicate event")
  unless (not pooled || splitName a=="development") (die "pooled analysis restricted to development")
  unless (all (\r -> K.close (rootMass r) (K.mass (first r) (second r)) && K.close (rootRatio r) (ratio (first r) (second r))) rows) (die "ROOT/native kinematic disagreement")
  printf "center\t%.12f\n" center
  printf "events\t%d\n" (length rows)
  printf "root_parity\t%d/%d\n" (2*length rows) (2*length rows)
  printf "weight_sum\t%.12f\n" (sum (map weight rows))
  printf "negative_weights\t%d\n" (length (filter ((<0).weight) rows))
  let sw=sum(map weight rows); sw2=sum[weight r * weight r|r<-rows]
  printf "effective_weighted_events\t%.12f\n" (sw*sw/sw2)
  if kind a=="CMS30554" then do
    let n=fromIntegral(length rows)::Double
        hits=length [r|r<-rows,primary(ratio(first r)(second r))]
        p=fromIntegral hits/n; z=1.959963984540054
        z2=z*z; denom=1+z2/n; mid=(p+z2/(2*n))/denom
        radius=z*sqrt(p*(1-p)/n+z2/(4*n*n))/denom
    printf "collision_target_hits\t%d\n" hits
    printf "collision_target_wilson95\t%.12f\t%.12f\n" (max 0 (mid-radius)) (min 1 (mid+radius))
  else pure ()
  let ratios = [(weight r,ratio (first r) (second r))|r<-rows]
  putStrLn "control\tweighted_fraction\tdescriptive_se"
  emit "target" [(w,primary q)|(w,q)<-ratios]
  emit "off_low" [(w,window (center-0.08) q)|(w,q)<-ratios]
  emit "off_high" [(w,window (center+0.08) q)|(w,q)<-ratios]
  emit "momentum_75_to_100" [(weight r,primary (ratio (first r) (second r)))|r<-rows,pt (second r)<100]
  emit "momentum_ge_100" [(weight r,primary (ratio (first r) (second r)))|r<-rows,pt (second r)>=100]
  emit "trigger85_ge_100" [(weight r,primary (ratio (first r) (second r)))|r<-rows,pt (second r)>=100,trigger85 r==Just True]
  emit "energyErr_opposite_plus" [(weight r,primary q)|r<-rows,Just q<-[varied 1 r]]
  emit "energyErr_opposite_minus" [(weight r,primary q)|r<-rows,Just q<-[varied (-1) r]]
  if splitName a=="development" && length rows>1 then do
    let nullPairs=[(weight r, first r,second s)| (r,s)<-zip rows (tail rows++[head rows])]
        selected=[(w,ratio x y)|(w,x,y)<-nullPairs,let m=K.mass x y,m>=150,m<500]
    emit "cyclic_development_only" [(w,primary q)|(w,q)<-selected]
  else putStrLn "cyclic_development_only\tUNAVAILABLE\tUNAVAILABLE"
  putStrLn "SIGNIFICANCE=WITHHELD_FULL_BACKGROUND_AND_CALIBRATION"

-- Exact finite binomial model (floating evaluation of normalized recurrence).
-- Conditional planning only: assumes independent selected events and known p0.
binomial :: Int -> Double -> [Double]
binomial n p =
  let mode = min n (floor (fromIntegral (n+1)*p))
      down k v = if k==0 then [] else
        let x=v*fromIntegral k/fromIntegral (n-k+1)*(1-p)/p
        in x:down (k-1) x
      up k v = if k==n then [] else
        let x=v*fromIntegral (n-k)/fromIntegral (k+1)*p/(1-p)
        in x:up (k+1) x
      xs=reverse (down mode 1)++[1]++up mode 1
      total=sum xs
  in map (/total) xs


powerPlan :: Double -> IO ()
powerPlan p0 = do
  putStrLn "model\tIDEALIZED_KNOWN_PROMPT_FRACTION_ONLY"
  putStrLn "selected_n\tbackground_fraction\talternative_fraction\tcritical_hits\tactual_alpha\tpower\tmde80_absolute"
  mapM_ (\n -> do
    let tails=scanr (+) 0 (binomial n p0)
        k=length (takeWhile (>0.05) tails)
        powerAt p=sum(drop k(binomial n p))
        bisect lo hi 0 = (lo+hi)/2
        bisect lo hi steps =
          let mid=(lo+hi)/2
          in if powerAt mid>=0.8 then bisect lo mid (steps-1) else bisect mid hi (steps-1)
        mde=if k>n then "UNAVAILABLE" else printf "%.12f" (bisect p0 (1-1e-12) (40::Int)-p0)
    mapM_ (\delta -> do
      let p1=p0+delta
      if p1<1 then printf "%d\t%.12f\t%.12f\t%d\t%.12f\t%.12f\t%s\n" n p0 p1 k (tails!!k) (powerAt p1) (mde::String) else pure ())
      [0.02,0.05,0.10])
    [3,60,300,600,5123]
