-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main where
import qualified ErrantGGML as W
import Sha256 (sha256Hex,readFileBytes)
import Control.Monad (foldM,unless)
import System.Environment (getArgs)
import System.IO (withFile,IOMode(ReadMode))

files :: [FilePath]
files=["source.sha256","formal.tsv","independent.tsv","plan.sexp","reduced.sexp","composed.tsv","reference.tsv","affine.tsv","jvm-words.tsv","sources.tsv","policy.tsv","candidates.tsv","expected.tsv","admitted/positive.bin","admitted/counterexamples.bin","admitted/qualified.tsv","readback.tsv","restored/active.tsv","restored/graph.json","restored/controller.json","restored/lineage.json"]
digest :: FilePath -> IO String
digest p=sha256Hex <$> readFileBytes p
payloads :: IO [(String,String)]
payloads=mapM (\p->do h<-digest p;pure(p,h)) files
anchor :: IO String
anchor=do
 n<-W.wormLength
 h<-W.lastSeal
 d<-digest W.wormChainFile
 pure (unwords [show n,h,d])
main :: IO ()
main=do
 args<-getArgs
 expected<-payloads
 case args of
  ["create"] -> do
   -- New, dedicated replay directory only; existing nonempty chain is rejected.
   n<-W.wormLength
   unless(n==0)(fail "chain already exists")
   _<-foldM (\prev (label,payload)->W.hash <$> W.appendWorm label payload prev) "genesis" expected
   ok<-W.verifyWorm
   unless ok (fail "invalid newly built chain")
   anchor >>= putStrLn
  ["verify",expectedAnchor] -> do
   withFile W.wormChainFile ReadMode (\_ -> pure ())
   text<-W.readFileStrict W.wormChainFile
   let ls=lines text
   unless(length ls==length expected && all (not.null) ls && not(null text) && last text=='\n') (fail "invalid chain extent")
   found<-mapM (maybe (fail "invalid record") pure . W.parseChainLine) ls
   unless ([(label,payload)|( _,label,payload,_)<-found]==expected) (fail "recoverable artifact mismatch")
   ok<-W.verifyWorm
   a<-anchor
   unless (ok && a==expectedAnchor) (fail "anchor or chain mismatch")
   putStrLn a
  _->fail "usage: create | verify ANCHOR"
