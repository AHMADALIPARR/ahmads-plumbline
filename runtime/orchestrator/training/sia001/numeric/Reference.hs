-- SPDX-License-Identifier: AGPL-3.0-only OR LicenseRef-SnapKitty-Opaque-1.0
-- Independent finite reference; no claim about experiential phenomena.
module Main where
import qualified AlgebraicTokenProjection as A
import qualified InformationReference as I
import Data.Bits (testBit)
import Data.Char (chr)
import Data.List (intercalate)
import Numeric (showFFloat)
import System.Environment (getArgs)
import Control.Monad (unless)
import System.Exit (die)

tab :: [String] -> String
tab = intercalate "\t"
numBQN :: Double -> String
numBQN x = showFFloat Nothing x ""
vec :: [String] -> String
vec = intercalate "‿"
check :: Bool -> String -> IO ()
check p msg = unless p (die msg)

entropy :: [Double] -> Double
entropy = either error id . I.entropyBits . map toRational
kl :: [Double] -> [Double] -> Double
kl p q=either error id (I.klBits (map toRational p) (map toRational q))
jointMI :: [Double] -> Double
jointMI=either error id . I.jointMIBits2 . map toRational

parityRows :: [[Integer]]
parityRows = [[fromIntegral n,fromIntegral x,initSig,postSig,if initSig==postSig then 1 else 0]
  |n<-[0..7::Int],x<-[0..255::Int],
   let t=[fromEnum(testBit x i)|i<-[0..7]],
   let (before,postSig,_)=either error id (I.scalarProjectionParity (toInteger n) (map toInteger t)),let initSig=before]
parityProbes :: [String]
parityProbes = [let t="(2‿2‿2⥊"++vec [show(fromEnum(testBit (fromInteger x::Int) i))|i<-[0..7]]++")"
                    num=show n
                in "•Show "++num++"‿"++show x++"‿(CohomologySig "++t++")‿(CohomologySig ("++num++" TempProject "++t++"))‿("++num++" InvariantPreserved "++t++")"
               |[n,x,_,_,_]<-parityRows]

probs :: Int -> [Double]
probs n=[fromIntegral n/16,fromIntegral(16-n)/16]
infoPairs :: [(Int,Int)]
infoPairs=[(p,q)|p<-[1..15],q<-[1..15]]
infoRows :: [[String]]
infoRows=[[show p,show q,show(entropy (probs p)),show(kl (probs p) (probs q)),"0","0"]
          |(p,q)<-infoPairs]
infoProbes :: [String]
infoProbes=[let a="("++vec(map numBQN(probs p))++")";b="("++vec(map numBQN(probs q))++")"
            in "•Show "++show p++"‿"++show q++"‿(Entropy "++a++")‿("++a++" KLDivergence "++b++")‿("++a++" MutualInfo "++b++")‿("++a++" ExtractObstruction "++b++")"
           |(p,q)<-infoPairs]
lossRows :: [[String]]
lossRows=[[show a,show b,show (fromEnum (abs(a-b)*2462>89*64))]
          |a<-[0..4::Int],b<-[0..4]]
lossProbes :: [String]
lossProbes=["•Show "++a++"‿"++b++"‿(("++numBQN(fromIntegral(read a::Int)/64::Double)++"‿"++numBQN(fromIntegral(read b::Int)/64::Double)++") EvaluateFunctorLoss 2)"
           |[a,b,_]<-lossRows]

-- Graph rank E - V + C for a fixed 3-vertex undirected graph.
betti :: [Bool] -> Int
betti edges =
  let es=[(u,v)|((u,v),e)<-zip ([(0,1),(1,2),(2,0)] :: [(Int,Int)]) edges,e]
      next seen=[v|u<-seen,v<-[0..2],(u,v)`elem`es||(v,u)`elem`es]
      reachable seen=let ext=filter (\x->x`elem`seen||x`elem`next seen) [0..2]
                     in if ext==seen then seen else reachable ext
      components=length [i|i<-[0..2],i==minimum(reachable [i])]
  in length es -3+components
