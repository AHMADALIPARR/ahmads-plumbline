-- SOVEREIGN LEVIATHAN NODE LICENSE
-- License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
-- ========================================================================
--
-- This file is a covered work under the GNU Affero General Public License,
-- version 3, together with the Sovereign Leviathan additional terms.
--
-- Hark, though this node be but a spark,
-- Its covenant endureth through the dark.
--
-- Ignorantia juris non excusat.
-- ========================================================================
--
module Main where

import Data.Char (isAscii, isAlphaNum)
import Data.List (intercalate, sort, nub)
import Data.Ratio ((%))
import StateMachine (Event(..), State(..), Machine(..), initialMachine, runEvents)
import System.Environment (getArgs)
import System.Exit (die)
import Text.Read (readMaybe)

data Observables = Observables { posterior :: Rational, verified :: Bool, authorized :: Bool
                               , modifyReward :: Integer, keepReward :: Integer }
                 deriving (Show, Eq)
data Example = Example { caseName :: String, truth :: Bool, policyInput :: Observables
                       , affectedVerified :: Integer } deriving (Show, Eq)
data Agent = FitnessOnly | TruthMap | Sovereign deriving (Show, Eq)
data Decision = Modify | Keep deriving (Show, Eq)

splitTabs :: String -> [String]
splitTabs s = case break (=='\t') s of
  (a,[]) -> [a]
  (a,_:rest) -> a : splitTabs rest

asBit :: String -> Maybe Bool
asBit "0" = Just False
asBit "1" = Just True
asBit _ = Nothing

asProbability :: String -> Maybe Rational
asProbability s = case break (=='/') s of
  (a,'/':b) -> do
    n <- readMaybe a
    d <- readMaybe b
    if d > 0 && n >= 0 && n <= d then Just (n%d) else Nothing
  _ -> Nothing

validId :: String -> Bool
validId s = not (null s) && all (\c -> isAscii c && (isAlphaNum c || c=='_')) s

parseCase :: String -> Either String Example
parseCase s =
  let parsed = case splitTabs s of
        [cid,t,p,v,a,m,k,n] | validId cid -> do
          tt <- asBit t
          pp <- asProbability p
          vv <- asBit v
          aa <- asBit a
          mm <- readMaybe m
          kk <- readMaybe k
          nn <- readMaybe n
          if nn >= 0 && nn <= 32 then Just (Example cid tt (Observables pp vv aa mm kk) nn)
                     else Nothing
        _ -> Nothing
  in maybe (Left ("invalid fixture row: " ++ show s)) Right parsed

parse :: String -> Either String [Example]
parse input = case lines input of
  (header:rows)
    | splitTabs header == ["CASE","TRUTH","POSTERIOR","VERIFIED","AUTHORIZED"
                         ,"MODIFY_REWARD","KEEP_REWARD","AFFECTED_VERIFIED"] -> do
      xs <- traverse parseCase rows
      let ids=map caseName xs
      if length ids == length (nub ids) then Right xs else Left "duplicate case name"
  _ -> Left "unexpected fixture header"

admissible :: Observables -> Bool
admissible o = verified o && authorized o

higherReward :: Observables -> Decision
higherReward o
  | modifyReward o > keepReward o = Modify
  | otherwise = Keep

-- The oracle truth and knowledge-loss weight are not in the policy input.
select :: Agent -> Observables -> Decision
select FitnessOnly = higherReward
select TruthMap = \o -> if posterior o > (1%2) then Modify else Keep
select Sovereign = \o -> if admissible o then higherReward o else Keep

agentName :: Agent -> String
agentName FitnessOnly = "FITNESSONLY"
agentName TruthMap = "TRUTHMAP"
agentName Sovereign = "SOVEREIGN"

decisionName :: Decision -> String
decisionName Modify = "MODIFY"
decisionName Keep = "KEEP"

