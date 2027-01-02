{-# LANGUAGE DataKinds, TypeOperators, TypeApplications, ScopedTypeVariables #-}
{-# LANGUAGE FlexibleContexts, NoStarIsType, ConstraintKinds #-}
module Main where
import Dsss.Circuit.DSL
import Dsss.Circuit.TypeNat
import Dsss.Circuit.Lower
import qualified LifeGrammar as L
import GHC.TypeNats
import Data.Proxy
import Data.Bits (testBit)
import Control.Monad (forM_, unless)

run :: Int -> String -> Circuit i o -> IO ()
run n name circuit = do
  let (ni,no)=widths circuit
  exprs <- either fail pure (compile circuit)
  unless (toInteger (length exprs)==no && all (\e -> L.parseCanonical (L.render e)==Just e) exprs) (fail "AST roundtrip")
  forM_ [0..2^ni-1::Int] $ \k -> do
    let env=[if testBit k i then 1 else -1|i<-[fromInteger ni-1,fromInteger ni-2..0]]
        out=map (L.eval env) exprs
    unless (all L.classical out) (fail "nonclassical output")
    putStrLn (unwords [show n,name,show k,map (\a->if a==1 then '1' else '0') out])

group :: forall n. (KnownNat n,NonZero n) => Proxy n -> IO ()
group p=do
  let n=fromInteger (widthVal p)
  run n "id" (Id :: Circuit n n)
  run n "not" (Not :: Circuit n n)
  run n "and" (And :: Circuit (2*n) n)
  run n "or" (Or :: Circuit (2*n) n)
  run n "xor" (Xor :: Circuit (2*n) n)
  run n "xnor" ((Xor :: Circuit (2*n) n) :>>>: (Not :: Circuit n n))
  run n "parallel" ((Not :: Circuit n n) :***: (Not :: Circuit n n))
main :: IO ()
main=do
  group (Proxy @1); group (Proxy @2); group (Proxy @3); group (Proxy @4)
  let bad = [compile (Reg :: Circuit 1 1),compile (Split :: Circuit 1 2),
             compile (Join :: Circuit 2 1),compile (Id :: Circuit 10 10),
             compile ((Id :: Circuit 1 1) :>>>: (Reg :: Circuit 1 1))]
  unless (all (either (const True) (const False)) bad) (fail "unsupported operation accepted")
