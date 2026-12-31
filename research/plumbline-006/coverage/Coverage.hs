-- SOVEREIGN LEVIATHAN NODE LICENSE
-- License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where

import Data.Bits (testBit)
import Data.Complex (Complex((:+)))
import Data.List (foldl', intercalate, transpose)
import Data.Ratio ((%))
import qualified Pueir.Elab as E
import qualified Pueir.ExactAlgebra as X
import Pueir.Types (TExpr(..))
import qualified Semantics as S
import qualified Quipper.Gates as G
import Liquid.GameOfLifeBinder (dexStepFlat)
import System.Exit (die)

check :: (Eq a, Show a) => String -> a -> a -> IO ()
check label expected actual
  | expected == actual = putStrLn (intercalate "\t" [label,"PASS",show actual])
  | otherwise = die (label ++ ": expected " ++ show expected ++ ", got " ++ show actual)

mat :: [[Rational]] -> [[TExpr]]
mat = map (map TRat)

-- Nonempty rings; this is the boundary convention of CAReconcile,
-- not a claimed boundary semantics for the original Fin subtraction.
neighborhood :: [a] -> Int -> [a]
neighborhood xs i = [xs !! (j `mod` length xs) | j <- [i-1..i+1]]

wolframRule :: Int -> [Bool] -> Bool
wolframRule rule bits = testBit rule (foldl' (\a b -> 2*a+fromEnum b) 0 bits)

stepCA :: Int -> [Bool] -> [Bool]
stepCA rule xs = [wolframRule rule (neighborhood xs i) | i <- [0..length xs-1]]

runCA :: Int -> Int -> [Bool] -> [[Bool]]
runCA n rule = take (n+1) . iterate (stepCA rule)

bits3 :: Int -> [Bool]
bits3 i = [testBit i j | j <- [2,1,0]]

-- Source decimal literal is rational here, not the normalized ideal
-- sqrt(2)/2 and not a Float32 execution.
literal :: Rational
literal = 70710678118 % 100000000000

threshold :: Rational -> [Rational] -> [Bool]
threshold t = map ((>t) . abs)

seedFromEntanglement :: [Rational] -> [Bool]
seedFromEntanglement = threshold (1%2)

lifeIdentity :: [Bool] -> [Bool]
lifeIdentity = map (\b -> (if b then 1 else 0 :: Int)==1)

bellPhiPlus, bellPsiPlus :: [Rational]
bellPhiPlus = [if i==0 || i==3 then literal else 0 | i<-[0..3 :: Int]]
bellPsiPlus = [if i==1 || i==2 then literal else 0 | i<-[0..3 :: Int]]

ghz :: Int -> [Rational]
ghz n = [if i==0 || i==2^n-1 then literal else 0 | i <- [0..2^n-1 :: Int]]

concurrence :: [Rational] -> Rational
concurrence [a,b,c,d] = 2*abs (a*d-b*c)
concurrence _ = error "fixture requires Fin 4"

applyRule :: (Char -> String) -> String -> String
applyRule = concatMap

treeRule, kochRule, dragonRule :: Char -> String
treeRule 'F' = "F[+F]F[-F]F"
treeRule c = [c]
kochRule 'F' = "F+F-F-F+F"
kochRule c = [c]
dragonRule 'X' = "X+YF+"
dragonRule 'Y' = "-FX-Y"
dragonRule c = [c]

rewriteN :: Int -> (Char -> String) -> String -> String
rewriteN n f s = iterate (applyRule f) s !! n

outer :: (a -> b -> c) -> [a] -> [b] -> [[c]]
outer f xs ys = [map (f x) ys | x <- xs]

scanSource :: (a -> a -> a) -> a -> [a] -> [a]
scanSource f z xs = [foldl' f z (take (i+1) xs ++ replicate (length xs-i-1) z) | i <- [0..length xs-1]]

rule30Amp :: [[Rational]]
rule30Amp = [[fromIntegral (fromEnum (testBit i j)) | j <- [0,1]] | i <- [0..7 :: Int]]

stencil3 :: [a] -> [[a]]
stencil3 xs = [neighborhood xs i | i <- [0..length xs-1]]

qcaStep :: [[Rational]] -> [Rational] -> [Rational]
qcaStep rule xs = [let idx = foldl' (\a b -> 2*a+fromEnum (b>1%2)) 0 nb
                       in rule!!idx!!1*x + rule!!idx!!0*(1-x)
                  | (x,nb) <- zip xs (stencil3 xs)]

singleExcitation :: Int -> [Rational]
singleExcitation n = [if i==n`div`2 then 1 else 0 | i <- [0..n-1]]

main :: IO ()
main = do
  let a=mat [[1,2,3],[4,5,6]]
      b=mat [[1,2],[3,4],[5,6]]
      i2=E.matIdentity 2
      i3=E.matIdentity 3
  check "compose-rectangular" (mat [[22,28],[49,64]]) (E.matMul a b)
  check "id-shape" (mat [[1,0,0],[0,1,0],[0,0,1]]) i3
  check "id-left" a (E.matMul i2 a)
  check "id-right" a (E.matMul a i3)
  check "tensor-flattened-order" (mat [[5,6,10,12],[7,8,14,16],[15,18,20,24],[21,24,28,32]]) (E.kronecker (mat [[1,2],[3,4]]) (mat [[5,6],[7,8]]))
  let edge=[True,False,False]
  check "neighborhood-ring-left" [False,True,False] (neighborhood edge 0)
  check "neighborhood-ring-right" [False,False,True] (neighborhood edge 2)
  check "wolfram-all-2048-local" 2048 (length [() | rule <- [0..255], idx <- [0..7], wolframRule rule (bits3 idx) == ((rule`div`2^idx)`mod`2==1)])
  check "stepCA-rule0" [False,False,False] (stepCA 0 edge)
  check "stepCA-rule255" [True,True,True] (stepCA 255 edge)
  check "runCA-zero" [edge] (runCA 0 30 edge)
  check "runCA-rule90-ring" [edge,[False,True,True],[False,True,True]] (runCA 2 90 edge)
  check "rule30" [False,True,True,True,True,False,False,False] (map (wolframRule 30 . bits3) [0..7])
  check "rule90" [False,True,False,True,True,False,True,False] (map (wolframRule 90 . bits3) [0..7])
  check "measureThreshold-strict-abs" [True,False,False,False,True] (threshold (1%2) [(-3)%4,(-1)%2,0,1%2,3%4])
  let bell=bellPhiPlus
      vertical=[False,True,False,False,True,False,False,True,False]
      horizontal=[False,False,False,True,True,True,False,False,False]
      binder=map (==1) . dexStepFlat 3 . map fromEnum
  check "seedFromEntanglement" [True,False,False,True] (seedFromEntanglement bell)
  check "lifeStep-source-identity" vertical (lifeIdentity vertical)
  check "entangleThenLive-identity" [True,False,False,True] (iterate lifeIdentity (seedFromEntanglement bell) !! 3)
  check "mooreStep-source-identity" vertical (lifeIdentity vertical)
  check "runLife-identity-three-generations" (replicate 4 vertical) (take 4 (iterate lifeIdentity vertical))
  check "actual-Life-blinker-negative" horizontal (binder vertical)
  check "identity-is-not-Life" False (lifeIdentity vertical == binder vertical)
  check "applyRule-parallel" "ABA" (applyRule (\c -> if c=='A' then "AB" else "A") "AB")
  check "treeRule" "F[+F]F[-F]F" (treeRule 'F')
  check "treeRule-passthrough" "+" (treeRule '+')
  check "iterateTree-zero" "F" (rewriteN 0 treeRule "F")
  check "iterateTree-two-count" 25 (length (filter (=='F') (rewriteN 2 treeRule "F")))
  check "kochRule" "F+F-F-F+F" (kochRule 'F')
  check "kochRule-passthrough" "-" (kochRule '-')
  check "iterateKoch-two-count" 25 (length (filter (=='F') (rewriteN 2 kochRule "F")))
  check "dragonRule-X" "X+YF+" (dragonRule 'X')
  check "dragonRule-Y" "-FX-Y" (dragonRule 'Y')
  check "dragonRule-passthrough" "F" (dragonRule 'F')
  check "iterateDragon-two" "FX+YF++-FX-YF+" (rewriteN 2 dragonRule "FX")
  check "outer-noncommutative" [[-3,-4],[-2,-3]] (outer (-) [1,2 :: Int] [4,5])
  check "scan-identity" [1,3,6] (scanSource (+) 0 [1,2,3 :: Int])
  check "scan-padding-nonneutral" [31,23,16] (scanSource (+) 10 [1,2,3 :: Int])
  check "sum1" (3%4) (sum [1%8,1%4,3%8] :: Rational)
  check "stencil3-ring" [[3,1,2],[1,2,3],[2,3,1]] (stencil3 [1,2,3 :: Int])
  check "rule30Amp-table" [[0,0],[1,0],[0,1],[1,1],[0,0],[1,0],[0,1],[1,1]] rule30Amp
  check "rule30Amp-not-Wolfram-local" 4 (length [() | i<-[0..7], let [l,c,r]=bits3 i, let x=if c then 1 else 0, let expected=if l/=(c||r) then 1 else 0, rule30Amp!!i!!1*x+rule30Amp!!i!!0*(1-x) /= expected])
  check "qcaStep-center-excitation" [1,1,0] (qcaStep rule30Amp [0,1,0])
  check "qcaStep-strict-threshold" [0,0,0] (qcaStep rule30Amp [1%2,1%2,1%2])
  check "qcaStep-norm-counterexample" (1,2) (sum (map (^ (2::Int)) ([0,1,0] :: [Rational])),sum (map (^(2::Int)) (qcaStep rule30Amp [0,1,0])))
  check "runQCA-zero" [[0,1,0]] (take 1 (iterate (qcaStep rule30Amp) [0,1,0]))
  check "runQCA-two" [[0,1,0],[1,1,0],[1,1,1]] (take 3 (iterate (qcaStep rule30Amp) [0,1,0]))
  check "singleExcitation-odd" [0,0,1,0,0] (singleExcitation 5)
  check "singleExcitation-even" [0,0,1,0] (singleExcitation 4)
  check "bellPhiPlus-literal" [literal,0,0,literal] bell
  check "bellPsiPlus-literal" [0,literal,literal,0] bellPsiPlus
  check "ghz-3" [literal,0,0,0,0,0,0,literal] (ghz 3)
  check "ghz-zero-source-edge" [literal] (ghz 0)
  check "ghz-zero-norm-not-one" False (sum (map (^(2::Int)) (ghz 0)) == 1)
  let cnot=G.Gate 1 G.CNOT [1] [0] Nothing
      h=G.Gate 2 G.Hadamard [] [1] Nothing
      v=map (:+0) [1,2,3,4]
  check "cnot-msb-control" (Right (map (:+0) [1,2,4,3])) (S.applyCircuit 2 [cnot] v)
  check "cnot-involution" (Right v) (S.applyCircuit 2 [cnot,cnot] v)
  let exactH=E.kronecker (mat [[1,1],[1,-1]]) i2
      sqrtInv=X.cFromQsqrt2 X.sqrt2Inv
      toExact (TRat r)=X.cMul sqrtInv (X.cFromRational r)
      toExact _=error "nonrational fixture"
      exactV=map X.cFromInt [1,2,3,4]
  let literalH=E.kronecker (mat [[literal,literal],[literal,-literal]]) i2
      column xs = map (\x -> [TRat x]) xs
      literalHResult=E.matMul literalH (column [1,2,3,4])
      cnotExact=mat [[1,0,0,0],[0,1,0,0],[0,0,0,1],[0,0,1,0]]
  check "hadamard0-literal" (column (map (*literal) [4,6,-2,-2])) literalHResult
  check "prepareBell-literal" (column bell) (E.matMul cnotExact (E.matMul literalH (column [1,0,0,0])))
  check "hadamard0-exact" (map (X.cMul sqrtInv . X.cFromInt) [4,6,-2,-2]) (X.matVec4 (map (map toExact) exactH) exactV)
  let idealBell=X.matVec4 X.cnotGate (X.matVec4 (map (map toExact) exactH) (map X.cFromInt [1,0,0,0]))
  check "prepareBell-exact-ideal" X.bellPlus idealBell
  check "prepareBell-float64-reference" True (case S.applyCircuit 2 [h,cnot] (S.basisState 2 0) of Right xs -> and (zipWith (\(r:+i) x -> abs (r-fromRational x)<1e-9 && abs i<1e-9) xs bell); Left _ -> False)
  check "concurrence-product" 0 (concurrence (replicate 4 (1%2)))
  check "concurrence-negative-determinant" (2*literal*literal) (concurrence bellPsiPlus)
  check "concurrence-exact-literal" (2*literal*literal) (concurrence bell)
  check "concurrence-ideal" X.qOne X.bellConcurrence
  check "tensor-transpose-control" False (E.kronecker a b == transpose (E.kronecker a b))