graphCheck :: IO ()
graphCheck = mapM_ (\(t,x)->do
  let edges=[testBit x i|i<-[0..2]]
      projected=if t<2 then edges else take 2 edges++[False]
      reference y=fromEnum(and y)
  check(betti edges==reference edges&&betti projected==reference projected) "graph rank mismatch"
  putStrLn(tab(map show [t,x,betti edges,betti projected]))
  ) [(t,x)|t<-[0..7::Int],x<-[0..7]]

refMul :: Integer -> A.Gaussian -> A.Gaussian -> A.Gaussian
refMul q (A.G a b) (A.G c d)=uncurry A.G (either error id (I.quadraticMul q (-1) (a,b) (c,d)))
arithmetic :: IO ()
arithmetic = do
  check A.complexExample "complex example"
  mapM_ (\q -> do
    let values=[-q-1,-1,0,1,2,q-1,q,q+1]
        pairs=[A.G a b|a<-values,b<-values]
    mapM_ (\(x,y)->check(A.mulGaussianMod q x y==refMul q x y) "Gaussian product mismatch")
      [(x,y)|x<-pairs,y<-pairs]
    putStrLn(tab ["GAUSSIAN",show q,show(length pairs^ (2::Int))])) [2462,2147483647]
  let x=A.G 2 0;y=A.G 1231 0
  check(A.mulGaussianMod 2462 x y==A.G 0 0) "zero-divisor witness"
  putStrLn "QUOTIENT_RING_ZERO_DIVISOR\t2\t1231\t2462"
  let a=[chr 0,chr 257];b=[chr 1,chr 0]
  check(a/=b&&A.encodeToken a==A.encodeToken b) "encoder witness"
  putStrLn(tab ["UNICODE_ENCODING_COLLISION","0,257","1,0",show(A.encodeToken a)])
  check(A.smashTokens ["A","B"]==A.smashTokens ["B","A"]) "fold order witness"
  putStrLn "TOKEN_SUM_ORDER_COLLISION\tA,B\tB,A"
  mapM_ (\v->check(A.smash 32 (A.Embedding v (v*v))==A.Embedding 0 0) "fuel failure") [0..255]
  putStrLn "BOUNDED_LATCH\t256"
apiCheck :: IO ()
apiCheck = do
  let bad (Left _) = True
      bad _ = False
      eq x y = abs(x-y)<1e-12
  check (bad(I.scalarProjectionParity (-1) [1]) && bad(I.scalarProjectionParity 1 [])
       && bad(I.scalarProjectionParity 2 [1,-1]) && bad(I.quadraticMul 0 2 (1,1) (1,1))
       && bad(I.entropyBits []) && bad(I.entropyBits [1,1])
       && bad(I.entropyBits [(-1),2]) && bad(I.klBits [1,0] [0,1])
       && bad(I.klBits [1] [1/2,1/2]) && bad(I.jointMIBits2 [1/2,1/2])) "API malformed inputs"
  check (either (const False) (eq 0) (I.entropyBits [0,1])
       && either (const False) (eq 0) (I.klBits [0,1] [0,1])
       && either (const False) (eq 1) (I.jointMIBits2 [1/2,0,0,1/2])) "API support controls"
  putStrLn "API_REJECTED\t10"
  putStrLn "API_ZERO_SUPPORT\t3"
  let reference q d (a,b) (c,e)=
        let coefficients=[sum [x*y|(i,x)<-zip [0::Int ..] [a,b],(j,y)<-zip [0::Int ..] [c,e],i+j==k]|k<-[0..2]]
        in ((coefficients!!0+d*(coefficients!!2))`mod`q,(coefficients!!1)`mod`q)
  mapM_ (\q -> mapM_ (\d -> do
    let ring=[(a,b)|a<-[0..q-1],b<-[0..q-1]]
    mapM_ (\(x,y)->check(I.quadraticMul q d x y==Right(reference q d x y)) "quadratic coefficient reduction")
      [(x,y)|x<-ring,y<-ring]
    putStrLn(tab["QUADRATIC",show q,show d,show(length ring^(2::Int))])) [-1,2]) [3,5]
