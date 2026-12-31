-- ════════════════════════════════════════════════════════════════
-- LINEAR OBJECT — Enforceable ownership semantics for ERRANT-GGML
-- and SNAKLTALK resources.
--
-- Every owned computational resource carries:
--   OBJECT_ID, RESOURCE_KIND, OWNER_CAPABILITY, WORLD_ID,
--   WORLD_EPOCH, WORKER_LEASE, BORROW_STATE, CONTENT_SEAL,
--   LIFECYCLE_STATE.
--
-- Lifecycle operations: ALLOCATE, BORROW, RETURN, TRANSFER,
-- SEAL, DROP, REVOKE, PRUNE.
--
-- Rules enforced:
-- * Unique ownership (one owner per object; no duplicates).
-- * Bounded borrowing (a mutable borrow excludes all other
--   borrows; shared borrows exclude a mutable borrow).
-- * Deterministic resource release (DROP is terminal; use
--   after DROP, after TRANSFER (by the old owner), or after
--   REVOKE is rejected).
-- * A reference is not ownership: copying a reference (an
--   ObjectId) does not duplicate ownership authority; only
--   TRANSFER changes the owner, and only the current owner
--   may transfer.
-- * A content hash establishes integrity relative to a trusted
--   reference; it is not ownership authority.
--
-- Base only. No new dependencies. No duplicate kernel: the
-- content seal reuses the native SEDP-002 SHA-256.
-- ════════════════════════════════════════════════════════════════
module LinearObject where

import Sha256 (sha256Hex)
import Data.Char (ord)

-- ════════════════════════════════════════════════════════════════
-- RESOURCE RECORD
-- ════════════════════════════════════════════════════════════════

type ObjectId = String

data ResourceKind
    = TensorKind
    | KernelCapKind
    | ExpertKind
    | RouterKind
    | ModelKind
    | AgentKind
    deriving (Show, Eq)

-- | An ownership capability token. The owner holds this token;
-- presenting it is what authorizes an operation. A reference
-- (an ObjectId) is not a capability.
newtype OwnerCapability = OwnerCapability String
    deriving (Show, Eq)

type WorldId = String
type WorldEpoch = Int

-- | A worker lease: which worker holds the resource, and the
-- (logical) time at which the lease expires. A lease is
-- explicit and bounded; an expired lease authorizes nothing.
data WorkerLease
    = NoLease
    | WorkerLease { leaseWorker :: String, leaseExpiry :: Int }
    deriving (Show, Eq)

-- | Borrow state. A mutable borrow is exclusive; shared borrows
-- are counted and exclude a mutable borrow.
data BorrowState
    = NotBorrowed
    | BorrowedShared Int
    | BorrowedMutable String
    deriving (Show, Eq)

type ContentSeal = String

data LifecycleState
    = Allocated
    | Borrowed
    | Sealed
    | Dropped
    | Revoked
    | Pruned
    deriving (Show, Eq)

data ResourceRecord = ResourceRecord
    { objectId :: ObjectId
    , resourceKind :: ResourceKind
    , ownerCapability :: OwnerCapability
    , worldId :: WorldId
    , worldEpoch :: WorldEpoch
    , workerLease :: WorkerLease
    , borrowState :: BorrowState
    , contentSeal :: ContentSeal
    , lifecycleState :: LifecycleState
    } deriving (Show, Eq)

-- | The registry: an association list of live records. (Base
-- only; Data.Map is in containers, not base.)
type Registry = [ResourceRecord]

-- ════════════════════════════════════════════════════════════════
-- CONTENT SEAL (integrity, not ownership)
-- ════════════════════════════════════════════════════════════════

-- | Compute the content seal of a resource description: the
-- SHA-256 of the canonical (kind, world, epoch, payload)
-- encoding. This establishes integrity relative to a trusted
-- reference; it does not confer ownership.
computeContentSeal :: ResourceKind -> WorldId -> WorldEpoch -> String -> ContentSeal
computeContentSeal kind wid epoch payload =
    sha256Hex (map ord (show kind ++ "|" ++ wid ++ "|" ++ show epoch ++ "|" ++ payload))

-- ════════════════════════════════════════════════════════════════
-- REGISTRY HELPERS
-- ════════════════════════════════════════════════════════════════

lookupRecord :: ObjectId -> Registry -> Maybe ResourceRecord
lookupRecord _ [] = Nothing
lookupRecord oid (r : rs)
    | objectId r == oid = Just r
    | otherwise = lookupRecord oid rs

replaceRecord :: ResourceRecord -> Registry -> Registry
replaceRecord _ [] = []
replaceRecord r (x : xs)
    | objectId x == objectId r = r : xs
    | otherwise = x : replaceRecord r xs

removeRecord :: ObjectId -> Registry -> Registry
removeRecord _ [] = []
removeRecord oid (x : xs)
    | objectId x == oid = xs
    | otherwise = x : removeRecord oid xs

