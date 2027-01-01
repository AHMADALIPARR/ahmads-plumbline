-- SPDX-License-Identifier: MPL-2.0
-- Revised bounded monad: separate fixed fusion-state from return-value type.
-- Local event trace is synthetic, not an authenticated WORM or quantum measurement.
module BraidProgram where
import ExactAnyon (Mat, Gen, ident, mm, matrix)
data Event=Exchange Gen deriving(Eq,Show)
data BraidState=BraidState Mat deriving(Eq,Show)
newtype BraidM a=BM {runBraid :: BraidState -> Either String (a,BraidState,[Event])}
instance Functor BraidM where
 fmap f (BM m)=BM(\s->do (x,s',e)<-m s;return(f x,s',e))
instance Applicative BraidM where
 pure x=BM(\s->Right(x,s,[]))
 BM mf <*> BM mx=BM(\s->do (f,s1,e1)<-mf s;(x,s2,e2)<-mx s1;return(f x,s2,e1++e2))
instance Monad BraidM where
 BM m >>= f=BM(\s->do (x,s1,e1)<-m s;(y,s2,e2)<-runBraid(f x)s1;return(y,s2,e1++e2))
exchange :: Gen -> BraidM ()
exchange g=BM(\(BraidState m)->Right((),BraidState(mm(matrix g)m),[Exchange g]))
word :: [Gen] -> BraidM ()
word gs=mapM_ exchange gs
runWord :: [Gen] -> Either String ((),BraidState,[Event])
runWord gs | length gs>4096=Left "braid word bound"
           | otherwise=runBraid(word gs)(BraidState ident)
