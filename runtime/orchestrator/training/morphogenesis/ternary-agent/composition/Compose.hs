-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
{-# LANGUAGE DataKinds, TypeOperators #-}
module Main where
import qualified LifeGrammar as L
import qualified Dsss.Circuit.DSL as D
import qualified Dsss.Circuit.Lower as D
import Control.Monad (unless, forM_)
import System.Environment (getArgs)
import Data.Bits (testBit)
import qualified Liquid.GameOfLifeBinder as Old

-- v0 is n==3, v1 is center alive, v2 is n==2.
circuit :: D.Circuit 3 1
circuit = ((D.Id :: D.Circuit 1 1) D.:***: (D.And :: D.Circuit 2 1)) D.:>>>: (D.Or :: D.Circuit 2 1)
typed :: IO L.Expr
typed = case D.compile circuit of
  Right [e] | L.parseCanonical (L.render e)==Just e -> pure e
  _ -> fail "typed DSSS lowering failed"
trit :: Bool -> Int
trit True=1
trit False= -1
main :: IO ()
main=do
 args<-getArgs
 e<-typed
 case args of
   ["plan"] -> putStrLn (L.render e)
   ["verify",path] -> do
     s<-readFile path
     r<-case lines s of
       [v] -> maybe (fail "noncanonical proposed expression") pure (L.parseCanonical v)
       _ -> fail "expected exactly one proposed expression"
     -- The candidate must be the reduction of the exact proposed wrapper,
     -- not simply an arbitrary program acting correctly on one input.
     let wrapped=L.T (L.Var 0) e e
     unless (r==L.reduce wrapped) (fail "rewrite not equivalent to qualified reduction")
     forM_ [0..511::Int] $ \k -> do
       let xs=[trit(testBit k i)|i<-[0..8]]
           c=head xs
           n=length(filter(==1)(tail xs))
           flags=[trit(n==3),c,trit(n==2)]
           y=L.eval flags r
           z=2*n-6+(c+1)`div`2
           raw=2-z*z
           b=signum raw
           expect=2*Old.nextState ((c+1)`div`2) n-1
           mask=if y==1 then 4 else 1
       unless (all (==y) [L.eval flags e,L.eval flags wrapped,L.eval xs L.grammar,expect,b] && raw/=0) (fail "mismatch")
       putStrLn(unwords(map show [k,c,n,raw,b,mask,y]))
   _->fail "usage: plan | verify CANDIDATE"
