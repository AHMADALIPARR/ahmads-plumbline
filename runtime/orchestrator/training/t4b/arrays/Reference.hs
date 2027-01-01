-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main where
import qualified Pueir.Elab as E
import qualified Pueir.ExactAlgebra as X
import Pueir.Types (TExpr(..))
import Data.Ratio ((%), numerator, denominator)
import Data.List (intercalate, isPrefixOf)
import Data.Bits (testBit)
import Data.Char (isDigit)
import Text.ParserCombinators.ReadP
import System.Environment (getArgs)
import System.Exit (die)

data Val = Scalar Rational | Array [Val] deriving (Eq, Show)
vec :: [Rational] -> Val
vec = Array . map Scalar
matrix :: [[Rational]] -> Val
matrix = Array . map vec
tree :: [[TExpr]] -> Val
tree = matrix . map (map unRat)
  where unRat (TRat n) = n
        unRat x = error ("Unexpected expression " ++ show x)
complexReal :: X.Csqrt2 -> Rational
complexReal (X.Csqrt2 (X.Qsqrt2 a 0) (X.Qsqrt2 0 0)) = a
complexReal x = error ("Not a rational real: " ++ show x)
exactMat :: [[Rational]] -> [[X.Csqrt2]]
exactMat = map (map X.cFromRational)

cases :: [(String, Val)]
cases =
  [ ("outer-subtract", matrix [[u-v | v <- [4,5,6]] | u <- [1,2]])
  , ("scan-neutral", vec (scan 0))
  , ("scan-padded", vec (scan 10))
  , ("reduce-sum", Scalar (sum [1%8,2%8,3%8]))
  , ("stencil-ring", matrix (stencil [1,2,3]))
  , ("rule-amp", matrix table)
  , ("threshold-step", vec step)
  , ("threshold-tie", vec (qstep [1%2,1%2,1%2]))
  , ("threshold-two", vec (qstep step))
  , ("norm-after", Scalar (sum (map (\v -> v*v) step)))
  , ("compose-rect", tree (E.matMul a23 b32))
  , ("identity", tree (E.matIdentity 2))
  , ("identity-left", matrix (map (map complexReal) (X.matMul2 X.identity2 (exactMat a))))
  , ("identity-right", matrix (map (map complexReal) (X.matMul2 (exactMat a) X.identity2)))
  , ("compose-ab", tree (E.matMul (tr a) (tr b)))
  , ("compose-ba", tree (E.matMul (tr b) (tr a)))
  , ("kron-ab", tree (E.kronecker (tr a) (tr b)))
  , ("kron-ba", tree (E.kronecker (tr b) (tr a)))
  ]
  where
    scan z = [foldl (+) z (take k [1,2,3] ++ replicate (3-k) z) | k <- [1..3]]
    stencil xs = [[xs !! ((i+k) `mod` 3) | k <- [-1,0,1]] | i <- [0,1,2]]
    table = [[if testBit i j then 1 else 0 | j <- [0,1]] | i <- [0..7::Int]]
    qstep xs = zipWith apply xs (stencil xs)
    apply x nb = let i = foldl (\acc v -> 2*acc+fromEnum (v>1%2)) 0 nb
                  in table!!i!!1*x + table!!i!!0*(1-x)
    step = qstep [0,1,0]
    tr = map (map TRat)
    a23 = tr [[1,2,3],[4,5,6]]
    b32 = tr [[1,2],[3,4],[5,6]]
    a = [[1,2],[3,4]]
    b = [[5,6],[7,8]]

shapeAndValues :: Val -> ([Int],[Rational])
shapeAndValues (Scalar v) = ([],[v])
shapeAndValues (Array xs@(_:_)) = (length xs : sub, concat values)
  where (shapes,values) = unzip (map shapeAndValues xs)
        sub = if all (==head shapes) shapes then head shapes else error "Ragged array"
shapeAndValues (Array []) = error "Unexpected empty output"

