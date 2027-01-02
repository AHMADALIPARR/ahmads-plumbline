-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main where
import Control.Monad (unless)
import Data.Ratio ((%))
import qualified LiquidLean.Jacobian.Theorem3Kernel as P
require :: String -> Bool -> IO ()
require label ok=unless ok (fail label)
main :: IO ()
main = do
 let u=P.variable 0;x=P.variable 1; z=P.zeroPoly
     iszero f=P.isZeroPoly f && P.totalDegree f == -1 && null (P.terms f) && f==z
 require "subtract equal" (iszero (P.subPoly u u))
 require "add inverses" (iszero (P.addPoly x (P.scalePoly (-1) x)))
 require "subtract from zero" (P.subPoly z u==P.scalePoly (-1) u)
 require "zero scale" (iszero (P.scalePoly 0 x))
 require "duplicate cancellation" (iszero (P.fromTerms [(3,2,1),(3,2,-1)]))
 require "zero product" (iszero (P.mulPoly z u))
 require "constant derivative" (iszero (P.partialDerivative P.onePoly 0))
 let f=P.addPoly (P.mulPoly u u) (P.scalePoly (2%3) x)
 mapM_ (\(a,b)->do
   require "exact arithmetic" (P.evaluate f [a,b]==a*a+(2%3)*b)
   require "derivative u" (P.evaluate (P.partialDerivative f 0) [a,b]==2*a)
   require "derivative x" (P.evaluate (P.partialDerivative f 1) [a,b]==2%3))
   [(a%3,b%5)|a<-[-8..8],b<-[-8..8]]
 putStrLn "polynomial_repaired_checks=874"
