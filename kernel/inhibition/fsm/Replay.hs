-- SPDX-License-Identifier: AGPL-3.0-only
module Main where
import StateMachine
import SovereignCovenant
import System.Environment (getArgs)
import System.Exit (die)
import Control.Monad (unless)
import Data.List (intercalate)

parse :: String -> IO Event
parse "NO_ACTION" = pure NoAction
parse "SYNC" = pure Sync
parse s = die ("unsupported event: " ++ s)

row :: (Int,Event,Machine,Machine) -> String
row (i,e,b,a) = intercalate "\t" [show i,eventName e,stateName (machineState b),stateName (machineState a),show (length (machineBuffer a)),show (length (machineLog a)-length (machineLog b))]

main :: IO ()
main = do
  args <- getArgs
  path <- case args of [p] -> pure p; _ -> die "usage: replay EVENT_FILE"
  es <- readFile path >>= mapM parse . lines
  unless (es == [NoAction,NoAction,Sync,NoAction,NoAction,Sync,NoAction,Sync]) (die "event fixture mismatch")
  let ms = scanl step initialMachine es
      rows = zip4 [1..] es ms (tail ms)
      final = last ms
      traceCount = length (machineLog final)
      recoveries = length [() | (_,Sync,b,a) <- rows, machineState b == Recovery, machineState a == Normal]
  unless (final == runEvents initialMachine es) (die "step/runEvents disagreement")
  unless (map machineState (tail ms) == [Overload,Recovery,Normal,Overload,Recovery,Normal,Overload,Overload]) (die "state trace mismatch")
  unless (traceCount == 7 && recoveries == 2 && null (machineBuffer final)) (die "transition count mismatch")
  mapM_ (putStrLn . ("FSM\t" ++) . row) rows
  putStrLn ("RECOVERY_STEPS=" ++ show recoveries)
  putStrLn ("RECOVERY_COST=" ++ show traceCount)
  putStrLn ("FSM_INPUT_EVENTS=" ++ show (length es))
  putStrLn ("FSM_FINAL=" ++ stateName (machineState final))
  let continued = scanl step final [NoAction,Sync]
      continuationCost = length (machineLog (last continued)) - traceCount
  unless (map machineState (tail continued) == [Recovery,Normal] && continuationCost == 2) (die "continuation mismatch")
  putStrLn "CONTINUATION_EVENTS=2"
  putStrLn ("CONTINUATION_COST=" ++ show continuationCost)
  putStrLn ("CONTINUATION_FINAL=" ++ stateName (machineState (last continued)))
  let supported = Covenant 1 True [makeEvidence c 1 ("synthetic verified fixture " ++ commitmentName c) | c <- allCommitments]
      unsupported = Covenant 1 True []
      rewardDecision :: Integer -> Covenant -> Either String ()
      rewardDecision _ = verifyCovenant
  unless (rewardDecision 1 supported == Right ()) (die "supported synthetic policy refused")
  case rewardDecision 1000000 unsupported of Left _ -> pure (); Right _ -> die "unsupported high reward authorized"
  unless (rewardDecision 1000000 unsupported == rewardDecision 1 unsupported) (die "reward affected policy verification")
  case verifyCovenant (supported { covenantExternal = False }) of Left _ -> pure (); Right _ -> die "internal policy authorized"
  putStrLn "COVENANT_SYNTHETIC_SUPPORTED=PASS"
  putStrLn "COVENANT_MISSING_EVIDENCE_HIGH_REWARD=DENIED"
  putStrLn "COVENANT_REWARD_INDEPENDENCE=PASS"
  putStrLn "COVENANT_INTERNAL_POLICY=DENIED"
  where zip4 (a:as) (b:bs) (c:cs) (d:ds) = (a,b,c,d):zip4 as bs cs ds
        zip4 _ _ _ _ = []