-- | The caller must present the current owner's capability.
-- A reference (ObjectId) alone authorizes nothing.
requireOwner :: OwnerCapability -> ResourceRecord -> Either String ()
requireOwner cap rec
    | cap == ownerCapability rec = Right ()
    | otherwise = Left "UNAUTHORIZED_WORKER: capability does not match the current owner"

-- | A resource is usable only while it is Allocated, Borrowed,
-- or Sealed. Dropped, Revoked, and Pruned are terminal.
requireLive :: ResourceRecord -> Either String ()
requireLive rec =
    case lifecycleState rec of
      Allocated -> Right ()
      Borrowed -> Right ()
      Sealed -> Right ()
      Dropped -> Left "USE_AFTER_DROP: resource has been dropped"
      Revoked -> Left "USE_AFTER_REVOKE: capability has been revoked"
      Pruned -> Left "USE_AFTER_PRUNE: resource has been pruned"

-- | A lease is valid only while it has not expired (logical
-- time `now` must be strictly before the expiry).
requireLeaseValid :: Int -> ResourceRecord -> Either String ()
requireLeaseValid now rec =
    case workerLease rec of
      NoLease -> Right ()
      WorkerLease _ expiry
        | now < expiry -> Right ()
        | otherwise -> Left "EXPIRED_BORROW: worker lease has expired"

-- ════════════════════════════════════════════════════════════════
-- LIFECYCLE OPERATIONS
-- ════════════════════════════════════════════════════════════════

-- | ALLOCATE: create a new owned resource. Fails if the
-- ObjectId already exists (DUPLICATE_OWNERSHIP).
allocate :: ObjectId -> ResourceKind -> OwnerCapability -> WorldId -> WorldEpoch -> String -> Registry -> Either String Registry
allocate oid kind cap wid epoch payload reg =
    case lookupRecord oid reg of
      Just _ -> Left "DUPLICATE_OWNERSHIP: ObjectId already exists in the registry"
      Nothing ->
        let rec = ResourceRecord
              { objectId = oid
              , resourceKind = kind
              , ownerCapability = cap
              , worldId = wid
              , worldEpoch = epoch
              , workerLease = NoLease
              , borrowState = NotBorrowed
              , contentSeal = computeContentSeal kind wid epoch payload
              , lifecycleState = Allocated
              }
        in Right (rec : reg)

-- | BORROW (shared): take a shared borrow. Fails if the
-- resource is not live, if a mutable borrow is held, or if
-- the caller's lease is expired. A shared borrow does not
-- transfer ownership.
borrowShared :: OwnerCapability -> ObjectId -> Int -> Registry -> Either String Registry
borrowShared cap oid now reg =
    case lookupRecord oid reg of
      Nothing -> Left "STALE_WORLD_HANDLE: no such object in this world"
      Just rec -> do
        requireOwner cap rec
        requireLive rec
        requireLeaseValid now rec
        case borrowState rec of
          BorrowedMutable _ -> Left "CONFLICTING_MUTABLE_BORROWS: a mutable borrow is already held"
          BorrowedShared n -> Right (replaceRecord rec { borrowState = BorrowedShared (n + 1), lifecycleState = Borrowed } reg)
          NotBorrowed -> Right (replaceRecord rec { borrowState = BorrowedShared 1, lifecycleState = Borrowed } reg)

-- | BORROW (mutable): take the exclusive mutable borrow. Fails
-- if any borrow (shared or mutable) is already held.
borrowMutable :: OwnerCapability -> ObjectId -> String -> Int -> Registry -> Either String Registry
borrowMutable cap oid borrower now reg =
    case lookupRecord oid reg of
      Nothing -> Left "STALE_WORLD_HANDLE: no such object in this world"
      Just rec -> do
        requireOwner cap rec
        requireLive rec
        requireLeaseValid now rec
        case borrowState rec of
          NotBorrowed -> Right (replaceRecord rec { borrowState = BorrowedMutable borrower, lifecycleState = Borrowed } reg)
          BorrowedShared _ -> Left "CONFLICTING_MUTABLE_BORROWS: shared borrows are already held"
          BorrowedMutable _ -> Left "CONFLICTING_MUTABLE_BORROWS: a mutable borrow is already held"

-- | RETURN: release one borrow (shared count decremented, or
-- the mutable borrow released). Fails if nothing is borrowed.
returnBorrow :: OwnerCapability -> ObjectId -> Registry -> Either String Registry
returnBorrow cap oid reg =
    case lookupRecord oid reg of
      Nothing -> Left "STALE_WORLD_HANDLE: no such object in this world"
      Just rec -> do
        requireOwner cap rec
        requireLive rec
        case borrowState rec of
          NotBorrowed -> Left "EXPIRED_BORROW: nothing is borrowed to return"
          BorrowedShared 1 -> Right (replaceRecord rec { borrowState = NotBorrowed, lifecycleState = Allocated } reg)
          BorrowedShared n -> Right (replaceRecord rec { borrowState = BorrowedShared (n - 1) } reg)
          BorrowedMutable _ -> Right (replaceRecord rec { borrowState = NotBorrowed, lifecycleState = Allocated } reg)