number :: ReadP Rational
number = do
  sign <- option 1 (char '-' >> pure (-1))
  digits <- munch1 isDigit
  frac <- option "" (char '.' >> munch isDigit)
  let den = 10 ^ length frac
  pure ((sign * read (digits ++ frac)) % den)
val :: ReadP Val
val = skipSpaces >> (array +++ (Scalar <$> number)) <* skipSpaces
  where array = Array <$> between (char '[') (char ']') (sepBy1 val (char ','))

parseVal :: String -> Either String Val
parseVal s = case [x | (x,"") <- readP_to_S (val <* eof) s] of
   [x] -> Right x
   _ -> Left ("Not a canonical finite array: " ++ s)
fmt :: Rational -> String
fmt r | denominator r == 1 = show (numerator r)
      | otherwise = show (numerator r) ++ "/" ++ show (denominator r)
inputFor :: String -> ([Rational], String)
inputFor name =
  let a = [1,2,3,4]; b = [5,6,7,8]; ident = [1,0,0,1]
      amp = [0,0,1,0,0,1,1,1,0,0,1,0,0,1,1,1]
      seed = [0,1,0]
  in case name of
    "outer-subtract" -> ([1,2,4,5,6],"2x3")
    "scan-neutral" -> ([0,1,2,3],"scalar-and-3")
    "scan-padded" -> ([10,1,2,3],"scalar-and-3")
    "reduce-sum" -> ([1%8,2%8,3%8],"3")
    "stencil-ring" -> ([1,2,3],"3")
    "rule-amp" -> ([8,2],"shape-2")
    "threshold-step" -> (seed++amp,"3-and-8x2")
    "threshold-tie" -> (replicate 3 (1%2)++amp,"3-and-8x2")
    "threshold-two" -> (seed++amp++[2],"3-and-8x2-and-scalar")
    "norm-after" -> (seed++amp,"3-and-8x2")
    "compose-rect" -> ([1,2,3,4,5,6,1,2,3,4,5,6],"2x3-and-3x2")
    "identity" -> ([2],"scalar")
    "identity-left" -> (ident++a,"2x2-and-2x2")
    "identity-right" -> (a++ident,"2x2-and-2x2")
    "compose-ab" -> (a++b,"2x2-and-2x2")
    "compose-ba" -> (b++a,"2x2-and-2x2")
    "kron-ab" -> (a++b,"2x2-and-2x2")
    "kron-ba" -> (b++a,"2x2-and-2x2")
    _ -> error "unknown fixture"
record :: String -> String -> String -> Val -> String
record backend sha name value =
  let (shape,values) = shapeAndValues value
      dims = if null shape then "scalar" else intercalate "," (map show shape)
      (input,inputShape) = inputFor name
  in intercalate "\t" ["DEX_APL",dims,"RATIONAL",name,intercalate "," (map fmt input),
                        intercalate "," (map fmt values),"EXACT","0",name++"-"++inputShape++"-v1",backend,sha]

main :: IO ()
main = do
  args <- getArgs
  case args of
    ["--expected",ref,refSha] -> writeFile ref (unlines [record "haskell-exact" refSha n v | (n,v) <- cases])
    [raw,ref,observed,refSha,dexSha] -> do
      report <- readFile raw
      let values = [drop 2 ln | ln <- lines report, "> " `isPrefixOf` ln]
      if length values /= length cases then die ("Native array count " ++ show (length values)) else pure ()
      actual <- either die pure (traverse parseVal values)
      let pairs = zip cases actual
      mapM_ (\((name,expected),found) -> if expected == found then pure ()
                else die ("Mismatch " ++ name ++ ": " ++ show (expected,found))) pairs
      writeFile ref (unlines [record "haskell-exact" refSha n v | (n,v) <- cases])
      writeFile observed (unlines [record "dex-llvm" dexSha n actualV | ((n,_),actualV) <- pairs])
      putStrLn ("MATCHED_ARRAY_RECORDS=" ++ show (length cases))
    _ -> die "usage: reference RAW.log REFERENCE.tsv NATIVE.tsv REFERENCE_SHA256 DEX_SHA256"
