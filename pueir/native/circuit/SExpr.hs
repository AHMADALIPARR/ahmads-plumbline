-- Minimal S-expression codec for the PUEIR-001 Phase 14 fixture.
-- Base only. No parser libraries. Canonical print: single spaces,
-- no trailing whitespace. parse (print e) == e for the forms used.
module SExpr where

data SExpr
  = Atom String
  | List [SExpr]
  deriving (Eq, Show)

-- Tokenize: '(' ')' and atoms. Double-quoted strings are one atom
-- (quotes kept). Anything else is rejected by the parser.
tokenize :: String -> Either String [String]
tokenize s = go s
  where
    go [] = Right []
    go (c:cs)
      | c == '('  = ("(" :) <$> go cs
      | c == ')'  = (")" :) <$> go cs
      | c == ' ' || c == '\n' || c == '\t' || c == '\r' = go cs
      | c == '"'  =
          let (str, rest) = span (/= '"') cs
          in case rest of
               ('"':rest') -> (('"' : str ++ "\"") :) <$> go rest'
               _           -> Left "unterminated string"
      | otherwise =
          let (atom, rest) = span (\x -> x /= '(' && x /= ')' && x /= ' ' && x /= '\n' && x /= '\t' && x /= '\r' && x /= '"') (c:cs)
          in (atom :) <$> go rest

-- Parse one top-level form; the whole input must be consumed.
parseSExpr :: String -> Either String SExpr
parseSExpr s = do
  toks <- tokenize s
  (e, rest) <- parseOne toks
  case rest of
    [] -> Right e
    _  -> Left ("trailing tokens: " ++ unwords rest)

parseOne :: [String] -> Either String (SExpr, [String])
parseOne [] = Left "unexpected end of input"
parseOne ("(":ts) = do
  (items, rest) <- parseList ts
  return (List items, rest)
parseOne (")":_) = Left "unexpected closing paren"
parseOne (a:ts) = Right (Atom a, ts)

parseList :: [String] -> Either String ([SExpr], [String])
parseList [] = Left "unterminated list"
parseList (")":ts) = Right ([], ts)
parseList ts = do
  (e, rest) <- parseOne ts
  (es, rest') <- parseList rest
  return (e : es, rest')

-- Canonical printer: exactly one space between elements.
printSExpr :: SExpr -> String
printSExpr (Atom a) = a
printSExpr (List xs) = "(" ++ unwords (map printSExpr xs) ++ ")"

-- Normalization is the identity on parsed forms here: the printer is
-- already canonical, so print . parse . print == print. The driver
-- asserts parse(print(e)) == e and print(parse(print(e))) == print(e).
normalize :: SExpr -> SExpr
normalize = id
