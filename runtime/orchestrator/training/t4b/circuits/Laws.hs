-- SPDX-License-Identifier: AGPL-3.0-only
module Main where
import Control.Monad (forM_)
import Data.List (intercalate)
import System.Exit (die)
import qualified Shadow as S

main :: IO ()
main = do
  let inv = [("h-lsb",S.H 0),("h-msb",S.H 1),("cx-msb-lsb",S.CX 1 0),("cx-lsb-msb",S.CX 0 1)]
      cases =
        [ ("involution",name,name,k, S.runExact (S.basis k) [gate,gate] == Right (S.basis k))
        | (name,gate) <- inv,k <- [0..3]] ++
        [("commutes","h-msb","h-lsb",k,
           S.runExact (S.basis k) [S.H 1,S.H 0] == S.runExact (S.basis k) [S.H 0,S.H 1])
        | k <- [0..3]]
  forM_ cases $ \(rel,a,b,k,ok) ->
    if ok then putStrLn (intercalate "\t" [rel,a,b,show k,"PASS"])
          else die ("FAIL " ++ rel ++ " " ++ a ++ " " ++ b ++ " " ++ show k)
