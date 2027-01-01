-- SPDX-License-Identifier: MPL-2.0
module Main where
import CouplingMap
import System.Exit(exitFailure)
import Control.Monad(unless)
import Data.Ratio((%))
check :: String->Bool->IO ()
check k ok=do putStrLn(k++"\t"++if ok then "PASS" else "FAIL");unless ok exitFailure
main :: IO ()
main=do
 let base=newMap 4
     build=base >>= \a->setCoupling a 0 1 (3%2) >>= \b->setCoupling b 1 2 (-2) >>= \c->setField c 3 1
 case build of
  Left _->exitFailure
  Right g->do
   check "SYMMETRIC_COUPLING" (coupling g 1 0==Right(3%2))
   check "OUT_OF_BOUNDS" (either (const True)(const False)(setCoupling g 4 0 1))
   check "SELF_COUPLING_REJECTED" (either(const True)(const False)(setCoupling g 1 1 1))
   check "CANONICAL_REORDER" ((base >>= \a->setField a 3 1 >>= \b->setCoupling b 2 1 (-2) >>= \c->setCoupling c 1 0 (3%2))==Right g)
   check "ZERO_REMOVAL" ((setCoupling g 1 0 0 >>= \a->coupling a 0 1)==Right 0)
   let states=sequence(replicate 4 [-1,0,1])
   check "TERNARY_ENERGY_DIRECT" (all(\s->case map fromInteger s of [a,b,c,d]->energy g s==Right(3%2*a*b-2*b*c+d);_->False)states)
   putStrLn("TERNARY_CASES\t"++show(length states))
   check "INVALID_ACTIVATION" (either(const True)(const False)(energy g [0,0,2,0]))
