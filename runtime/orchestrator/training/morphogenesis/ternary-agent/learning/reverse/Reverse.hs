-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main (main) where
import qualified LifeGrammar as G
import LifeGrammar (Expr(..))
import Data.Bits (testBit,bit)
import Data.List (intercalate,intersect,nub,sortOn,minimumBy)
import Data.Ord (comparing)
import Control.Monad (unless,forM_)
import System.Environment (getArgs)

type Env=[Int]
type Path=[Int]
domain :: [Int]
domain=[-1,0,1]
inMask :: Int -> Int -> Bool
inMask m x=testBit m (x+1)
maskOf :: [Int] -> Int
maskOf xs=sum [bit (x+1)|x<-nub xs]
allT :: [(Int,Int,Int)]
allT=[(s,a,b)|s<-domain,a<-domain,b<-domain]
preT :: Int -> [(Int,Int,Int)]
preT m=[(s,a,b)|(s,a,b)<-allT,inMask m (G.selectT s a b)]
unary :: [[Int]]
unary=[[a,b,c]|a<-domain,b<-domain,c<-domain]
apply :: [Int] -> Int -> Int
apply f x=f!!(x+1)
pre :: [Int] -> Int -> Int
pre f m=maskOf [x|x<-domain,inMask m (apply f x)]

-- Exact relation over full binding environments, not independent variable
-- marginals. Each child contributes a set of the same complete Env values;
-- intersections implement a natural join on all shared variables.
universe :: [Env]
universe=[[a,b,c]++replicate 6 0|a<-domain,b<-domain,c<-domain]
relations :: [Env] -> Expr -> [[Env]]
relations u (Lit q)=[if y==q then u else []|y<-domain]
relations u (Var i)=[[e|e<-u,e!!i==y]|y<-domain]
relations u (T s a b)=
 let sr=relations u s;ar=relations u a;br=relations u b
 in [nub [e|(x,y,z)<-preT (bit (q+1)),e<-(sr!!(x+1)) `intersect` (ar!!(y+1)) `intersect` (br!!(z+1))]|q<-domain]
reverseSet :: [[Env]] -> Int -> [Env]
reverseSet rs m=nub [e|q<-domain,inMask m q,e<-rs!!(q+1)]

size :: Expr -> Int
size (T s a b)=1+size s+size a+size b
size _=1
library :: [Expr]
library =
 let leaves=map Lit domain++map Var [0..2]
     shallow=nub (leaves++[G.mkT s a b|s<-leaves,a<-leaves,b<-leaves])
 in sortOn G.render (nub (shallow++[G.mkT e (Lit 1) (Lit (-1))|e<-shallow]))
seeds :: [(Int,Expr)]
seeds=[(30,T (Var 0) disj disj),(90,T (Var 0) (Var 2) (Var 2))]
 where disj=T (Var 1) (Var 2) (Lit 1)
paths :: Expr -> [Path]
paths (T s a b)=[]:[i:p|(i,e)<-zip [0..] [s,a,b],p<-paths e]
paths _=[[]]
sub :: Expr -> Path -> Expr
sub e []=e
sub (T s a b) (i:p)=sub ([s,a,b]!!i) p
sub _ _=error "invalid path"
patch :: Expr -> Path -> Expr -> Expr
patch _ [] r=r
patch (T s a b) (i:p) r=case i of
 0->T (patch s p r) a b
 1->T s (patch a p r) b
 2->T s a (patch b p r)
 _->error "invalid child"
patch _ _ _=error "invalid path"
-- Context pullback for ONE occurrence edit. Other occurrences of the same
-- variable are evaluated under the same Env, never changed independently.
obligation :: Expr -> Path -> Env -> Int -> Int
obligation _ [] _ m=m
obligation (T s a b) (i:p) env m=
 let es=[s,a,b];vals=map (G.eval env) es
     out q=G.selectT ((if i==0 then q else vals!!0)) ((if i==1 then q else vals!!1)) ((if i==2 then q else vals!!2))
 in obligation (es!!i) p env (maskOf [q|q<-domain,inMask m (out q)])
obligation _ _ _ _=error "invalid obligation path"
classical :: [Env]
classical=[[l,c,r]++replicate 6 0|l<-[-1,1],c<-[-1,1],r<-[-1,1]]
target :: Int -> Env -> Int
target rule xs=if testBit rule (sum [b*w|(x,w)<-zip (take 3 xs) [4,2,1],let b=(x+1)`div`2]) then 1 else -1
csv :: [Int] -> String
csv=intercalate ",".map show
tsv :: [String] -> String
tsv=intercalate "\t"
pathName :: Path -> String
pathName []="root"
pathName p=concatMap show p
code :: Expr -> [Int]
code (Lit x)=[x+1]
code (Var i)=[i+3]
code (T s a b)=code s++code a++code b++[6]

data Candidate=Candidate Int Int Path Expr Expr [Int] [Int] Bool Bool
candidate :: Int -> Int -> Expr -> Path -> Expr -> Candidate
candidate ident rule original p replacement=
 let e=patch original p replacement
     expected=map (target rule) classical
     actual=map (\env->G.eval env e) classical
     obligations=zipWith (\env y->obligation original p env (bit(y+1))) classical expected
     rev=and (zipWith inMask obligations (map(\env->G.eval env replacement) classical))
     forward=actual==expected
 in Candidate ident rule p replacement e expected actual rev forward
