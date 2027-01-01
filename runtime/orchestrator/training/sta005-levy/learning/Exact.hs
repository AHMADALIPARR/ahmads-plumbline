-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main where
import Data.Char (isDigit)
import Data.Bits ((.&.))
import Data.List (intercalate)
import Data.Ratio ((%), denominator, numerator)
import System.Environment (getArgs)
import System.Exit (die)
import Text.Read (readMaybe)

split :: Char -> String -> [String]
split c a = case break (==c) a of
  (x,[]) -> [x]
  (x,_:xs) -> x : split c xs
readInt :: String -> Integer
readInt s = maybe (error "invalid integer") id (readMaybe s)
rationalDecimal :: String -> Rational
rationalDecimal s = case split 'e' (map (\c -> if c=='E' then 'e' else c) s) of
  [m] -> mantissa m
  [m,e] -> mantissa m * (10 ^^ decimalExponent e)
  _ -> error "invalid decimal"
  where
    decimalExponent ('+':e) = readInt e
    decimalExponent e = readInt e
    mantissa ('-':m) = negate (mantissa m)
    mantissa ('+':m) = mantissa m
    mantissa m = case split '.' m of
      [a] | not (null a) && all isDigit a -> readInt a % 1
      [a,b] | not (null (a++b)) && all isDigit (a++b) -> readInt (a++b) % (10^length b)
      _ -> error "invalid mantissa"
type Mat = [[Rational]]
readMat :: String -> IO Mat
readMat p = do
  m <- map (map rationalDecimal . split ',') . lines <$> readFile p
  if length m==128 && all ((==64).length) m
    then pure m else die ("matrix shape mismatch: "++p)
qv :: [Rational] -> Rational
qv = sum . map (\x -> x*x)
preIntegral :: [Rational] -> Rational
preIntegral xs = sum (zipWith (*) (scanl (+) 0 xs) xs)
data Lab = Verified Bool | Unknown
render :: Lab -> String
render (Verified True)="TRUE"
render (Verified False)="FALSE"
render Unknown="INCONCLUSIVE"
truth :: Bool -> Lab
truth = Verified
row :: [String] -> IO ()
row = putStrLn . intercalate "\t"

-- Scope labels to finite synthetic matrices. No theorem is inferred from
-- approximate sample summaries. Both backend summaries must agree within
-- the numerical tolerance before the predeclared decision margin applies.
summary :: String -> IO [(String,[Double])]
summary path = do
  rs <- map (split '\t') . lines <$> readFile path
  let parse (tag:vs) | length vs==6 =
        let nums = map (\s -> maybe (error "invalid summary scalar") id (readMaybe s)) vs
        in if any (\v -> isNaN v || isInfinite v) nums then error "nonfinite diagnostic" else (tag,nums)
      parse _ = error "invalid summary schema"
  pure (map parse (filter (\r -> case r of t:_ -> t/="tag";[] -> False) rs))
dist :: Double -> Double -> Double -> Lab
dist observed target limit
  | abs (abs (observed-target)-limit)<=0.05 = Unknown
  | otherwise = truth (abs (observed-target)<limit)
signal :: Double -> Lab
signal observed
  | abs (abs observed-3)<=0.05 = Unknown
  | otherwise = truth (abs observed>3)
mean :: [Rational] -> Rational
mean xs = sum xs / fromIntegral (length xs)
zScore :: [Rational] -> Rational -> Double
zScore xs expected = fromRational (mean xs-expected) /
  sqrt (fromRational (sum (map (\x -> (x-mean xs)^(2::Int)) xs) /
                       (fromIntegral (length xs-1)*fromIntegral (length xs))))
diagnostic :: Mat -> Mat -> [Double]
diagnostic m l =
  let w=map sum m
      allX=concat m
      moment k=mean (map (^k) allX)
      s=map sum (zipWith (zipWith (*)) m l)
  in [fromRational (mean (map qv m)),zScore w 0,zScore (map (^(2::Int)) w) 1,
      zScore s 0,zScore (map preIntegral m) 0,fromRational (moment (4::Int)/(moment (2::Int)^(2::Int)))]
