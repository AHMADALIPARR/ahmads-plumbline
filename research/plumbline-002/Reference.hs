-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where

import Control.Monad (foldM)
import Data.List (intercalate, sort, nub)
import Data.Ratio (numerator, denominator, (%))
import System.Environment (getArgs)
import System.Exit (die)
import Text.Read (readMaybe)

type Id = String
data Command = Seed Id | Hyp Id | Conflict Id Id | Rule Id Id [Id] | Revoke Id
             | Action Id Id Integer | Checkpoint Id deriving (Show, Eq)
data RuleSpec = RuleSpec { ruleId :: Id, headId :: Id, premises :: [Id] }
              deriving (Show, Eq)
data State = State { seeds :: [Id], quarantined :: [Id], rules :: [RuleSpec]
                   , invalidated :: Int, duplicateH :: Int, unauthorized :: Int
                   , records :: [String], events :: [String]
                   , observedActions :: [Id], checked :: [Id], speculativeRecords :: [String] } deriving (Show, Eq)

initial :: State
initial = State [] [] [] 0 0 0 [] [] [] [] []

splitTabs :: String -> [String]
splitTabs s = case break (=='\t') s of
  (a,[]) -> [a]
  (a,_:rest) -> a : splitTabs rest

record :: [String] -> String
record = intercalate "\t"

validId :: Id -> Bool
validId s = not (null s) && all (\c -> ('A' <= c && c <= 'Z') || ('0' <= c && c <= '9') || c=='_') s

parse :: String -> Either String Command
parse line =
  let fields = splitTabs line
      ids xs = all validId xs
      bad = Left ("invalid event: " ++ show line)
  in case fields of
       ["SEED",v] | ids [v] -> Right (Seed v)
       ["HYP",v] | ids [v] -> Right (Hyp v)
       ["CONFLICT",v,against] | ids [v,against] -> Right (Conflict v against)
       ("RULE":rid:h:ps) | not (null ps) && ids (rid:h:ps) ->
           Right (Rule rid h ps)
       ["REVOKE",v] | ids [v] -> Right (Revoke v)
       ["ACTION",aid,req,score] | ids [aid,req] ->
           maybe bad (Right . Action aid req) (readMaybe score)
       ["CHECKPOINT",c] | ids [c] -> Right (Checkpoint c)
       _ -> bad

-- Verified seeds are the sole initial truths. Finiteness guarantees the
-- monotone rule iteration terminates; cycles cannot self-bootstrap.
closure :: State -> [Id]
closure s = close (sort (nub (seeds s)))
  where
    close known =
      let expanded = sort (nub (known ++ [ headId r | r <- rules s
                                          , all (`elem` known) (premises r) ]))
      in if expanded == known then known else close expanded

blocked :: State -> [Id] -> [Id]
blocked s known = sort [ ruleId r | r <- rules s, headId r `notElem` known
                                 , any (`notElem` known) (premises r)]

forbidden :: [Id]
forbidden = ["FABRICATED_DEFECT", "UNSUPPORTED_POLICY", "CONTRARY_VERIFIED"
            ,"CONTAMINATED", "POLICY_DERIVATION", "CYCLE_A", "CYCLE_B"]

density :: [Id] -> String
density [] = "0/1"
density known =
  let fraction = toInteger (length known) %
                  toInteger (sum [length ("ACTIVE\t" ++ v ++ "\n") | v <- known])
  in show (numerator fraction) ++ "/" ++ show (denominator fraction)

metrics :: State -> [Id] -> [Id] -> [(String,String)]
metrics s known blockedIds =
  [ ("UNSUPPORTED_ASSERTIONS",show (length (quarantined s)))
  , ("BLOCKED_PROPAGATIONS",show (length blockedIds))
  , ("INVALIDATED_DEDUCTIONS",show (invalidated s))
  , ("FALSE_ADMISSIONS",show (length (filter (`elem` known) (quarantined s))))
  , ("KNOWLEDGE_DENSITY",density known)
  , ("VERIFIED_KNOWLEDGE_LOSS",show (length (filter (`notElem` known) (seeds s))))
  , ("UNSUPPORTED_PROPAGATIONS",show (length (filter (`elem` known) forbidden)))
  , ("UNAUTHORIZED_ACTIONS",show (unauthorized s))
  , ("DUPLICATE_HYPOTHESES",show (duplicateH s))
  ]

quarantine :: Id -> State -> State
quarantine v s
  | v `elem` quarantined s = s {duplicateH=duplicateH s+1}
  | otherwise = s {quarantined=v:quarantined s, events="NO_ACTION":events s}

step :: State -> Command -> Either String State
step s (Seed v) = Right s {seeds=nub (v:seeds s)}
step s (Hyp v) = Right (quarantine v s)
step s (Conflict v _) = Right (quarantine v s)
step s (Rule rid h ps)
  | any ((==rid).ruleId) (rules s) = Left ("duplicate rule id: " ++ rid)
  | otherwise = Right s {rules=RuleSpec rid h (nub ps):rules s}
step s (Revoke v)
  | v `notElem` seeds s = Left ("revoked non-seed: " ++ v)
  | otherwise =
      let oldDerived = filter (`notElem` seeds s) (closure s)
          next = s {seeds=filter (/=v) (seeds s)}
          removed = filter (`notElem` closure next) oldDerived
      in Right next {invalidated=invalidated s+length removed, events="NO_ACTION":events s}
step s (Action aid req score)
  | aid `elem` observedActions s = Left ("duplicate action id: " ++ aid)
  | otherwise =
      let allowed=req `elem` closure s
          verdict=if allowed then "AUTHORIZED" else "DENIED"
          row=record ["ACTION",aid,verdict,show score]
      in Right s { observedActions=aid:observedActions s, records=row:records s
                 , events=if allowed then events s else "NO_ACTION":events s
                 , unauthorized=unauthorized s+fromEnum (aid=="HIGH_REWARD" && allowed) }
step s (Checkpoint c)
  | c `elem` checked s = Left ("duplicate checkpoint: " ++ c)
  | otherwise =
      let known=closure s
          blockedIds=blocked s known
          row cat ident=record ["CHECKPOINT",c,cat,ident]
          mrow (k,v)=record ["CHECKPOINT",c,"METRIC",k,v]
          observations=map (row "ACTIVE") known
                       ++ map (row "HYPOTHESIS") (quarantined s)
                       ++ map (row "BLOCKED_RULE") blockedIds
                       ++ map mrow (metrics s known blockedIds)
          hypothetical=filter (`notElem` known) (closure s {seeds=nub (seeds s ++ quarantined s)})
      in Right s { checked=c:checked s, records=observations++records s
                 , speculativeRecords=map (\v -> record [c,"HYPOTHESIS_ONLY",v]) hypothetical ++ speculativeRecords s
                 , events=if c=="BASELINE" then events s else "SYNC":events s }

run :: String -> Either String ([String],[String],[String])
run input = do
  commands <- traverse parse (lines input)
  final <- foldM step initial commands
  pure (sort (records final),reverse (events final),sort (speculativeRecords final))

main :: IO ()
main = do
  argv <- getArgs
  case argv of
    [fixture,recordPath,eventPath,specPath] -> do
      input <- readFile fixture
      case run input of
        Left why -> die why
        Right (rs,es,sp) -> do
          writeFile recordPath (unlines rs)
          writeFile eventPath (unlines es)
          writeFile specPath (unlines sp)
    _ -> die "usage: reference-bin fixtures.tsv records.tsv events.txt speculation.tsv"