pool :: [Candidate]
pool=zipWith (\i (r,e,p,v)->candidate i r e p v) [1..]
 [(r,e,p,v)|(r,e)<-seeds,p<-paths e,v<-library,v/=sub e p]
rank :: Candidate -> (Int,Int,String,String)
rank (Candidate _ _ p r e _ _ _ _)=(size e,size r,pathName p,G.render e)
chosen :: [Candidate]
chosen=[minimumBy (comparing rank) [x|x@(Candidate _ r _ _ _ _ _ rev f)<-pool,r==rule,rev&&f]|rule<-[30,90]]
asRow :: Candidate -> String
asRow (Candidate i r p replacement e spec actual rev f)=
 tsv [show i,show r,pathName p,G.render replacement,G.render e,csv spec,csv actual,show(fromEnum rev),show(fromEnum f),show(size e)]
asProg :: Candidate -> String
asProg (Candidate i r _ _ e _ _ _ _)=unwords(map show([i,r,length(code e)]++code e))
asEval :: Candidate -> String
asEval (Candidate i r _ _ _ spec actual _ _)=unwords[show i,show r,csv spec,csv actual]
coqExpr :: Expr -> String
coqExpr (Lit x)="(Lit "++(["D","N","A"]!!(x+1))++")"
coqExpr (Var i)="(Var "++show i++")"
coqExpr (T s a b)="(App "++unwords(map coqExpr [s,a,b])++")"
writeCert :: FilePath -> IO ()
writeCert dir=writeFile (dir++"/Selected.v") $ unlines $
 ["Require Import ReverseSemantics."]++
 concat [["Definition selected"++show r++" : expr := "++coqExpr e++"."
         ,"Definition certified"++show r++" : Certified "++show r++"."
         ,"Proof. exists selected"++show r++". intros [] [] []; reflexivity. Defined."
         ,"Print Assumptions certified"++show r++"."]|Candidate _ r _ _ e _ _ _ _<-chosen]
splitTab :: String -> [String]
splitTab s=case break (== '\t') s of
  (a,[]) -> [a]
  (a,_:b) -> a:splitTab b
verifySelected :: String -> IO ()
verifySelected content=do
  let rows=map splitTab(lines content)
  unless(length rows==2) (fail "selected count")
  forM_ (zip [30,90] rows) $ \(rule,row)->case row of
    [ident,r,_,_,text,spec,actual,"1","1",_] | r==show rule -> do
      e<-maybe(fail "selected grammar") pure(G.parseCanonical text)
      let observed=csv (map (\env->G.eval env e) classical);expected=csv (map (target rule) classical)
      unless(spec==expected&&actual==observed&&observed==expected) (fail "selected certificate mismatch")
      putStrLn (unwords[ident,r,expected,observed])
    _->fail "selected row"
main :: IO ()
main=do
 args<-getArgs
 case args of
  ["verify-selected",path]->readFile path >>= verifySelected
  [dir]->do
   let rr=[unwords (map show [m,s,a,b,fromEnum((s,a,b)`elem`preT m)])|m<-[0..7],(s,a,b)<-allT]
       comp=[let d=pre (map(apply g)f)m;c=pre f(pre g m) in if d/=c then error "composition" else unwords(map show[i,j,m,d,c])|(i,f)<-zip [0..] unary,(j,g)<-zip [0..] unary,m<-[0..7]]
       exprs=nub(library++map snd seeds++[T (Var 0)(Var 0)(Var 0),T (Lit 0)(Var 0)(Var 0),T (Var 1)(Var 0)(Var 0)])
       revCases=[(e,m,set)|e<-exprs,let rs=relations universe e,m<-[0..7],let set=reverseSet rs m]
       check (e,m,set)=sortOn id set==[env|env<-universe,inMask m (G.eval env e)]
   unless(all check revCases) (fail "relational join mismatch")
   unless(null(reverseSet (relations universe (T (Var 0)(Var 0)(Var 0))) 0)) (fail "empty output obligation")
   unless(null(reverseSet(relations universe (Var 0))1 `intersect` reverseSet(relations universe (Var 0))4)) (fail "contradictory shared variable")
   unless(all (\(Candidate _ _ _ _ _ _ _ r f)->r==f) pool) (fail "repair filter differs from exhaustive verification")
   forM_ seeds $ \(r,e)->unless(any (\env->G.eval env e/=target r env) classical) (fail "seed already correct")
   writeFile (dir++"/preimage.tsv") (unlines rr)
   writeFile (dir++"/composition.tsv") (unlines comp)
   writeFile (dir++"/candidates.tsv") (unlines(map asRow pool))
   writeFile (dir++"/programs.txt") (unlines(map asProg pool))
   writeFile (dir++"/eval.h") (unlines(map asEval pool))
   writeFile (dir++"/selected.tsv") (unlines(map asRow chosen))
   writeCert dir
   let yes=length [()|Candidate _ _ _ _ _ _ _ _ True<-pool]
   writeFile (dir++"/qualification.tsv") $ unlines (map (\(k,v)->tsv[k,show v])
    [("reverse_relation_rows",length rr),("composition_rows",length comp),("composition_membership_checks",3*length comp),("shared_environment_membership_checks",length revCases*length universe),("bounded_library_expressions",length library),("bounded_candidate_occurrences",length pool),("whole_program_correct_candidates",yes),("whole_program_refuted_candidates",length pool-yes),("selected_certified_programs",length chosen),("impossible_obligations_rejected",2)])
  _->fail "usage: reverse OUTPUT_DIRECTORY"
