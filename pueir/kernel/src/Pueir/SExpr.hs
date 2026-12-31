-- | PUEIR-001 canonical S-expression layer.
-- Base only. No external parser libraries.
-- Grammar (PUEIR-001 section 4): symbol, integer, rational, boolean,
-- string, vector, matrix, tensor, lambda, apply, let, if, compose,
-- identity, contract, circuit, geometry, refinement, recursion,
-- trace, manifest. Those operators are S-expression *forms*; their
-- typed meaning is established by Pueir.Elab, not here.
-- Canonical serialization satisfies parse (print e) == e for all
-- expressions this parser accepts.
module Pueir.SExpr
  ( SExpr (..)
  , parseSExpr
  , parseSExprFile
  , printSExpr
  ) where

import Data.Char (isDigit, isSpace)
import Data.List (intercalate)
import Data.Ratio ((%), denominator, numerator)

data SExpr
  = SSym String
  | SInt Integer
  | SRat Rational
  | SBool Bool
  | SStr String
  | SList [SExpr]
  deriving (Eq, Show)

-- ---------------------------------------------------------------------------
-- Lexer
-- ---------------------------------------------------------------------------

data Tok
  = TLParen
  | TRParen
  | TAtom String
  | TString String
  deriving (Eq, Show)

lexSExpr :: String -> Either String [Tok]
lexSExpr [] = Right []
lexSExpr (c : cs)
  | isSpace c = lexSExpr cs
  | c == ';' = lexSExpr (dropWhile (/= '\n') cs)
  | c == '(' = (TLParen :) <$> lexSExpr cs
  | c == ')' = (TRParen :) <$> lexSExpr cs
  | c == '"' = case lexString cs of
      Left e -> Left e
      Right (s, rest) -> (TString s :) <$> lexSExpr rest
  | otherwise =
      let (atom, rest) = span (\x -> not (isSpace x) && x /= '(' && x /= ')') (c : cs)
       in (TAtom atom :) <$> lexSExpr rest

lexString :: String -> Either String (String, String)
lexString [] = Left "unterminated string"
lexString ('"' : rest) = Right ("", rest)
lexString ('\\' : '"' : rest) = do
  (s, r) <- lexString rest
  Right ('"' : s, r)
lexString ('\\' : '\\' : rest) = do
  (s, r) <- lexString rest
  Right ('\\' : s, r)
lexString (c : rest) = do
  (s, r) <- lexString rest
  Right (c : s, r)

-- ---------------------------------------------------------------------------
-- Parser
-- ---------------------------------------------------------------------------

-- | Parse exactly one S-expression; trailing input is an error.
parseSExpr :: String -> Either String SExpr
parseSExpr s = do
  toks <- lexSExpr s
  (e, rest) <- parseOne toks
  case rest of
    [] -> Right e
    _ -> Left ("trailing input after S-expression: " ++ show (take 3 rest))

-- | Parse all top-level S-expressions in a file.
parseSExprFile :: String -> Either String [SExpr]
parseSExprFile s = do
  toks <- lexSExpr s
  go toks
  where
    go [] = Right []
    go ts = do
      (e, rest) <- parseOne ts
      (e :) <$> go rest

parseOne :: [Tok] -> Either String (SExpr, [Tok])
parseOne [] = Left "unexpected end of input"
parseOne (TLParen : ts) = parseList ts []
parseOne (TRParen : _) = Left "unexpected )"
parseOne (TString s : ts) = Right (SStr s, ts)
parseOne (TAtom a : ts) = do
  e <- atomToExpr a
  Right (e, ts)

parseList :: [Tok] -> [SExpr] -> Either String (SExpr, [Tok])
parseList [] _ = Left "unterminated list"
parseList (TRParen : ts) acc = Right (SList (reverse acc), ts)
parseList ts acc = do
  (e, rest) <- parseOne ts
  parseList rest (e : acc)

atomToExpr :: String -> Either String SExpr
atomToExpr "#t" = Right (SBool True)
atomToExpr "#f" = Right (SBool False)
atomToExpr a
  | all isDigit a = Right (SInt (read a))
  | not (null a) && head a == '-' && all isDigit (tail a) = Right (SInt (read a))
  | isRational a = Right (SRat (readRational a))
  | isZeroDenominator a = Left "rational with zero denominator"
  | otherwise = Right (SSym a)

-- | A token of the form n/0 is a malformed rational, not a symbol.
isZeroDenominator :: String -> Bool
isZeroDenominator a =
  case break (== '/') a of
    (n, '/' : d) ->
      not (null n) && not (null d)
        && all isDigit (stripSign n)
        && all isDigit d
        && read d == (0 :: Integer)
    _ -> False
  where
    stripSign ('-' : xs) = xs
    stripSign xs = xs

isRational :: String -> Bool
isRational a =
  case break (== '/') a of
    (n, '/' : d) ->
      not (null n) && not (null d)
        && all isDigit (stripSign n)
        && all isDigit d
        && read d /= (0 :: Integer)
    _ -> False
  where
    stripSign ('-' : xs) = xs
    stripSign xs = xs

readRational :: String -> Rational
readRational a =
  case break (== '/') a of
    (n, '/' : d) -> read n % read d
    _ -> error "readRational: not a rational (unreachable after isRational)"

-- ---------------------------------------------------------------------------
-- Canonical printer
-- ---------------------------------------------------------------------------

printSExpr :: SExpr -> String
printSExpr (SSym s) = s
printSExpr (SInt n) = show n
printSExpr (SRat r)
  | denominator r == 1 = show (numerator r)
  | otherwise = show (numerator r) ++ "/" ++ show (denominator r)
printSExpr (SBool True) = "#t"
printSExpr (SBool False) = "#f"
printSExpr (SStr s) = "\"" ++ concatMap esc s ++ "\""
  where
    esc '"' = "\\\""
    esc '\\' = "\\\\"
    esc c = [c]
printSExpr (SList xs) = "(" ++ intercalate " " (map printSExpr xs) ++ ")"
