-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Finite uniform input ensembles. Reuse qualified STA operators.
module TemporalInformation where
import qualified Main as T
import qualified Scaling90 as S
import qualified EpisodicMemoryEngine as E
import Data.List (group,sort)

log2Exact :: Int -> Int
log2Exact 1=0
log2Exact n | n>1 && even n=1+log2Exact (n `div` 2)
log2Exact _=error "non-power-of-two support"

main :: IO ()
main=do
  T.expect (T.learnedRule==90)
  T.row ["width","tick","inputs","outputs","uniform_fiber","input_bits","output_bits","lost_bits"]
  mapM_ (\w -> mapM_ (\n -> do
    let states=map (T.bits w) [0..2^w-1]
        direct=map (T.jump n) states
        independent=map (S.poly w n) states
        fibers=map length (group (sort direct))
        support=length fibers
        lost=w-log2Exact support
    T.expect (direct==independent)
    if n<=16 then T.expect (direct==map (\s->iterate (E.caStep T.learnedRule) s !! fromInteger n) states) else pure ()
    T.expect (not (null fibers) && all (==head fibers) fibers)
    T.expect (head fibers * support==length states)
    T.expect (if n==0 then lost==0 else if odd w then lost==1 else lost>=2)
    T.row (map show [toInteger w,n,toInteger (length states),toInteger support,toInteger (head fibers),toInteger w,toInteger (log2Exact support),toInteger lost]))
    [0,1,2,3,4,8,16,2^(50::Int)]) [2..10]
