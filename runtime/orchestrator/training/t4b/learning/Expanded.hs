-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where
import qualified Pueir.ExactAlgebra as E
import qualified OmegaResonance as R
import qualified Shadow as S
import Data.List (intercalate, sort)
import Data.Ratio ((%))
import System.Environment (getArgs)
import System.Exit (die)
import Text.Read (readMaybe)

split :: Char -> String -> [String]
split c a = case break (==c) a of
  (x,[]) -> [x]
  (x,_:xs) -> x : split c xs

number :: String -> Rational
number x = case split '/' x of
  [a] -> readInt a % 1
  [a,b] -> readInt a % readInt b
  _ -> error "noncanonical array number"
  where readInt s = maybe (error "invalid integer") id (readMaybe s)

data ArrayFact = ArrayFact String [Rational] [Rational]
  deriving (Eq,Show)
arrayFact :: [[String]] -> String -> ArrayFact
arrayFact rows name = case [ArrayFact dims (map number (split ',' inp)) (map number (split ',' out))
                         | ["DEX_APL",dims,"RATIONAL",op,inp,out,"EXACT","0",_,_,_] <- rows,op==name] of
  [x] -> x
  _ -> error ("absent/duplicate APL fixture: " ++ name)
values :: ArrayFact -> [Rational]
values (ArrayFact _ _ vs) = vs
shape :: ArrayFact -> String
shape (ArrayFact sh _ _) = sh
inputs :: ArrayFact -> [Rational]
inputs (ArrayFact _ xs _) = xs
traceN :: Int -> [Rational] -> Rational
traceN n vs | length vs == n*n = sum [vs !! (i*n+i) | i <- [0..n-1]]
            | otherwise = error "trace shape mismatch"

apl :: [[String]] -> String -> Maybe Bool
apl rows ident =
  let a = arrayFact rows
      n = a "scan-neutral"
      k = a "kron-ab"
      (ka,kb) = splitAt 4 (inputs k)
  in case ident of
    "APL_SCAN_NEUTRAL" -> Just (head (inputs n)==0 && last (values n)==sum (tail (inputs n)))
    "APL_SCAN_PADDED" -> Just (values (a "scan-padded")==values n)
    "APL_REDUCE_RANK" -> Just (shape (a "reduce-sum")=="scalar" && length (values (a "reduce-sum"))==1)
    "APL_OUTER_RANK" -> Just (shape (a "outer-subtract")=="2,3" && length (values (a "outer-subtract"))==6)
    -- x-y equals the transposed swapped outer subtraction iff every difference is zero.
    "APL_OUTER_SYMMETRY" -> Just (all (==0) (values (a "outer-subtract")))
    "TENSOR_KRON_TRACE" -> Just (traceN 4 (values k)==traceN 2 ka * traceN 2 kb)
    "TENSOR_KRON_COMM" -> Just (values k==values (a "kron-ba"))
    _ -> Nothing

law :: [[String]] -> String -> String -> String -> Bool
law rows relation a b =
  let matching = [(basis,status) | [r,x,y,basis,status] <- rows,r==relation,x==a,y==b]
  in if sort (map fst matching)/=map show ([0..3]::[Int]) || any (\(_,s) -> s/= "PASS" && s/= "FAIL") matching
     then error "incomplete circuit-law witness" else all ((=="PASS").snd) matching

exact :: [[String]] -> String -> Maybe Bool
exact laws ident = case ident of
  "MAT_ASSOCIATIVITY" -> Just (m (m a b) d == m a (m b d))
  "QASM_AXIS_COMM" -> Just (law laws "commutes" "h-msb" "h-lsb")
  "QASM_CX_INV" -> Just (law laws "involution" "cx-msb-lsb" "cx-msb-lsb")
  "SHADOW_UNITARY_REV" ->
    Just (all (\i -> S.runExact (S.basis i) (prefix++reverse prefix)==Right (S.basis i)
               && S.parity i (prefix++reverse prefix)==Right True) [0..3])
  -- Full supplied circuit includes measurement: the unitary evaluator rejects it.
  "SHADOW_MEASURE_REV" -> Just (all (\i -> case S.runExact (S.basis i) S.expected of
                                            Left _ -> False; Right _ -> True) [0..3])
  "RESONANCE_DOUBLE_CONJ" -> Just (R.phiShadow (R.phiShadow R.trsExact)==R.trsExact)
  "RESONANCE_NORM_CONJ" -> Just (R.phiNorm (R.phiShadow R.trsExact)==R.phiNorm R.trsExact)
  "RESONANCE_TRS_IS_INVARIANT" -> Just (R.phiShadow R.trsExact==R.trsExact)
  "RESONANCE_PHYSICAL_PREDICTION" -> Nothing
  _ -> error ("unknown expanded target: "++ident)
  where m = E.matMul2
        a = map (map E.cFromInt) [[1,1],[0,1]]
        b = map (map E.cFromInt) [[2,0],[1,1]]
        d = map (map E.cFromInt) [[2,0],[0,3]]
        prefix = S.mirror ++ S.shadow

result :: [[String]] -> [[String]] -> [[String]] -> [String] -> String
result native ref laws [ident,domain,_,_,_,_,_] =
  let left = apl native ident
      right = apl ref ident
      (label,coverage) = if left/=right then error "native/reference relation mismatch"
         else case left of
           Just b -> (verdict b,"DEX_HASKELL_EXACT")
           Nothing -> case exact laws ident of
             Just b -> (verdict b,if take 5 ident=="QASM_" then "BASIS_EXACT_LAWS" else "EXISTING_EXACT_ALGEBRA")
             Nothing -> ("UNESTABLISHED","NO_PHYSICAL_MAPPING")
  in intercalate "\t" [ident,domain,label,coverage]
  where verdict True="TRUE"; verdict False="FALSE"
result _ _ _ _ = error "expanded prompt schema"

main :: IO ()
main = do
  args <- getArgs
  case args of
    [tasks,native,ref,laws] -> do
      readRows <- traverse (fmap (map (split '\t') . lines) . readFile) [tasks,native,ref,laws]
      case readRows of
        [ts,ns,rs,ls] -> mapM_ (putStrLn . result ns rs ls) ts
        _ -> die "invalid native fixture list"
    _ -> die "usage: expanded TASKS NATIVE_ARRAYS HASKELL_ARRAYS EXACT_CIRCUIT_LAWS"
