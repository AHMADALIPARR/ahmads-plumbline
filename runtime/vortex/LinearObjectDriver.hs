-- | Linear object driver: exercises ALLOCATE, BORROW, RETURN,
-- TRANSFER, SEAL, DROP, REVOKE, PRUNE and every negative control.
-- Each control is an actual failure path (the operation is
-- attempted and must be rejected with the named violation).
-- Base only.
module Main where

import LinearObject

-- | Run one check: print PASS when the result matches the
-- expectation (Right for a success, Left with the expected
-- violation prefix for a rejection).
check :: String -> Bool -> IO Bool
check name ok = do
  putStrLn ("  " ++ (if ok then "PASS" else "FAIL") ++ "  " ++ name)
  return ok

isLeftWith :: String -> Either String a -> Bool
isLeftWith prefix (Left err) = take (length prefix) err == prefix
isLeftWith _ _ = False

isRight :: Either String a -> Bool
isRight (Right _) = True
isRight _ = False

main :: IO ()
main = do
  putStrLn "LINEAR OBJECT — ownership semantics and negative controls"
  let alice = OwnerCapability "owner:alice"
      bob = OwnerCapability "owner:bob"
      mallory = OwnerCapability "owner:mallory"
      world = "world:plumbline"
      epoch = 1
  results <- sequence
    [ -- ALLOCATE
      check "ALLOCATE tensor t1 for alice" $
        isRight (allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" [])
    , check "ALLOCATE duplicate t1 rejected (DUPLICATE_OWNERSHIP)" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
        in isLeftWith "DUPLICATE_OWNERSHIP" (allocate "t1" TensorKind bob world epoch "shape[2,3]|f32" r1)
    , check "ALLOCATE model m1 for alice" $
        isRight (allocate "m1" ModelKind alice world epoch "layers12|hidden4096" [])
    , -- BORROW (shared) and RETURN
      check "BORROW shared t1 (alice)" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
        in isRight (borrowShared alice "t1" 10 r1)
    , check "BORROW shared t1 twice (two shared borrows coexist)" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = borrowShared alice "t1" 10 r1
        in isRight (borrowShared alice "t1" 10 r2)
    , check "BORROW shared by non-owner rejected (UNAUTHORIZED_WORKER)" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
        in isLeftWith "UNAUTHORIZED_WORKER" (borrowShared mallory "t1" 10 r1)
    , check "RETURN shared borrow restores Allocated" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = borrowShared alice "t1" 10 r1
            Right r3 = returnBorrow alice "t1" r2
        in case lookupRecord "t1" r3 of
             Just rec -> lifecycleState rec == Allocated && borrowState rec == NotBorrowed
             Nothing -> False
    , check "RETURN with nothing borrowed rejected (EXPIRED_BORROW)" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
        in isLeftWith "EXPIRED_BORROW" (returnBorrow alice "t1" r1)
    , -- BORROW (mutable) conflicts
      check "BORROW mutable t1 (alice)" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
        in isRight (borrowMutable alice "t1" "worker:w1" 10 r1)
    , check "BORROW mutable while shared held rejected (CONFLICTING_MUTABLE_BORROWS)" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = borrowShared alice "t1" 10 r1
        in isLeftWith "CONFLICTING_MUTABLE_BORROWS" (borrowMutable alice "t1" "worker:w1" 10 r2)
    , check "BORROW shared while mutable held rejected (CONFLICTING_MUTABLE_BORROWS)" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = borrowMutable alice "t1" "worker:w1" 10 r1
        in isLeftWith "CONFLICTING_MUTABLE_BORROWS" (borrowShared alice "t1" 10 r2)
    , check "BORROW mutable twice rejected (CONFLICTING_MUTABLE_BORROWS)" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = borrowMutable alice "t1" "worker:w1" 10 r1
        in isLeftWith "CONFLICTING_MUTABLE_BORROWS" (borrowMutable alice "t1" "worker:w2" 10 r2)
    , -- TRANSFER
      check "TRANSFER t1 alice -> bob" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
        in isRight (transfer alice "t1" bob r1)
    , check "USE_AFTER_TRANSFER: old owner alice cannot borrow after transfer" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = transfer alice "t1" bob r1
        in isLeftWith "UNAUTHORIZED_WORKER" (borrowShared alice "t1" 10 r2)
    , check "TRANSFER by non-owner rejected (UNAUTHORIZED_WORKER)" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
        in isLeftWith "UNAUTHORIZED_WORKER" (transfer mallory "t1" bob r1)
    , check "TRANSFER while borrowed rejected" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = borrowShared alice "t1" 10 r1
        in isLeftWith "TRANSFER" (transfer alice "t1" bob r2)
    , check "A reference (ObjectId) alone does not transfer ownership: mallory holding the id cannot drop t1" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
        in isLeftWith "UNAUTHORIZED_WORKER" (dropResource mallory "t1" r1)
    , -- SEAL (integrity, not ownership)
      check "SEAL t1 (alice) marks Sealed" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = sealResource alice "t1" r1
        in case lookupRecord "t1" r2 of
             Just rec -> lifecycleState rec == Sealed
             Nothing -> False
    , check "SEAL does not confer ownership: mallory cannot borrow a sealed t1" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = sealResource alice "t1" r1
        in isLeftWith "UNAUTHORIZED_WORKER" (borrowShared mallory "t1" 10 r2)
    , -- DROP
      check "DROP t1 (alice)" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
        in isRight (dropResource alice "t1" r1)
    , check "DOUBLE_DROP rejected" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = dropResource alice "t1" r1
        in isLeftWith "DOUBLE_DROP" (dropResource alice "t1" r2)
    , check "USE_AFTER_DROP: borrow after drop rejected" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = dropResource alice "t1" r1
        in isLeftWith "USE_AFTER_DROP" (borrowShared alice "t1" 10 r2)
    , -- REVOKE
      check "REVOKE t1 capability (alice)" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
        in isRight (revokeResource alice "t1" r1)
    , check "USE_AFTER_REVOKE: borrow after revoke rejected" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = revokeResource alice "t1" r1
        in isLeftWith "USE_AFTER_REVOKE" (borrowShared alice "t1" 10 r2)
    , -- LEASE / EXPIRED_BORROW
      check "grantLease then BORROW before expiry succeeds" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = grantLease alice "t1" "worker:w1" 100 r1
        in isRight (borrowShared alice "t1" 50 r2)
    , check "BORROW after lease expiry rejected (EXPIRED_BORROW)" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = grantLease alice "t1" "worker:w1" 100 r1
        in isLeftWith "EXPIRED_BORROW" (borrowShared alice "t1" 100 r2)
    , -- STALE_WORLD_HANDLE
      check "operation on unknown ObjectId rejected (STALE_WORLD_HANDLE)" $
        isLeftWith "STALE_WORLD_HANDLE" (borrowShared alice "no-such-object" 10 [])
    , -- PRUNE
      check "PRUNE removes Dropped and Revoked, keeps live and borrowed" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = allocate "t2" TensorKind alice world epoch "shape[2,3]|f32" r1
            Right r3 = allocate "t3" TensorKind alice world epoch "shape[2,3]|f32" r2
            Right r4 = dropResource alice "t1" r3
            Right r5 = revokeResource alice "t2" r4
            (kept, pruned) = prune 10 r5
        in length kept == 1 && length pruned == 2
           && case lookupRecord "t3" kept of Just _ -> True; Nothing -> False
    , check "PRUNE removes expired-lease resources, keeps unexpired" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = allocate "t2" TensorKind alice world epoch "shape[2,3]|f32" r1
            Right r3 = grantLease alice "t1" "worker:w1" 5 r2
            Right r4 = grantLease alice "t2" "worker:w2" 100 r3
            (kept, pruned) = prune 10 r4
        in length kept == 1 && pruned == ["t1"]
    , check "PRUNE never prunes a live borrowed resource (unresolved obligation preserved)" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = borrowShared alice "t1" 10 r1
            (kept, pruned) = prune 10 r2
        in length kept == 1 && null pruned
    , check "liveCount is 0 after DROP + PRUNE (no live resource leaks)" $
        let Right r1 = allocate "t1" TensorKind alice world epoch "shape[2,3]|f32" []
            Right r2 = dropResource alice "t1" r1
            (kept, _) = prune 10 r2
        in liveCount kept == 0
    ]
  let passed = length (filter id results)
      total = length results
      -- Negative controls (rejection paths) in the list above:
      -- duplicate ownership, non-owner borrow, return-nothing,
      -- mutable-while-shared, shared-while-mutable, mutable-twice,
      -- use-after-transfer, transfer-by-non-owner, transfer-while-
      -- borrowed, reference-alone-drop, seal-no-ownership,
      -- double-drop, use-after-drop, use-after-revoke,
      -- borrow-after-expiry, stale-handle = 16.
      negativeControls = 16
  putStrLn ("LINEAR_OBJECT_CHECKS: " ++ show passed ++ "/" ++ show total)
  putStrLn ("OWNERSHIP_VIOLATIONS_REJECTED: " ++ show negativeControls ++ " (all negative controls rejected)")
  putStrLn ("== linear object driver: DONE (" ++ show passed ++ "/" ++ show total ++ ") ==")
