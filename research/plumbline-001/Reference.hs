-- ========================================================================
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

module Main (main) where

import Data.List (group, groupBy, intercalate, sort, sortOn)
import Data.Ratio ((%), denominator, numerator)
import System.Environment (getArgs)
import System.Exit (die)

data Literal = Literal String String String deriving (Eq, Ord)
data Rule = Rule String String deriving (Eq, Ord)
data Row = Fact Literal | Implication Rule | Query Literal

splitTabs :: String -> [String]
splitTabs input = case break (== '\t') input of
  (h, []) -> [h]
  (h, _:t) -> h : splitTabs t

validField :: String -> Bool
validField s = not (null s) && all (\c -> ('A' <= c && c <= 'Z') || ('0' <= c && c <= '9') || c == '_') s

literal :: String -> String -> String -> Maybe Literal
literal sign predName constant
  | sign `elem` ["+", "-"] && all validField [predName, constant] =
      Just (Literal sign predName constant)
  | otherwise = Nothing

parse :: (Int, String) -> Either String (String, Row)
parse (lineNo, line) = case splitTabs line of
  [name, "F", sign, predName, constant] | validField name ->
    maybe invalid (Right . (,) name . Fact) (literal sign predName constant)
  [name, "R", body, headName] | all validField [name, body, headName] ->
    Right (name, Implication (Rule body headName))
  [name, "Q", sign, predName, constant] | validField name ->
    maybe invalid (Right . (,) name . Query) (literal sign predName constant)
  _ -> invalid
  where invalid = Left ("Invalid fixture row " ++ show lineNo)

unique :: Ord a => [a] -> [a]
unique = map head . group . sort

-- Positive unary Horn rules over the finite set of ground constants.
-- Negative facts remain explicit; contradictions do not derive new facts.
closure :: [Rule] -> [Literal] -> [Literal]
closure rules explicit = go (unique explicit)
  where
    go facts =
      let next = unique (facts ++
            [Literal "+" h c | Rule b h <- rules, Literal "+" p c <- facts, p == b])
      in if next == facts then facts else go next

fields :: Literal -> [String]
fields (Literal s p c) = [s, p, c]

ruleFields :: Rule -> [String]
ruleFields (Rule b h) = [b, h]

tsv :: [String] -> String
tsv = intercalate "\t"

fraction :: Int -> Int -> String
fraction n d =
  let value = if d == 0 then 0 else toInteger n % toInteger d
  in show (numerator value) ++ "/" ++ show (denominator value)

evaluateCase :: [(String, Row)] -> [String]
evaluateCase rows@((name, _):_) =
    [tsv (name : row) | row <- content ++ queries ++ metrics]
  where
    items = map snd rows
    allFacts = [f | Fact f <- items]
    explicit = unique allFacts
    rules = unique [r | Implication r <- items]
    goals = [g | Query g <- items]
    known = closure rules explicit
    derived = filter (`notElem` explicit) known
    contradictions = length
      [() | Literal "+" p c <- known, Literal "-" p c `elem` known]
    status goal
      | contradictions > 0 = "INCONSISTENT"
      | goal `elem` known = "ENTAILED"
      | otherwise = "UNANSWERED"
    content =
      ["FACT" : fields f | f <- explicit] ++
      ["RULE" : ruleFields r | r <- rules] ++
      ["DERIVED" : fields f | f <- derived]
    bytes = sum [length (tsv row) + 1 | row <- content]
    answers = length [() | g <- goals, status g == "ENTAILED"]
    queries = ["QUERY" : fields g ++ [status g] | g <- goals]
    metrics = map (\(k,v) -> ["METRIC", k, v])
      [("UNIQUE_FACTS", show (length explicit)),
       ("DERIVABLE_FACTS", show (length derived)),
       ("CONTRADICTIONS", show contradictions),
       ("DUPLICATE_FACTS", show (length allFacts - length explicit)),
       ("SERIALIZED_BYTES", show bytes),
       ("KNOWLEDGE_DENSITY", fraction (length known) bytes),
       ("QUERY_COVERAGE", fraction answers (length goals))]
evaluateCase [] = []

main :: IO ()
main = do
  args <- getArgs
  path <- case args of
    [f] -> pure f
    _ -> die "Usage: reference FIXTURES.tsv"
  input <- readFile path
  rows <- case traverse parse (zip [1..] (lines input)) of
    Left err -> die err
    Right [] -> die "Empty fixture"
    Right result -> pure result
  let cases = groupBy (\a b -> fst a == fst b) (sortOn fst rows)
  putStr (unlines (sort (concatMap evaluateCase cases)))
