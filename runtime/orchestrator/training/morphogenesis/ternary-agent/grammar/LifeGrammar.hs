-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main (main) where
import qualified Liquid.GameOfLifeBinder as Old
import Control.Monad (unless)
import Data.List (foldl')
import System.Environment (getArgs)
import Text.ParserCombinators.ReadP
import Text.Read (readMaybe)

data Expr=Lit Int|Var Int|T Expr Expr Expr deriving (Eq,Show)
valid :: Int -> Bool
valid x=x>= -1 && x<=1
classical :: Int -> Bool
classical x=x== -1||x==1
selectT :: Int -> Int -> Int -> Int
selectT s a b
 | not(all valid [s,a,b])=error "invalid trit"
 | s== -1=a
 | s==1=b
 | a==b=a
 | otherwise=0
mkT :: Expr -> Expr -> Expr -> Expr
mkT _ a b | a==b=a
mkT (Lit (-1)) a _=a
mkT (Lit 1) _ b=b
mkT (Lit 0) (Lit a) (Lit b)=Lit(selectT 0 a b)
mkT s a b=T s a b
reduce :: Expr -> Expr
reduce (T s a b)=mkT(reduce s)(reduce a)(reduce b)
reduce e=e
grammar :: Expr
grammar =
 let counts=foldl' (\p i->[mkT(Var i)(p!!k)(if k==0 then Lit (-1) else p!!(k-1))|k<-[0..3]]) [Lit 1,Lit (-1),Lit (-1),Lit (-1)] [1..8]
 in mkT (Var 0) (counts!!3) (mkT (counts!!2) (counts!!3) (Lit 1))
render :: Expr -> String
render (Lit x)=show x
render (Var i)="v"++show i
render (T s a b)="(T "++render s++" "++render a++" "++render b++")"
parseExpr :: ReadP Expr
parseExpr=choice [Lit (-1)<$string "-1",Lit 0<$char '0',Lit 1<$char '1',Var . (\x->fromEnum x-fromEnum '0') <$> (char 'v' *> satisfy (\x->x>='0'&&x<='8')),do
  _<-string "(T ";s<-parseExpr;_<-char ' ';a<-parseExpr;_<-char ' ';b<-parseExpr;_<-char ')';pure(T s a b)]
parseCanonical :: String -> Maybe Expr
parseCanonical s
 | length s>100000=Nothing
 | otherwise=case readP_to_S (parseExpr <* eof) s of
    [(e,"")] | render e==s -> Just e
    _->Nothing
eval :: [Int] -> Expr -> Int
eval _ (Lit x)=x
eval xs (Var i)=xs!!i
eval xs (T s a b)=selectT (eval xs s)(eval xs a)(eval xs b)

local :: Expr -> Int -> [Int] -> String
local expr key xs
 | length xs/=9||not(all classical xs)=error "classical input only"
 | otherwise=
   let x=head xs;n=length(filter(==1)(tail xs));c=(x+1)`div`2
       r=2-(2*n-6+c)^ (2::Int);b=signum r
       en y= -4*b*y
       opts=[(y,en y)|y<-[-1..1]]
       mins=[y|(y,e)<-opts,e==minimum(map snd opts)]
       result=eval xs expr
       expected=2*Old.nextState c n-1
       mask=sum [2^(y+1)|y<-mins]
   in if r==0||mins/=[expected]||result/=expected then error "local semantic mismatch"
      else unwords(map show [key,x,n,r,b,mask,result])
inputs :: Int -> [Int]
inputs k=[if odd(k `div` (2^i)) then 1 else -1|i<-[0..8::Int]]
data Plan=Plan Int Int Int Int String
parsePlan :: String -> Maybe Plan
parsePlan s=case words s of
 [i,m,n,k,x]->do a<-readMaybe i;b<-readMaybe m;c<-readMaybe n;d<-readMaybe k
                 if a>0&&b>=0&&b<=1&&c>=3&&c<=24&&d>=0&&d<=64&&length x==c*c&&all (`elem` "+-") x
                    then Just(Plan a b c d x) else Nothing
 _->Nothing
-- Periodic one-cell halo is a boundary adapter over the unchanged dead-border
-- Haskell engine, not a rewritten Conway evaluator.
oldStep :: Int -> Int -> [Int] -> [Int]
oldStep n 0=Old.dexStepFlat n
oldStep n mode
 | mode==1 = \g ->
    let pad=[g!!((r `mod` n)*n+c `mod` n)|r<-[-1..n],c<-[-1..n]]
        evolved=Old.dexStepFlat(n+2) pad
    in [evolved!!(r*(n+2)+c)|r<-[1..n],c<-[1..n]]
 | otherwise=error "boundary mode"
trajectory :: Plan -> [String]
trajectory (Plan ident mode n steps x)=
 [unwords [show ident,show mode,show n,show k,map (\i->if i==1 then '+' else '-') s]
 |(k,s)<-zip [0..steps] (take (steps+1)(iterate (oldStep n mode)(map (\q->if q=='+' then 1 else 0) x)))]
main :: IO ()
main=do
 args<-getArgs
 case args of
  ["grammar"]->putStrLn(render grammar)
  ["truth"]->mapM_ (putStrLn.unwords.map show) [[s,a,b,selectT s a b]|s<-[-1..1],a<-[-1..1],b<-[-1..1]]
  ["local"]->mapM_ (\k->putStrLn(local grammar k(inputs k))) [0..511]
  ["one"]->do dat<-getContents;xs<-maybe(fail "invalid literal") pure(traverse readMaybe(words dat));putStrLn(local grammar 0 xs)
  ["eval"]->do
   dat<-getContents
   case lines dat of
    [s,env]->do e<-maybe(fail "invalid grammar") pure(parseCanonical s)
                xs<-maybe(fail "invalid trits") pure(traverse readMaybe(words env))
                unless(length xs==9&&all valid xs) (fail "invalid trit environment")
                let r=reduce e
                unless(eval xs e==eval xs r) (fail "reduction changed result")
                putStrLn(render r);print(eval xs r)
    _->fail "invalid framing"
  ["readback"]->do
   dat<-getContents
   case lines dat of
    [s]->do e<-maybe(fail "invalid grammar") pure(parseCanonical s)
            unless (reduce e==e&&e==grammar) (fail "noncanonical Life grammar")
            putStrLn(render e);mapM_ (\k->putStrLn(local e k(inputs k))) [0..511]
    _->fail "invalid framing"
  ["trajectory"]->do
   dat<-getContents
   p<-maybe(fail "invalid plan") pure(traverse parsePlan(lines dat))
   unless(not(null p)&&[i|Plan i _ _ _ _<-p]==[1..length p]) (fail "invalid ids")
   mapM_ putStrLn(concatMap trajectory p)
  _->fail "usage: grammar|truth|local|one|readback|trajectory"