main :: IO ()
main = do
  args <- getArgs
  case args of
    [tasks,base,rfile,hfile,wfile] -> do
      let tags=["brownian","drift","variance","matched","mismatch"]
      ms <- traverse (\tag -> readMat (base++"/"++tag++"_dW.csv")) tags
      ls <- traverse (\tag -> readMat (base++"/"++tag++"_L.csv")) tags
      y <- readMat (base++"/dY.csv")
      let dyadic x=let n=denominator x in n>0 && (n .&. (n-1))==0
      if all dyadic (concatMap concat (y:ms++ls)) then pure () else die "non-dyadic raw input"
      rs <- summary rfile
      let [b,d,v,m,k]=ms
          [_,_,_,lm,_]=ls
          ds=zip tags (zipWith diagnostic ms ls)
          get tag i = case ([x| (t,x)<-rs,t==tag],[x| (t,x)<-ds,t==tag]) of
            ([r],[z]) | and (zipWith (\a c -> abs(a-c)<=1e-10*max 1 (abs a)) r z) -> z!!i
            _ -> error ("missing/duplicate/mismatched diagnostic "++tag)
          allMatch=all (\t -> get t 0>=0) tags
          lab ident=case ident of
            "LEVY_QV_SCALE4" -> truth (map qv v == map ((*4).qv) b)
            "LEVY_TERMINAL_SCALE2" -> truth (map sum v == map ((*2).sum) b)
            "LEVY_MATCHED_RESIDUAL" -> truth (m==b && m==zipWith (zipWith (\yi li -> yi-2*li/64)) y lm)
            "LEVY_DRIFT_QV_EXACT" -> truth (map qv d==map qv b)
            "LEVY_LEFT_ENDPOINT_IDENTITY" -> truth (all (\x -> 2*preIntegral x == sum x^ (2::Int)-qv x) (concat [b,d,v,m,k]))
            "LEVY_DRIFT_QV_NEAR1" -> dist (get "drift" 0) 1 0.2
            "LEVY_VARIANCE_QV_NEAR4" -> dist (get "variance" 0) 4 0.8
            "LEVY_DRIFT_TRANSFORM_SIGNAL" -> signal (get "drift" 3)
            "LEVY_MISMATCH_TRANSFORM_SIGNAL" -> signal (get "mismatch" 3)
            "LEVY_MATCHED_GAUSSIAN_THEOREM" -> Unknown
            "LEVY_CONTINUOUS_MARTINGALE" -> Unknown
            "LEVY_PHYSICAL_INNOVATION" -> Unknown
            "LEVY_BROWNIAN_PROOF" -> Unknown
            "LEVY_WORM_SKIP" -> Unknown
            _ -> error "unknown task"
      if allMatch then pure () else die "summary parity failed"
      writeFile hfile (unlines [intercalate "\t" (tag:map show ds0) | (tag,ds0)<-ds])
      let showQ q=show(numerator q)++"/"++show(denominator q)
          driftWitness=[intercalate "\t" ["DRIFT_QV_COUNTEREXAMPLE",show i,showQ (qv x),showQ (qv z)] | (i,(x,z))<-zip [1::Int ..] (zip b d),qv x/=qv z]
      writeFile wfile (unlines (take 1 driftWitness ++ [intercalate "\t" ["EXACT_PATHWISE_IDENTITY_RECORDS",show(length(concat ms))],intercalate "\t" ["DRIFT_QV_UNEQUAL_PATHS",show(length driftWitness)]]))
      mapM_ (\line -> let k0=takeWhile (/='\t') line in row [k0,render(lab k0)]) . lines =<< readFile tasks
    _ -> die "usage: exact TASKS RAW_MATRICES R_SUMMARY HASKELL_SUMMARY_OUTPUT WITNESS_OUTPUT"
