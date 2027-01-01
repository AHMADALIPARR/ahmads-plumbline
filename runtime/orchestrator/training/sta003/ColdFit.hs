-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module ColdFit where
import qualified Main as T
import qualified TemporalFit as F
import System.Environment (getArgs)
main :: IO ()
main = do
  args <- getArgs
  case args of
    ["cold-strategy",path,mode,rep] -> do
      [w] <- map F.parseWork . lines <$> readFile path
      T.expect (mode `elem` F.strategies (F.work w))
      putStrLn (T.render (F.runStrategy mode (F.work w) (F.benchSeed (read rep))))
    ["cold-selected",path,train,rep] -> do
      [w] <- map F.parseWork . lines <$> readFile path
      e <- F.mkMemory . lines <$> readFile train
      let mode=F.choose e w
      T.expect (mode `elem` F.strategies (F.work w))
      putStrLn (T.render (F.runStrategy mode (F.work w) (F.benchSeed (read rep))))
    _ -> error "invalid cold strategy"
