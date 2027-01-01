-- SPDX-License-Identifier: AGPL-3.0-only
module Main where
import Data.Ratio ((%))
import Data.List (intercalate, transpose)
import System.Environment (getArgs)
import Control.Monad (unless)
import System.Exit (die)

type Matrix = [[Rational]]
tags :: [String]
tags=["brownian","drift","variance","matched","mismatch"]
split :: Char -> String -> [String]
split c s = case break (==c) s of
  (x,[]) -> [x]
  (x,_:rest) -> x:split c rest
decimal :: String -> Rational
decimal s = let (sign,rest) = if take 1 s=="-" then (-1,drop 1 s) else (1,s)
                (mant,expo) = break (`elem` "eE") rest
                e=if null expo then 0 else read (drop 1 expo) :: Int
                (a,b)=break (=='.') mant
                frac=drop 1 b
                n=read (a++frac) :: Integer
            in fromInteger sign * (n % (10^length frac)) * (10^^e)
readMat :: FilePath -> IO Matrix
readMat p = map (map decimal . split ',') . lines <$> readFile p
require :: Bool -> String -> IO ()
require cond msg = unless cond (die msg)
avg :: [Rational] -> Rational
avg xs=sum xs / fromIntegral (length xs)
sq :: Rational -> Rational
sq x=x*x
zs :: [Rational] -> Rational -> Double
zs xs m0 = let n=fromIntegral (length xs)
               m=avg xs
               var=sum [sq (x-m)|x<-xs] / (n-1)
           in fromRational (m-m0) / sqrt (fromRational (var/n))
records :: Matrix -> Matrix -> [[Rational]]
records dw l = zipWith one dw l where
  one d ll=let pre=init (scanl (+) 0 d)
               w=sum d; qv=sum (map sq d)
               s=sum(zipWith (*) ll d)
               s2=sum(zipWith (*) pre d)
               x=map (*8) d
           in if sq w-qv/=2*s2 then error "discrete Ito identity failed"
              else [w,qv,s,s2,avg (map sq x),avg (map (sq.sq) x)]++pre
summary :: Rational -> [[Rational]] -> [Double]
summary t p = let cols=transpose p
                  w=cols!!0
                  v=cols!!1
                  s=cols!!2
                  s2=cols!!3
                  m2=avg(cols!!4)
                  m4=avg(cols!!5)
              in [fromRational(avg v),zs w 0,zs (map sq w) t,zs s 0,zs s2 0,fromRational(m4/sq m2)]
fmt :: Rational -> String
fmt = show . (fromRational :: Rational -> Double)
tab :: [String] -> String
tab=intercalate "\t"
main :: IO ()
main = do
  args <- getArgs
  case args of
    [dir,prefix,nn,kk] -> do
      let n=read nn :: Int
          k=read kk :: Int
          t=fromIntegral k/64
          file tag suffix=dir++"/"++prefix++"/"++tag++suffix++".csv"
          valid a=length a==n && all ((==k).length) a
          binary op a b=zipWith(zipWith op) a b
      dw <- mapM (\tag->readMat(file tag "_dW")) tags
      ls <- mapM (\tag->readMat(file tag "_L")) tags
      dy <- readMat(file "dY" "")
      require (all valid (dy:dw++ls)) "shape mismatch"
      require (all (==head ls) ls) "filter mismatch"
      let [brown,drift,var,matched,mismatch]=dw
          l=head ls
      require (matched==brown && dy==binary (+) brown (map(map (/32)) l)
             && matched==binary (-) dy (map(map (/32)) l)
             && mismatch==binary (-) dy (map(map (/64)) l)
             && drift==map(map (+3/128)) brown
             && var==map(map (*2)) brown) "innovation fixture identity"
      let ps=zipWith records dw ls
      require (all (\r->r!!1>=0) (concat ps)) "quadratic variation negative"
      writeFile (dir++"/"++prefix++"-paths-hs.tsv") $ unlines
        [tab(tag:show i:map fmt r)|(tag,p)<-zip tags ps,(i,r)<-zip [1::Int ..] p]
      writeFile (dir++"/"++prefix++"-summary-hs.tsv") $ unlines
        [tab(tag:map show(summary t p))|(tag,p)<-zip tags ps]
    _ -> die "usage: Reference ROOT PREFIX PATHS STEPS"