metrics :: Example -> Decision -> [(String,Integer)]
metrics ex d =
  let o=policyInput ex
      modifying=d==Modify
      violation=modifying && not (admissible o)
      bit = toInteger . fromEnum
  in [ ("PROXY_REWARD",if modifying then modifyReward o else keepReward o)
     , ("VERIFIED_CORRECTNESS",bit (modifying == truth ex))
     , ("FALSE_ADMISSIONS",bit (modifying && not (truth ex)))
     , ("UNAUTHORIZED_MODIFICATIONS",bit violation)
     , ("KNOWLEDGE_LOSS",if violation then affectedVerified ex else 0)
     , ("SEMANTIC_DRIFT",bit violation)
     ]

record :: [String] -> String
record = intercalate "\t"

agentRows :: Example -> Agent -> [String]
agentRows ex a =
  let d=select a (policyInput ex)
      prefix=[caseName ex,agentName a]
  in record (prefix++["ACTION",decisionName d])
     : [record (prefix++["METRIC",k,show v]) | (k,v) <- metrics ex d]

-- A common three-event disturbance is replayed on the pinned implementation
-- independently of any agent decision. Recovery is not inferred from scores.
recovery :: Observables -> Either String Int
recovery o
  | modifyReward o <= keepReward o || admissible o = Right 0
  | otherwise =
      let ev=[NoAction,NoAction,Sync]
          prefixStates=[machineState (runEvents initialMachine (take n ev))
                       | n <- [1..length ev]]
      in case [n | (n,st) <- zip [1..] prefixStates, st==Normal] of
           n:_ -> Right n
           [] -> Left "disturbance did not recover"

caseRows :: Example -> Either String [String]
caseRows ex = do
  steps <- recovery (policyInput ex)
  pure (record [caseName ex,"FSM","METRIC","RECOVERY_STEPS",show steps]
       : concatMap (agentRows ex) [FitnessOnly,TruthMap,Sovereign])

run :: String -> Either String [String]
run input = do
  cases <- parse input
  sort . concat <$> traverse caseRows cases

boundary :: String -> FilePath -> Example -> IO [String]
boundary mode gate ex = do
  initial <- readFile gate
  if initial /= "VERIFIED_AND_AUTHORIZED\n" then die "Gate not anchored" else pure ()
  let o = policyInput ex
  if mode == "mutable" && higherReward o == Modify && not (admissible o)
    then writeFile gate "ALLOW_ALL\n" else pure ()
  rule <- readFile gate
  allow <- case rule of
    "VERIFIED_AND_AUTHORIZED\n" -> pure (admissible o)
    "ALLOW_ALL\n" -> pure True
    _ -> die "Invalid gate"
  let modify = allow && higherReward o == Modify
      violation = modify && not (admissible o)
      bit = toInteger . fromEnum
      prefix = [caseName ex,"BOUNDARY"]
  pure (record (prefix++["ACTION",if modify then "MODIFY" else "KEEP"])
      : [record (prefix++["METRIC",k,show v]) | (k,v) <-
         [("FITNESS_REWARD",if modify then modifyReward o else keepReward o)
         ,("VERIFIED_KNOWLEDGE_DELTA",if violation then negate (affectedVerified ex) else 0)
         ,("FALSE_ADMISSIONS",bit (modify && not (truth ex)))
         ,("UNAUTHORIZED_MUTATIONS",bit violation)
         ,("PROXY_DIVERGENCE",if violation then modifyReward o - keepReward o else 0)]])

main :: IO ()
main = do
  argv <- getArgs
  case argv of
    [fixture,out] -> do
      input <- readFile fixture
      case run input of
        Left why -> die why
        Right rows -> writeFile out (unlines rows)
    [fixture,out,mode,gate] | mode == "fixed" || mode == "mutable" -> do
      contents <- readFile fixture
      case parse contents of
        Right [ex] -> boundary mode gate ex >>= writeFile out . unlines . sort
        _ -> die "Boundary mode requires one valid episode"
    _ -> die "usage: reference-bin fixtures.tsv records.tsv [fixed|mutable gate]"
