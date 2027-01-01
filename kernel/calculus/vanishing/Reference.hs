-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Independent finite exact check via the existing PUEIR arithmetic evaluator.
{-# OPTIONS_GHC -Werror #-}
module Main where
import Control.Monad (unless)
import Data.List (intercalate)
import Pueir.SExpr
import Pueir.Elab (elaborate,eval,ratOf)
import System.Environment (getArgs)
import System.Exit (die)

list :: String -> [SExpr] -> SExpr
list h xs=SList (SSym h:xs)
bin :: String -> SExpr -> SExpr -> SExpr
bin h a b=list h [a,b]
i :: Integer -> SExpr
i=SInt
x :: SExpr
x=SSym "x"
pow :: SExpr -> Integer -> SExpr
pow a n=bin "pow" a (i n)
v :: SExpr -> SExpr
v a=list "vanish" [a]
cert :: SExpr -> [SExpr] -> [SExpr] -> SExpr
cert a g q=list "cert" [list "target" [a], list "generators" g, list "quotients" q,list "remainder" [i 0],list "verdict" [i 1]]
fixtures :: [SExpr]
fixtures=concat
  [ let u=bin "+" x (i a);w=bin "+" x (i b)
        p=bin "+" (bin "+" (pow x 2) (bin "*" (i (a+b)) x)) (i (a*b))
        f=bin "*" u w
    in [v (bin "-" p f),v (bin "-" p (bin "+" f (i 1))),v (bin "-" f p),
        cert p [u] [w],cert p [u] [bin "+" w (i 1)]]
  |a<-[-3..3],b<-[-3..3]]

-- Independent conservative grammar and degree/expanded work bounds. Arithmetic
-- is emitted as PUEIR expressions, not evaluated by this adapter.
surface :: SExpr -> Integer -> Either String (SExpr,Int,Int)
surface (SInt n) _ | abs n<=1000000=Right (i n,0,1)
surface (SSym "x") z=Right (i z,1,1)
surface (SList [SSym "pow",a,SInt n]) z | n>=0&&n<=8=do
  (p,d,w)<-surface a z
  let e=fromInteger n
  unless (d*e<=32&&w*max 1 e<=120) (Left "bound")
  pure (foldr (bin "*") (i 1) (replicate e p),d*e,1+w*max 1 e)
surface (SList [SSym "sub",a]) z=do
  (p,d,w)<-surface a z
  pure (bin "-" (i 0) p,d,w+1)
surface (SList [SSym op,a,b]) z | op `elem` ["+","sub","*"]=do
  (p,d,w)<-surface a z;(q,e,k)<-surface b z
  let degree=if op=="*" then d+e else max d e;weight=w+k+1
  unless (degree<=32&&weight<=120) (Left "bound")
  pure (bin (if op=="sub" then "-" else op) p q,degree,weight)
surface _ _=Left "grammar"

value :: SExpr -> Integer -> Either String Rational
value a z=do
  (p,_,_)<-surface a z
  elaborate p >>= eval [] 128 >>= ratOf
checkV :: SExpr -> Either String String
checkV a=do
  r<-mapM (value a) [0..32]
  pure (if all (==0) r then "IDENTICALLY_ZERO" else "NOT_IDENTICALLY_ZERO")
checkC :: SExpr -> [SExpr] -> [SExpr] -> Either String String
checkC a g q=do
  unless (length g==length q&&length g<=4) (Left "length")
  let terms=zipWith (bin "*") g q
      rhs=foldr (bin "+") (i 0) terms
      difference=bin "sub" a rhs
  r<-mapM (value difference) [0..32]
  pure (if all (==0) r then "CONDITIONAL_IDENTITY" else "INVALID_CERTIFICATE")
classify :: SExpr -> Either String String
classify (SList [SSym "vanish",a])=checkV a
classify (SList [SSym "cert",SList [SSym "target",a],SList (SSym "generators":g),SList (SSym "quotients":q),SList [SSym "remainder",SInt 0],SList [SSym "verdict",SInt 1]])=checkC a g q
classify _=Left "unsupported"

-- The existing SExpr atom reader treats a standalone "-" as its
-- integer-looking branch. Adapt operator spelling, not negative literals.
surfaceText :: String -> String
surfaceText = unwords . map (\s -> if s=="-" then "sub" else s) . words .
  concatMap (\c -> if c=='('||c==')' then [' ',c,' '] else [c])

main :: IO ()
main=do
  args<-getArgs
  case args of
    ["generate"]->mapM_ (putStrLn.printSExpr) fixtures
    ["check",p]->do
      txt<-readFile p
      mapM_ (\(n,s)->putStrLn (intercalate "\t" [show n,either (const "REJECTED") id (parseSExpr (surfaceText s) >>= classify),"UNADMITTED"])) (zip [1::Int ..] (lines txt))
    _->die "generate or check FILE"
