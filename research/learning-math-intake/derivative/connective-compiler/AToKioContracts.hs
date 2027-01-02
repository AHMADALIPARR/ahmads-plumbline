-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module Main where
import Control.Monad (unless)
import qualified AToKioMonad as M
require :: String -> Bool -> IO ()
require label ok = unless ok (fail label)
failed :: Either a b -> Bool
failed (Left _) = True
failed _ = False
main :: IO ()
main = do
 let s=M.BotAgentState 0 0 0 0 0 True 10000 "" ""
     invalid=[s{M.apiKeyUsage=1001},s{M.apiKeyUsage=(-1)},s{M.validProtocolSteps=(-1)},s{M.step=(-1),M.messageCount=(-1)},s{M.maxMessageCount=10001},s{M.messageCount=1},s{M.validProtocolSteps=1},s{M.errorStatus=1},s{M.stateValid=False}]
 mapM_ (\bad -> do
    a<-M.runAToKio (pure ()) bad
    b<-M.runAToKio (M.putState bad) s
    c<-M.runAToKio ((M.putState bad >> pure id) <*> pure ()) s
    require "reject invalid initial" (failed a)
    require "reject invalid final" (failed b)
    require "reject invalid applicative intermediate" (failed c)) invalid
 result<-M.runAToKio (M.sampleComputation "first" >> M.sampleComputation "second") s
 case result of
   Left err -> fail (show err)
   Right (_,v) -> require "two bounded steps" (M.step v==2 && M.messageCount v==2 && M.apiKeyUsage v==2 && M.validProtocolSteps v==2)
 putStrLn "atokio_repaired_checks=28"