ringPairs :: Integer -> [(Integer,Integer)]
ringPairs q=[(0,0),(1,0),(0,1),(2,3),(-1,2),(q-1,q-2),(q+1,-q-1),(q-1,0)]
ringInputs :: [(Integer,Integer,(Integer,Integer),(Integer,Integer))]
ringInputs=[(q,d,a,b)|q<-[2462,2147483647],d<-[-1,5],a<-ringPairs q,b<-ringPairs q]
pairKG :: (Integer,Integer) -> String
pairKG(a,b)="["++show a++" "++show b++"]"
klongProbes :: IO ()
klongProbes=do
  mapM_ (\(q,d,a,b)->do
    putStrLn("Q::"++show q)
    putStrLn(".p(bmul("++pairKG a++";"++pairKG b++";"++show d++"))")) ringInputs
  mapM_ (\(q,a,b)->do
    putStrLn("Q::"++show q)
    putStrLn(".p(badd("++pairKG a++";"++pairKG b++"))")
    putStrLn(".p(bsub("++pairKG a++";"++pairKG b++"))"))
    [(q,a,b)|q<-[2462,2147483647],a<-ringPairs q,b<-ringPairs q]
  putStrLn ".x(0)"
klongRef :: IO ()
klongRef=do
  mapM_ (\(q,d,a,b)->let (x,y)=either error id(I.quadraticMul q d a b) in putStrLn(tab[show x,show y])) ringInputs
  mapM_ (\(q,(a,b),(c,d))->mapM_ (putStrLn.tab.map (show . (`mod` q))) [[a+c,b+d],[a-c,b-d]])
    [(q,a,b)|q<-[2462,2147483647],a<-ringPairs q,b<-ringPairs q]
precisionInputs :: [(Integer,Integer)]
precisionInputs=[(a,b)|a<-[0,1,32767,65535,65536,2147483645,2147483646],b<-[0,1,32767,65535,65536,2147483645,2147483646]]
precisionRef :: IO ()
precisionRef=mapM_ (\(a,b)->let (r,_)=either error id(I.quadraticMul 2147483647 (-1) (a,0)(b,0))
                           in putStrLn(tab[show a,show b,show r])) precisionInputs
precisionProbes :: IO ()
precisionProbes=mapM_ (\(a,b)->putStrLn("•Show "++show a++"‿"++show b++"‿(q | "++show a++" × "++show b++")‿("++show a++" SafeMul "++show b++")")) precisionInputs
main :: IO ()
main = do
  args<-getArgs
  case args of
    ["parity-ref"]->mapM_(putStrLn.tab.map show) parityRows
    ["parity-probes"]->mapM_ putStrLn parityProbes
    ["info-ref"]->mapM_(putStrLn.tab) infoRows
    ["info-probes"]->mapM_ putStrLn infoProbes
    ["loss-ref"]->mapM_(putStrLn.tab) lossRows
    ["loss-probes"]->mapM_ putStrLn lossProbes
    ["joint"]->do
      let i=[0.25,0.25,0.25,0.25];c=[0.375,0.125,0.125,0.375]
      check(jointMI i==0&&jointMI c>0.18&&jointMI c<0.20) "joint control"
      putStrLn(tab ["INDEPENDENT_JOINT_MI",show(jointMI i)])
      putStrLn(tab ["CORRELATED_JOINT_MI",show(jointMI c)])
    ["graph"]->graphCheck
    ["arithmetic"]->arithmetic
    ["api"]->apiCheck
    ["klong-ref"]->klongRef
    ["klong-probes"]->klongProbes
    ["precision-ref"]->precisionRef
    ["precision-probes"]->precisionProbes
    _ -> die "unknown mode"