-- | TRANSFER: change the owner. Only the current owner may
-- transfer, the resource must be live and not borrowed, and
-- the new owner must differ. After transfer, the old owner's
-- capability no longer authorizes anything (USE_AFTER_TRANSFER).
transfer :: OwnerCapability -> ObjectId -> OwnerCapability -> Registry -> Either String Registry
transfer cap oid newCap reg =
    case lookupRecord oid reg of
      Nothing -> Left "STALE_WORLD_HANDLE: no such object in this world"
      Just rec -> do
        requireOwner cap rec
        requireLive rec
        case borrowState rec of
          NotBorrowed ->
            if newCap == cap
              then Left "TRANSFER: new owner must differ from the current owner"
              else Right (replaceRecord rec { ownerCapability = newCap } reg)
          _ -> Left "TRANSFER: resource is borrowed; resolve borrows before transferring"

-- | SEAL: record the content seal and mark the resource Sealed.
-- The seal is integrity evidence, not ownership authority.
sealResource :: OwnerCapability -> ObjectId -> Registry -> Either String Registry
sealResource cap oid reg =
    case lookupRecord oid reg of
      Nothing -> Left "STALE_WORLD_HANDLE: no such object in this world"
      Just rec -> do
        requireOwner cap rec
        requireLive rec
        Right (replaceRecord rec { lifecycleState = Sealed } reg)

-- | DROP: deterministically release the resource. Terminal.
-- A second DROP is DOUBLE_DROP and is rejected.
dropResource :: OwnerCapability -> ObjectId -> Registry -> Either String Registry
dropResource cap oid reg =
    case lookupRecord oid reg of
      Nothing -> Left "STALE_WORLD_HANDLE: no such object in this world"
      Just rec -> do
        requireOwner cap rec
        case lifecycleState rec of
          Dropped -> Left "DOUBLE_DROP: resource has already been dropped"
          Revoked -> Left "USE_AFTER_REVOKE: capability has been revoked"
          Pruned -> Left "USE_AFTER_PRUNE: resource has been pruned"
          _ -> Right (replaceRecord rec { lifecycleState = Dropped, borrowState = NotBorrowed, workerLease = NoLease } reg)

-- | REVOKE: revoke the owner's capability. Terminal for that
-- capability; the resource remains in the registry as Revoked
-- (evidence is preserved, authority is not).
revokeResource :: OwnerCapability -> ObjectId -> Registry -> Either String Registry
revokeResource cap oid reg =
    case lookupRecord oid reg of
      Nothing -> Left "STALE_WORLD_HANDLE: no such object in this world"
      Just rec -> do
        requireOwner cap rec
        case lifecycleState rec of
          Revoked -> Left "USE_AFTER_REVOKE: capability has already been revoked"
          Dropped -> Left "USE_AFTER_DROP: resource has already been dropped"
          Pruned -> Left "USE_AFTER_PRUNE: resource has been pruned"
          _ -> Right (replaceRecord rec { lifecycleState = Revoked, borrowState = NotBorrowed, workerLease = NoLease } reg)

-- | Grant (or replace) a worker lease on a resource. The lease
-- is explicit and bounded (expiry is a logical time).
grantLease :: OwnerCapability -> ObjectId -> String -> Int -> Registry -> Either String Registry
grantLease cap oid worker expiry reg =
    case lookupRecord oid reg of
      Nothing -> Left "STALE_WORLD_HANDLE: no such object in this world"
      Just rec -> do
        requireOwner cap rec
        requireLive rec
        Right (replaceRecord rec { workerLease = WorkerLease worker expiry } reg)

-- | PRUNE: remove from the registry every resource that is in
-- a terminal state (Dropped, Revoked, Pruned) or whose lease
-- has expired at logical time `now`. Returns the pruned
-- registry and the list of pruned ObjectIds (evidence is
-- preserved by the caller; pruning removes the live handle,
-- not the durable record). Unresolved obligations (a live,
-- borrowed, or sealed resource) are never pruned.
prune :: Int -> Registry -> (Registry, [ObjectId])
prune now reg =
    let (keep, pruned) = foldr step ([], []) reg
    in (keep, pruned)
  where
    step rec (keepAcc, prunedAcc) =
        case lifecycleState rec of
          Dropped -> (keepAcc, objectId rec : prunedAcc)
          Revoked -> (keepAcc, objectId rec : prunedAcc)
          Pruned -> (keepAcc, objectId rec : prunedAcc)
          _ -> case workerLease rec of
                 WorkerLease _ expiry
                   | now >= expiry -> (keepAcc, objectId rec : prunedAcc)
                 _ -> (rec : keepAcc, prunedAcc)

-- | Count live (non-terminal) resources. A leak is a live
-- resource that was never dropped, revoked, or pruned.
liveCount :: Registry -> Int
liveCount reg = length [ r | r <- reg, lifecycleState r `elem` [Allocated, Borrowed, Sealed] ]
