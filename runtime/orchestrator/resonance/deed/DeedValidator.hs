-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module DeedValidator (Policy, Deed(..), parsePolicy, deedDigest, valid, issuer, authorize) where

import Data.Char (chr, ord, toLower)
import Data.List (nub)
import Data.Word (Word32, Word64)
import Sha256 (sha256Hex)
import Text.ParserCombinators.ReadP

data Policy = Policy Integer Integer Integer [String]
data Deed = Deed
  { agent :: String, trust :: Word32, expires :: Word64, status :: String,
    escalation :: String, allowed :: [String], restricted :: [String]
  } deriving (Eq, Show)

asciiSpace :: Char -> Bool
asciiSpace c = c `elem` " \t\r\n"

white :: ReadP ()
white = do
  _ <- munch asciiSpace
  (char ';' >> munch (/= '\n') >> white) <++ pure ()

lexeme :: ReadP a -> ReadP a
lexeme p = white >> p

bare :: ReadP String
bare = lexeme $ munch1 (\c -> ord c >= 33 && ord c <= 126 && c `notElem` "()\"\\;")

quoted :: ReadP String
quoted = lexeme $ between (char '"') (char '"') $
  munch1 (\c -> ord c >= 33 && ord c <= 126 && c `notElem` "\"\\")

word :: String -> ReadP ()
word s = bare >>= \t -> if s == t then pure () else pfail

group :: String -> ReadP a -> ReadP a
group name p = between (lexeme (char '(') >> word name) (lexeme (char ')')) p

scalar :: String -> String -> ReadP ()
scalar k v = group k (word v)

names :: String -> [String] -> ReadP ()
names k vs = group k (mapM_ word vs)

unit :: Integer
unit = 1000000

decimal :: String -> Maybe Integer
decimal (w:rest) | w == '0' || w == '1' =
  let n = toInteger (ord w - ord '0') * unit
      digits v = not (null v) && length v <= 6 && all (\c -> c >= '0' && c <= '9') v
      fract v = read v * 10 ^ (6 - length v)
  in case rest of
    [] -> Just n
    '.':v | digits v && n + fract v <= unit -> Just (n + fract v)
    _ -> Nothing
decimal _ = Nothing

number :: String -> ReadP Integer
number key = group key (bare >>= maybe pfail pure . decimal)

statuses :: [String]
statuses = ["active","expired","revoked","pending-renewal"]

validName :: String -> Bool
validName s = not (null s) && length s < 64 && all (\c ->
  (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
  (c >= '0' && c <= '9') || c `elem` "_-.") s

validNames :: [String] -> Bool
validNames xs = length xs <= 32 && all validName xs && nub xs == xs

policyParser :: ReadP Policy
policyParser = group "deed-spec" $ do
  group "version" (quoted >>= \s -> if s == "1.0" then pure () else pfail)
  lower <- number "trust-score-min"
  upper <- number "trust-score-max"
  scalar "seal-min-length" "64"
  names "seal-must-cover" ["agent-id","trust-score","expires-at","status",
    "escalation-authority","allowed-actions","restricted-actions"]
  scalar "expiry-required" "true"
  scalar "authority-model" "role-based"
  clearance <- number "authority-min-trust"
  names "status-values" statuses
  blocked <- group "globally-blocked-actions" (many quoted)
  scalar "seal-algorithm" "sha256"
  if lower > 0 && lower <= upper && lower <= clearance && clearance <= upper
      && validNames blocked
    then pure (Policy lower upper clearance blocked) else pfail

parsePolicy :: [Int] -> String -> Maybe Policy
parsePolicy bs anchor
  | length bs > 8192 || sha256Hex bs /= anchor = Nothing
  | otherwise = case readP_to_S (policyParser <* white <* eof) (map chr bs) of
      [(p,"")] -> Just p
      _ -> Nothing

deedDigest :: Deed -> Maybe String
deedDigest d
  | all validName [agent d,status d,escalation d] &&
    validNames (allowed d) && validNames (restricted d) =
      Just $ sha256Hex $ map ord $ concatMap encode $
        ["FUNTAN-DEED-1.0",agent d,show (trust d),show (expires d),
         status d,escalation d] ++
        (show (length (allowed d)) : allowed d) ++
        (show (length (restricted d)) : restricted d)
  | otherwise = Nothing
  where encode s = show (length s) ++ ":" ++ s

valid :: Policy -> Deed -> Word64 -> String -> Maybe String -> Bool
valid (Policy lo hi _ blocked) d now seal anchor =
  toInteger (trust d) >= lo && toInteger (trust d) <= hi &&
  expires d > now && status d `elem` statuses &&
  not (any (`elem` blocked) (allowed d)) &&
  case (deedDigest d,anchor) of
    (Just h,Just a) -> h == a && h == map toLower seal
    _ -> False

issuer :: Policy -> Deed -> Word64 -> String -> Maybe String -> Bool
issuer p@(Policy _ _ minIssuer _) d now seal anchor =
  valid p d now seal anchor && status d == "active" && toInteger (trust d) >= minIssuer

authorize :: Policy -> Deed -> Word64 -> String -> Maybe String -> String -> Bool
authorize p@(Policy _ _ _ blocked) d now seal anchor action =
  validName action && valid p d now seal anchor && status d == "active" &&
  action `elem` allowed d && action `notElem` restricted d &&
  action `notElem` blocked &&
  (action `notElem` ["register","revoke"] || issuer p d now seal anchor)
