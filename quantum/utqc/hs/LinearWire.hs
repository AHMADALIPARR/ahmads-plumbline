-- ════════════════════════════════════════════════════════════════
-- LINEAR WIRE — Linear resource law (port of the Rust
-- utqc-linear crate, pinned head 1071e10), integrated into the
-- existing LinearObject.hs registry (no duplicate registry).
--
-- Usage kinds: LINEAR = exactly once, AFFINE = at most once,
-- UNRESTRICTED = reusable.
--
-- CORRECTION to the Rust source (documented, not hidden):
-- The Rust ResourceTracker marks a qubit consumed after ONE
-- use (its default kind is Linear for every qubit), so a
-- second gate on the same logical qubit is rejected with
-- QubitAlreadyConsumed. That rejects valid sequential
-- circuits (H then X on the same qubit is the Rust test's
-- own "violation" case). A gate consumes an INPUT WIRE
-- VERSION and produces its SUCCESSOR: version v is consumed
-- exactly once, and the gate produces version v+1, which the
-- next gate consumes. Sequential gates on the same logical
-- qubit are valid; they consume successive versions.
-- * LINEAR: each version is consumed exactly once; a linear
--   wire whose final version is never consumed is a leak.
-- * AFFINE: each version is consumed at most once; an unused
--   affine wire is NOT a leak (the Rust verify_no_leaks had
--   this backwards — it flagged unused AFFINE wires and never
--   flagged unused LINEAR ones, and its default kind was
--   Linear so the check was dead code).
-- * UNRESTRICTED: a version may be consumed repeatedly.
-- Control qubits are read-only (not consumed), as in the
-- Rust check_circuit.
--
-- CORRECTION 2: the Rust LinearCheck::run maps ANY linear
-- error to CircuitError::QubitOutOfBounds(0,0), discarding
-- the actual error. Here the typed LinearError is preserved.
--
-- Base only. Uses LinearObject's Registry (no duplicate).
-- ════════════════════════════════════════════════════════════════
module LinearWire where

-- ════════════════════════════════════════════════════════════════
-- USAGE KINDS AND WIRE VERSIONS
-- ════════════════════════════════════════════════════════════════

data UsageKind
    = Linear
    | Affine
    | Unrestricted
    deriving (Show, Eq)

data LinearError
    = QubitAlreadyConsumed Int Int
    -- ^ qubit, version: this version was already consumed.
    | QubitNotAvailable Int
    -- ^ qubit index is out of scope.
    | ResourceLeak Int
    -- ^ a LINEAR qubit whose final version was never consumed.
    deriving (Show, Eq)

-- | Per-qubit wire state: the usage kind, the current
-- (latest) version, how many times the current version has
-- been consumed, and whether the wire has been read as a
-- control (a control read is a legitimate use: it does not
-- consume a version, but it means the wire was not left
-- unused).
data WireState = WireState
    { wireKind :: UsageKind
    , wireVersion :: Int
    , wireUsed :: Int
    , wireRead :: Bool
    } deriving (Show, Eq)

-- | The tracker: an association list from qubit index to its
-- wire state. The registry of OWNERSHIP lives in
-- LinearObject.hs; this is the per-wire VERSION state, not a
-- duplicate registry.
type WireTracker = [(Int, WireState)]

newTracker :: Int -> WireTracker
newTracker n = [ (q, WireState Linear 0 0 False) | q <- [0 .. n - 1] ]

lookupWire :: Int -> WireTracker -> Maybe WireState
lookupWire _ [] = Nothing
lookupWire q ((k, w) : rest)
    | q == k = Just w
    | otherwise = lookupWire q rest

setWire :: Int -> WireState -> WireTracker -> WireTracker
setWire _ _ [] = []
setWire q w ((k, x) : rest)
    | q == k = (k, w) : rest
    | otherwise = (k, x) : setWire q w rest

setKind :: Int -> UsageKind -> WireTracker -> Either LinearError WireTracker
setKind q k tr =
    case lookupWire q tr of
      Nothing -> Left (QubitNotAvailable q)
      Just w -> Right (setWire q w { wireKind = k } tr)

