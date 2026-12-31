{-# LANGUAGE StrictData #-}
-- | Neuro-symbolic EpisodicMemoryEngine for 1D Elementary Cellular Automata.
--   Zero external dependencies (GHC base only).
--   Zero floating-point arithmetic: all weights, confidences, and resonance
--   scores use exact Integer and Ratio Integer.
module EpisodicMemoryEngine
  ( Bit
  , State
  , Bipolar
  , Rule
  , Provenance(..)
  , Support
  , Episode(..)
  , MemoryEngine(..)
  , RecallResult(..)
  , StepPrediction(..)
  , emptyEngine
  , caStep
  , caTrace
  , ingestEpisode
  , ingestTrace
  , induceRule
  , ruleConflicts
  , hebbianWeights
  , neighborhoodConfidence
  , queryResonanceSq
  , recallTopK
  , predictState
  , verifyAgainstRule
  , renderState
  , main
  ) where

import Data.Bits (shiftR, (.&.))
import Data.List (foldl', sortBy)
import Data.Ord (Down(..), comparing)
import Data.Ratio (Ratio, (%))

type Bit = Int        -- ^ Restricted to {0, 1}
type State = [Bit]    -- ^ Finite toroidal 1D CA ring
type Bipolar = [Int]  -- ^ Restricted to {-1, +1}
type Rule = Int       -- ^ Elementary CA rule number in [0..255]

-- | Per-cell neuro-symbolic arbitration provenance.
data Provenance
  = SymbolicExact
  | EpisodeReplay
  | NeuroHebbian
  | PriorZero
  deriving (Eq, Show)

-- | Exact transition counts (zeroCount, oneCount) for neighborhood k in [0..7].
type Support = (Integer, Integer)

data Episode = Episode
  { epId        :: !Int
  , epTick      :: !Int
  , epInput     :: !State
  , epNext      :: !State
  , epBipolar   :: !Bipolar
  , epBound     :: !Bipolar  -- ^ HD key-value binding: bind(input, shift1(next))
  } deriving (Eq, Show)

data MemoryEngine = MemoryEngine
  { memWidth    :: !Int
  , memNextId   :: !Int
  , memEpisodes :: ![Episode]        -- ^ Stored newest-first
  , memSupports :: ![Support]        -- ^ Length 8, indexed by neighborhood 0..7
  , memSuperpos :: ![Integer]        -- ^ Exact integer HD superposition memory vector
  } deriving (Eq, Show)

data RecallResult = RecallResult
  { recEpisode     :: !Episode
  , recHammingSim  :: !Int
  , recDotProduct  :: !Integer
  , recResonanceSq :: !(Ratio Integer)
  } deriving (Eq, Show)

data StepPrediction = StepPrediction
  { predBits       :: !State
  , predProvenance :: ![Provenance]
  } deriving (Eq, Show)

emptyEngine :: Int -> MemoryEngine
emptyEngine w = MemoryEngine
  { memWidth    = max 1 w
  , memNextId   = 0
  , memEpisodes = []
  , memSupports = replicate 8 (0, 0)
  , memSuperpos = replicate (max 1 w) 0
  }

-- | Map binary {0,1} to bipolar {-1,+1}.
toBipolar :: State -> Bipolar
toBipolar = map (\b -> if b == 0 then (-1) else 1)

-- | Toroidal shift right by 1 position.
shiftRight1 :: [a] -> [a]
shiftRight1 [] = []
shiftRight1 xs = last xs : init xs

-- | HD elementwise binding on bipolar vectors.
bindVec :: Bipolar -> Bipolar -> Bipolar
bindVec = zipWith (*)

-- | Exact integer dot product.
dotVec :: [Integer] -> [Integer] -> Integer
dotVec a b = foldl' (+) 0 (zipWith (*) a b)

-- | Extract radius-1 toroidal neighborhood index in [0..7] at each cell.
neighborhoods :: State -> [Int]
neighborhoods [] = []
neighborhoods xs =
  let n = length xs
      at i = xs !! (i `mod` n)
  in [ 4 * at (i - 1) + 2 * at i + at (i + 1) | i <- [0 .. n - 1] ]

-- | Deterministic 1-step Elementary Cellular Automaton transition.
caStep :: Rule -> State -> State
caStep rule st = map (\k -> (rule `shiftR` k) .&. 1) (neighborhoods st)

-- | Generate a sequence of T transition pairs starting from an initial state.
caTrace :: Rule -> Int -> State -> [(Int, State, State)]
caTrace rule ticks s0 = go 0 s0
  where
    go t cur
      | t >= ticks = []
      | otherwise  =
          let nxt = caStep rule cur
          in (t, cur, nxt) : go (t + 1) nxt

-- | Update the length-8 exact support histogram with one (neighborhood, nextBit) observation.
bumpSupport :: [Support] -> (Int, Bit) -> [Support]
bumpSupport sups (k, b) =
  [ if i == k
       then if b == 0 then (z + 1, o) else (z, o + 1)
       else s
  | (i, s@(z, o)) <- zip [0 ..] sups
  ]

-- | Ingest a single observed CA transition episode into both symbolic and HD stores.
ingestEpisode :: MemoryEngine -> Int -> State -> State -> MemoryEngine
ingestEpisode eng tick inp nxt =
  let w     = memWidth eng
      eid   = memNextId eng
      bipIn = toBipolar inp
      bipNx = toBipolar nxt
      bound = bindVec bipIn (shiftRight1 bipNx)
      ep    = Episode
        { epId      = eid
        , epTick    = tick
        , epInput   = inp
        , epNext    = nxt
        , epBipolar = bipIn
        , epBound   = bound
        }
      obs   = zip (neighborhoods inp) nxt
      sups' = foldl' bumpSupport (memSupports eng) obs
      sup'  = zipWith (\acc v -> acc + fromIntegral v) (memSuperpos eng) (take w bound)
  in eng
       { memNextId   = eid + 1
       , memEpisodes = ep : memEpisodes eng
       , memSupports = sups'
       , memSuperpos = sup'
       }

-- | Ingest a full list of (tick, inputState, nextState) transitions.
ingestTrace :: MemoryEngine -> [(Int, State, State)] -> MemoryEngine
ingestTrace = foldl' (\e (t, s, s') -> ingestEpisode e t s s')

-- | Exact Hebbian weight per neighborhood: w[k] = count(1) - count(0).
hebbianWeights :: MemoryEngine -> [Integer]
hebbianWeights eng = [ o - z | (z, o) <- memSupports eng ]

-- | Exact rational confidence for neighborhood k: |count(1) - count(0)| / (count(0) + count(1)).
neighborhoodConfidence :: MemoryEngine -> Int -> Ratio Integer
neighborhoodConfidence eng k
  | k < 0 || k > 7 = 0 % 1
  | otherwise =
      let (z, o) = memSupports eng !! k
          total  = z + o
      in if total == 0 then 0 % 1 else abs (o - z) % total

-- | Neighborhood indices exhibiting contradictory observations (both 0 and 1 seen).
ruleConflicts :: MemoryEngine -> [Int]
ruleConflicts eng = [ k | (k, (z, o)) <- zip [0 ..] (memSupports eng), z > 0 && o > 0 ]

-- | Attempt symbolic rule induction. Returns (Just rule) iff all 8 neighborhoods
--   are observed at least once with zero conflicts.
induceRule :: MemoryEngine -> Maybe Rule
induceRule eng
  | any (\(z, o) -> (z == 0 && o == 0) || (z > 0 && o > 0)) (memSupports eng) = Nothing
  | otherwise =
      let bits = [ if o > 0 then 1 else 0 | (_, o) <- memSupports eng ]
          val  = foldl' (\acc (k, b) -> acc + b * (2 ^ k)) 0 (zip ([0 ..] :: [Int]) bits)
      in Just val

-- | Exact rational squared-cosine resonance proxy (zero floating-point):
--   dot(a,b)^2 / (||a||^2 * ||b||^2).
queryResonanceSq :: Bipolar -> Bipolar -> Ratio Integer
queryResonanceSq a b =
  let a' = map fromIntegral a
      b' = map fromIntegral b
      d  = dotVec a' b'
      na = dotVec a' a'
      nb = dotVec b' b'
  in if na == 0 || nb == 0 then 0 % 1 else (d * d) % (na * nb)

-- | Retrieve top-K closest episodes ranked by exact Hamming similarity,
--   breaking ties by recency (higher epId first).
recallTopK :: MemoryEngine -> Int -> State -> [RecallResult]
recallTopK eng k q =
  let qBip  = toBipolar q
      qInt  = map fromIntegral qBip
      score ep =
        let hSim = length [ () | (a, b) <- zip q (epInput ep), a == b ]
            dp   = dotVec qInt (map fromIntegral (epBipolar ep))
            res  = queryResonanceSq qBip (epBipolar ep)
        in RecallResult ep hSim dp res
      ranked = sortBy (comparing (\r -> (Down (recHammingSim r), Down (epId (recEpisode r)))))
                      (map score (memEpisodes eng))
  in take (max 0 k) ranked

-- | Neuro-symbolic arbitration gate predicting the next CA state for a query.
--   Priority:
--     1. SymbolicExact (conflict-free observed neighborhood rule)
--     2. EpisodeReplay (exact full-state episodic hit)
--     3. NeuroHebbian  (sign of exact integer Hebbian weight)
--     4. PriorZero     (unseen with zero net weight)
predictState :: MemoryEngine -> State -> StepPrediction
predictState eng q =
  let exactHit = case [ ep | ep <- memEpisodes eng, epInput ep == q ] of
                   (ep : _) -> Just (epNext ep)
                   []       -> Nothing
      sups     = memSupports eng
      decideCell (i, k) =
        let (z, o) = sups !! k
            w      = o - z
        in if z > 0 && o == 0
              then (0, SymbolicExact)
           else if o > 0 && z == 0
              then (1, SymbolicExact)
           else case exactHit of
                  Just nxt -> (nxt !! i, EpisodeReplay)
                  Nothing
                    | w > 0     -> (1, NeuroHebbian)
                    | w < 0     -> (0, NeuroHebbian)
                    | otherwise -> (0, PriorZero)
      decisions = map decideCell (zip [0 ..] (neighborhoods q))
  in StepPrediction (map fst decisions) (map snd decisions)

-- | Count exact matching cells between prediction and ground-truth rule step.
verifyAgainstRule :: Rule -> State -> StepPrediction -> (Int, Int)
verifyAgainstRule rule q predStep =
  let truth   = caStep rule q
      matches = length [ () | (p, t) <- zip (predBits predStep) truth, p == t ]
  in (matches, length truth)

renderState :: State -> String
renderState = map (\b -> if b == 0 then '.' else '#')

main :: IO ()
main = do
  let width     = 16
      rule      = 110
      ticks     = 12
      seed      = [ if i == 15 then 1 else 0 | i <- [0 .. width - 1] ]
      trace     = caTrace rule ticks seed
      engine    = ingestTrace (emptyEngine width) trace
      query     = caStep rule (let (_, _, nxt) = last trace in nxt)
      top3      = recallTopK engine 3 query
      predOut   = predictState engine query
      (ok, tot) = verifyAgainstRule rule query predOut
  putStrLn $ "CA Rule Ground Truth : " ++ show rule
  putStrLn $ "Episodes Ingested    : " ++ show (length (memEpisodes engine))
  putStrLn $ "Induced Rule         : " ++ show (induceRule engine)
  putStrLn $ "Rule Conflicts       : " ++ show (ruleConflicts engine)
  putStrLn $ "Hebbian Weights[0..7]: " ++ show (hebbianWeights engine)
  putStrLn $ "HD Superposition     : " ++ show (memSuperpos engine)
  putStrLn $ "Query State          : " ++ renderState query
  putStrLn $ "Predicted Next       : " ++ renderState (predBits predOut)
  putStrLn $ "Ground Truth Next    : " ++ renderState (caStep rule query)
  putStrLn $ "Verification Matches : " ++ show ok ++ "/" ++ show tot
  putStrLn "Top-3 Episodic Recalls:"
  mapM_ (\r -> putStrLn $
    "  ep#" ++ show (epId (recEpisode r))
    ++ " hSim=" ++ show (recHammingSim r)
    ++ " dot=" ++ show (recDotProduct r)
    ++ " resSq=" ++ show (recResonanceSq r)
    ++ " in=" ++ renderState (epInput (recEpisode r))) top3
