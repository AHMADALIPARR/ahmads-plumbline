-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module GenerationReference (main) where
import qualified Main as CA
import qualified Liquid.GameOfLifeBinder as Life
import qualified Shadow as Q
import qualified Pueir.ExactAlgebra as E
import Data.Bits (testBit)
import Data.List (intercalate,isPrefixOf)
import Control.Monad (forM_,unless)
import System.Environment (getArgs)
import System.Exit (die)

scale :: Integer
scale=1000000
powBounds :: Integer -> (Integer,Integer)
powBounds=go scale scale where
  go lo hi 0=(lo,hi)
  go 0 1 _=(0,1)
  go lo hi f=go (lo*135335 `div` scale) ((hi*135336+scale-1) `div` scale) (f-1)
cooling :: Integer -> Integer -> [Integer]
cooling f margin = let (lo,hi)=powBounds f
                       tlo=100000+9*lo `div` 10
                       thi=100000+(9*hi+9) `div` 10
                       accept=margin>=4*thi
                   in [f,margin,tlo,thi,if accept then 100000 else 4294967295,if accept then 1 else 0]
coolingRows :: IO ()
coolingRows=forM_ [0..10000] $ \f -> forM_ [999999,1000000,3999999,4000000] $ \d ->
  putStrLn (intercalate "\t" (map show (cooling f d)))
frustrationRows :: IO ()
frustrationRows=forM_ [0..15::Int] $ \k -> do
  let spins=[testBit k i|i<-[0..3]];edges=[(0,1),(1,2),(2,3),(3,0)]
      f=length[()|(i,j)<-edges,spins!!i==spins!!j]
      energy=sum[if spins!!i==spins!!j then 1 else -1|(i,j)<-edges]
  unless(energy==2*f-4)(die "frustration sign identity")
  putStrLn(intercalate "\t" (map show [k,f,energy,-energy]))

bitstr :: [Bool] -> String
bitstr=map (\x -> if x then '1' else '0')
lifeTable :: [Bool]
lifeTable=[Life.stepCell a b c d e f g h i==1 | k<-[0..511::Int],
  let [a,b,c,d,e,f,g,h,i]=[fromEnum (testBit k j)|j<-[8,7..0]]]
ruleTable :: Int -> [Bool]
ruleTable r=map (CA.wolframRule r . CA.bits3) [0..7]
ringInit :: Int -> Int -> [Bool]
ringInit n k=[i==k|i<-[0..n-1]]
lifeInit :: Int -> [Bool]
lifeInit which=[case which of
  0 -> r `elem` [1,2] && c `elem` [1,2]
  1 -> c==2 && r `elem` [1,2,3]
  _ -> (r,c) `elem` [(0,1),(1,2),(2,0),(2,1),(2,2)]
  |r<-[0..4::Int],c<-[0..4::Int]]
lifeStep :: [Bool] -> [Bool]
lifeStep=map (==1).Life.dexStepFlat 5.map fromEnum
row :: String -> String -> Int -> Int -> Int -> [Bool] -> [Bool] -> [[Bool]] -> IO ()
row name mode w h workers table initGrid gs =
  putStrLn (intercalate "\t" [name,mode,show w,show h,show workers,bitstr table,bitstr initGrid,intercalate ";"(map bitstr gs)])
cases :: IO ()
cases=do
  forM_ [0..255] $ \r -> do
    let initial=ringInit 11 4
    row ("local-rule-"++show r) "ring" 11 1 1 (ruleTable r) initial (tail(CA.runCA 1 r initial))
  forM_ [30,90] $ \r -> do
    let initial=ringInit 11 4; large=ringInit 1024 512
    row ("dex-ring-"++show r) "ring" 11 1 1 (ruleTable r) initial (tail(CA.runCA 5 r initial))
    row ("block-ring-"++show r) "ring" 1024 1 32 (ruleTable r) large (tail(CA.runCA 6 r large))
  forM_ [0..2] $ \k -> do
    let initial=lifeInit k
    row ("dex-life-"++show k) "life" 5 5 1 lifeTable initial (tail(take 5(iterate lifeStep initial)))

-- Parse the actual boolean Dex traces, not the source's expected files.
dexRows :: FilePath -> IO [[Bool]]
dexRows f = do
  s<-readFile f
  pure [map (=="True") (filter (`elem` ["True","False"]) (words(map (\c->if c `elem` "[],()" then ' ' else c) l))) |
    l<-lines s, "> " `isPrefixOf` l]
verifyDex :: FilePath -> IO ()
verifyDex path=do
  ca<-dexRows(path++"/CAReconcile.out")
  life<-dexRows(path++"/Life2D.out")
  local<-dexRows(path++"/Life512.out")
  let ec=[ruleTable 30,ruleTable 30,ruleTable 90,ruleTable 90,
          concat(CA.runCA 5 30 (ringInit 11 4)),concat(CA.runCA 5 90 (ringInit 11 4))]
      el=[concat(take 5(iterate lifeStep(lifeInit k)))|k<-[0..2]]
  unless(ca==ec && life==el && local==[lifeTable]) (die "Dex/Haskell generation or truth table divergence")
  putStrLn("DEX_HASKELL_CA_BITS="++show(sum(map length(ca++life++local))))

shadowReceipt :: FilePath -> IO ()
shadowReceipt path=do
  qasm<-readFile path
  ops<-either die pure (Q.parseQasm qasm)
  unless(ops==Q.expected) (die "shadow QASM changed")
  initial<-either die pure(Q.runExact (Q.basis 0) Q.mirror)
  final<-either die pure(Q.runExact initial Q.shadow)
  probs<-either die pure(Q.probabilities final)
  unless(Q.normSq final==E.qOne && Q.runExact final Q.shadow==Right initial &&
         all(\k->Q.runExact (Q.basis k) (Q.shadow++Q.shadow)==Right(Q.basis k))[0..3]) (die "shadow exact involution failed")
  putStrLn "SHADOW_EXACT_LOCAL_TRANSITION_V1"
  putStrLn(show initial)
  putStrLn(show final)
  putStrLn(show probs)
main :: IO ()
main=do
  args<-getArgs
  case args of
    ["cooling"]->coolingRows
    ["frustration"]->frustrationRows
    ["cases"]->cases
    ["verify-dex",p]->verifyDex p
    ["shadow",p]->shadowReceipt p
    _->die "usage: generation-reference cooling|cases|verify-dex DIR|shadow QASM"
