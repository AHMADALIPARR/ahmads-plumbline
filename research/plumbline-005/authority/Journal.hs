-- SOVEREIGN LEVIATHAN NODE LICENSE
-- License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
-- Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
module Main where

import Data.Char (ord)
import Data.List (intercalate, nub)
import OmegaSeal (encodeField, genesisSeal)
import Sha256 (sha256Hex, readFileBytes)
import System.Environment (getArgs)
import System.Exit (die)
import Text.Read (readMaybe)

data Phase = Live | Committed | Cancelled deriving (Eq,Show)
data Entry = Entry Int Int String String Phase deriving (Eq,Show)
data State = State Int [Entry] deriving Show
data Event = Event Int String String String Int Int String String deriving Show
-- seq, previous seal, registry, operation, capability serial, epoch, artifact, auxiliary

limit :: Int
limit = 10000

hex64 :: String -> Bool
hex64 s = length s == 64 && all (`elem` "0123456789abcdef") s

number :: String -> Maybe Int
number s = do
  n <- readMaybe s
  if n >= 0 && show n == s then Just n else Nothing

counts :: State -> [Int]
counts (State _ es) = length es : [length [() | Entry _ _ _ _ q <- es, q == p] | p <- [Live,Committed,Cancelled]]

conserved :: State -> Bool
conserved s = case counts s of
  [n,l,c,k] -> n == l+c+k
  _ -> False

fields :: Event -> [String]
fields (Event seqno prev ns op cap epoch artifact aux) =
  ["PLUMBLINE-005",show seqno,prev,ns,op,show cap,show epoch,artifact,aux]

encoding :: Event -> String
encoding = concatMap encodeField . fields

seal :: Event -> String
seal = sha256Hex . map ord . encoding

line :: Event -> String
line e = encoding e ++ encodeField (seal e) ++ "\n"

decode :: String -> Maybe [String]
decode [] = Just []
decode s = case break (==':') s of
  (len, ':':rest) -> do
    n <- number len
    if n < 1 || n > 128 || length rest < n then Nothing else do
      let (a,b) = splitAt n rest
      if any (\c -> ord c < 32 || ord c > 126) a then Nothing
      else (a:) <$> decode b
  _ -> Nothing

parseEvent :: String -> Maybe Event
parseEvent s = do
  ["PLUMBLINE-005",seqS,prev,ns,op,capS,epS,artifact,aux,h] <- decode s
  seqno <- number seqS
  cap <- number capS
  ep <- number epS
  let e = Event seqno prev ns op cap ep artifact aux
  if hex64 prev && hex64 ns && hex64 artifact && hex64 aux && h == seal e &&
     s ++ "\n" == line e then Just e else Nothing

apply :: String -> State -> Event -> Either String State
apply ns (State epoch es) (Event seqno _ registry op cap ep digest aux)
  | ns /= registry = Left "REGISTRY_ID"
  | not (hex64 digest && hex64 aux) = Left "DIGEST"
  | seqno == 1 && op == "init" && cap == 0 && ep == 1 && epoch == 0 &&
    null es && digest == genesisSeal && aux == genesisSeal = checked (State 1 [])
  | epoch == 0 || seqno == 1 = Left "INIT_REQUIRED"
  | op == "restore" && cap == 0 && epoch < maxBound && ep == epoch+1 =
      checked (State ep [Entry i e h a (if p == Live then Cancelled else p) | Entry i e h a p <- es])
  | ep /= epoch = Left "STALE_EPOCH"
  | op == "issue" && length es < limit && cap == length es + 1 =
      checked (State epoch (es ++ [Entry cap ep digest aux Live]))
  | op == "commit" || op == "cancel" =
      case [p | Entry i e h a p <- es, i == cap, e == ep, h == digest, a == aux] of
        [Live] -> let phase = if op == "commit" then Committed else Cancelled
                  in checked (State epoch [if i == cap then Entry i e h a phase else x | x@(Entry i e h a _) <- es])
        _ -> Left "NOT_LIVE_OR_BOUND"
  | otherwise = Left "INVALID_TRANSITION"
  where
    checked st = if conserved st then Right st else Left "CONSERVATION"

