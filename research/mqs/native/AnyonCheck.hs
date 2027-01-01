-- SPDX-License-Identifier: MPL-2.0
module Main where
import Control.Monad (unless)
import Data.Complex (magnitude)
import System.Exit (exitFailure)
import ExactAnyon
import qualified BraidProgram as BP
import qualified MQS.AnyonModel.BraidCompiler as Original
import qualified QuantumIR as Q
assert :: String -> Bool -> IO ()
assert label ok = do
 putStrLn (label++"\t"++if ok then "PASS" else "FAIL")
 unless ok exitFailure
main :: IO ()
main=do
 assert "Z10_PERIOD" (iterate shiftZ z1 !! 10==z1 && all (/=z1) (take 9 (drop 1 (iterate shiftZ z1))))
 assert "PHI_INVERSE" (add (mul aInvPhi aInvPhi) aInvPhi==z1)
 assert "F_INVOLUTION" (mm f f==ident)
 assert "F_METRIC" (preservesMetric f)
 assert "BRAID_RELATION" (compile [One,Two,One]==compile [Two,One,Two])
 assert "GENERATORS_DISTINCT" (matrix One/=matrix Two)
 assert "ORIGINAL_INDEX_COUNTEREXAMPLE" (Original.braidWordToUnitary [Original.Sigma 1]==Original.braidWordToUnitary [Original.Sigma 2])
 let alphabet=[minBound..maxBound]::[Gen]
     ws=concat [sequence (replicate n alphabet) | n<-[0..6]]
 assert "ALL_WORD_INVERSES" (all (\w->compile (w++reverseWord w)==ident) ws)
 assert "ALL_WORD_METRICS" (all (preservesMetric . compile) ws)
 putStrLn ("WORDS\t"++show (length ws))
 assert "TYPED_MONAD_TRACE" (all (\w->BP.runWord w==Right ((),BP.BraidState (compile w),map BP.Exchange w)) ws)
 assert "TYPED_MONAD_RESULT" (BP.runBraid (fmap not (pure True)) (BP.BraidState ident)==Right(False,BP.BraidState ident,[]))
 let residual g=maximum (map magnitude (zipWith (-) (concat (orthonormal (matrix g))) (concat (numericOriginal g))))
 assert "ORIGINAL_GENERATOR_NUMERIC_REFERENCE" (all ((<1e-12) . residual) alphabet)
 -- Original shared Haskell IR and the Python Guppy source disagree on whether
 -- terminal measurement contributes to static depth. Preserve that observation.
 let ops=[Q.QIRGate "H" [] [0],Q.QIRGate "CX" [] [0,1],Q.QIRMeasure 0 0,Q.QIRMeasure 1 1]
 case Q.mkCircuit 2 2 ops (Q.guppyMeta ["historical comparison"]) of
  Left _->exitFailure
  Right q->do
   assert "ORIGINAL_QIR_GATE_COUNT" (Q.gateCount (Q.irResources q)==2)
   assert "ORIGINAL_QIR_MEASURE_EXCLUDED_DEPTH" (Q.depth (Q.irResources q)==2)