-- | Consume a wire version with a gate. The gate consumes the
-- current version and produces its successor (version + 1).
-- LINEAR and AFFINE versions are consumed at most once;
-- UNRESTRICTED versions may be consumed repeatedly. A
-- consumed version is never reused: the next gate consumes
-- the successor version.
consumeWire :: Int -> WireTracker -> Either LinearError WireTracker
consumeWire q tr =
    case lookupWire q tr of
      Nothing -> Left (QubitNotAvailable q)
      Just w ->
        case wireKind w of
          Linear
            | wireUsed w >= 1 -> Left (QubitAlreadyConsumed q (wireVersion w))
            | otherwise -> Right (setWire q w { wireVersion = wireVersion w + 1, wireUsed = 0 } tr)
          Affine
            | wireUsed w >= 1 -> Left (QubitAlreadyConsumed q (wireVersion w))
            | otherwise -> Right (setWire q w { wireVersion = wireVersion w + 1, wireUsed = 0 } tr)
          Unrestricted ->
            Right (setWire q w { wireVersion = wireVersion w + 1, wireUsed = 0 } tr)

-- | Read a wire (a control qubit): read-only, does not
-- consume a version. A control read on an out-of-scope qubit
-- is still an error. A read marks the wire as used (so a
-- control-only wire is not a leak).
readWire :: Int -> WireTracker -> Either LinearError WireTracker
readWire q tr =
    case lookupWire q tr of
      Nothing -> Left (QubitNotAvailable q)
      Just w -> Right (setWire q w { wireRead = True } tr)

-- | Verify no leaks: every LINEAR qubit must have been
-- consumed at least once (its final version consumed) or read
-- as a control. AFFINE and UNRESTRICTED qubits may be unused.
verifyNoLeaks :: WireTracker -> Either LinearError ()
verifyNoLeaks [] = Right ()
verifyNoLeaks ((q, w) : rest)
    | wireKind w == Linear && wireVersion w == 0 && not (wireRead w) = Left (ResourceLeak q)
    | otherwise = verifyNoLeaks rest

-- ════════════════════════════════════════════════════════════════
-- CIRCUIT CHECK (gates over wire versions)
-- ════════════════════════════════════════════════════════════════

-- | A gate in the wire-version model: single-qubit (target
-- consumed), double (control read-only, target consumed),
-- rotation (target consumed). This mirrors the Rust
-- check_circuit's control-read-only rule, with the version
-- correction.
data WireGate
    = SingleGate Int
    | DoubleGate Int Int
    -- ^ control, target
    | RotationGate Int
    deriving (Show, Eq)

checkCircuit :: Int -> [WireGate] -> Either LinearError WireTracker
checkCircuit n gates = go (newTracker n) gates
  where
    go tr [] = do
        verifyNoLeaks tr
        Right tr
    go tr (SingleGate t : gs) = consumeWire t tr >>= \tr' -> go tr' gs
    go tr (DoubleGate c t : gs) = do
        tr1 <- readWire c tr
        tr2 <- consumeWire t tr1
        go tr2 gs
    go tr (RotationGate t : gs) = consumeWire t tr >>= \tr' -> go tr' gs

-- | The dependency depth of a gate list over wire versions:
-- the longest chain of gates connected by a wire version.
-- (The Rust Circuit::depth returns the gate count, not the
-- actual dependency depth; the native Circuit.hs circuitDepth
-- computes the real depth. This is the wire-version analogue.)
wireDepth :: Int -> [WireGate] -> Int
wireDepth n gates = maximum (0 : [ d | (_, d) <- foldl step initDepths gates ])
  where
    initDepths = [ (q, 0) | q <- [0 .. n - 1] ]
    step depths (SingleGate t) = bump t depths
    step depths (DoubleGate c t) = bump t (bump c depths)
    step depths (RotationGate t) = bump t depths
    bump q depths =
        let d = maybe 0 id (lookup q depths) + 1
        in (q, d) : filter ((/= q) . fst) depths