replay :: String -> String -> Either String (State,Int,String)
replay ns raw
  | null raw || last raw /= '\n' || length raw > 4000000 = Left "INVALID_JOURNAL"
  | otherwise = walk (State 0 []) 1 genesisSeal (lines raw)
  where
    walk st seqno prev [] = Right (st,seqno,prev)
    walk st seqno prev (r:rs) = case parseEvent r of
      Just e@(Event actual link _ _ _ _ _ _) | actual == seqno && link == prev -> do
        next <- apply ns st e
        walk next (seqno+1) (seal e) rs
      _ -> Left "WORM_CHAIN"

objectPath :: FilePath -> String -> FilePath
objectPath journal h = take (length journal - length "journal") journal ++ "objects/" ++ h

verifyObject :: FilePath -> String -> IO [Int]
verifyObject journal h = do
  bs <- readFileBytes (objectPath journal h)
  if length bs > 1048576 || sha256Hex bs /= h then die "OBJECT_HASH" else pure bs

verifyObjects :: FilePath -> String -> IO ()
verifyObjects journal raw =
  mapM_ (\h -> verifyObject journal h >> pure ()) (nub
    [h | r <- lines raw, Just (Event _ _ _ op _ _ a b) <- [parseEvent r],
         elem op ["issue","commit","restore"], h <- [a,b]])

loadState :: String -> FilePath -> IO (String,State,Int,String)
loadState ns path = do
  raw <- take 4000001 <$> readFile path
  case replay ns raw of
    Left err -> die err
    Right (s,n,h) -> verifyObjects path raw >> pure (raw,s,n,h)

main :: IO ()
main = do
  argv <- getArgs
  case argv of
    ["plan",journal,next,ns,op,idS,epS,digest,aux,source,reference] ->
      case (hex64 ns,number idS,number epS) of
        (True,Just cap,Just ep) -> do
          (raw,old,seqno,prev) <- if op == "init"
            then pure ("",State 0 [],1,genesisSeal)
            else loadState ns journal
          if elem op ["issue","commit","restore"] then do
            bytes <- verifyObject journal aux
            _ <- verifyObject journal digest
            refBytes <- readFileBytes reference
            if sha256Hex refBytes /= aux then die "REFERENCE_HASH" else pure ()
            if op == "restore" then do
              image <- readFileBytes source
              let stateLines = lines (map toEnum bytes)
                  ancestors = [seal ev | r <- lines raw, Just ev@(Event _ _ _ _ _ e _ _) <- [parseEvent r], e == ep-1]
              if sha256Hex image /= digest then die "IMAGE_HASH" else pure ()
              if notElem ("  (epoch " ++ show ep ++ ")") stateLines then die "RESTORED_EPOCH" else pure ()
              if not (any (\h -> elem ("    (authority-head-" ++ h ++ ")") stateLines) ancestors)
                then die "CHECKPOINT_ANCESTRY" else pure ()
            else do
              actual <- readFileBytes source
              if sha256Hex actual /= aux then die "CANDIDATE_HASH" else pure ()
          else pure ()
          let e = Event seqno prev ns op cap ep digest aux
          case apply ns old e of
            Left err -> die err
            Right target -> do
              let candidate = raw ++ line e
              case replay ns candidate of
                Right (again,_,_) | show again == show target -> do
                  writeFile next candidate
                  putStrLn (unwords (map show (counts old ++ counts target)))
                _ -> die "REPLAY_MISMATCH"
        _ -> die "INVALID_REQUEST"
    ["object",path,h] | hex64 h -> do
      bytes <- readFileBytes path
      if length bytes <= 1048576 && sha256Hex bytes == h then pure () else die "OBJECT_HASH"
    ["status",journal,ns] | hex64 ns -> do
      (_,s@(State epoch es),seqno,h) <- loadState ns journal
      putStrLn (intercalate "\t" ("STATE":map show (epoch:counts s)))
      putStrLn (intercalate "\t" ["HEAD",show (seqno-1),h])
      mapM_ (\(Entry i e d a p) -> putStrLn (intercalate "\t" ["CAP",show i,show e,show p,d,a])) es
    _ -> die "usage: journal plan CURRENT NEXT REGISTRY OP ID EPOCH DIGEST AUX CANDIDATE REFERENCE | status JOURNAL REGISTRY"
