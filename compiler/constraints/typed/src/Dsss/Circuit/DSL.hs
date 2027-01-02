{-# LANGUAGE DataKinds #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE TypeOperators #-}
{-# LANGUAGE TypeFamilies #-}
{-# LANGUAGE UndecidableInstances #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE TypeApplications #-}
{-# LANGUAGE NoStarIsType #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE ConstraintKinds #-}

module Dsss.Circuit.DSL where

import GHC.TypeNats
import GHC.TypeLits (TypeError, ErrorMessage(..))
import Data.Proxy
import Dsss.Circuit.TypeNat (NonZero)

-- | Core Circuit GADT mapping input width 'i' to output width 'o'
data Circuit (i :: Nat) (o :: Nat) where
  Id    :: (KnownNat n, NonZero n) => Circuit n n
  Split :: (KnownNat n, NonZero n) => Circuit n (n + n)
  Join  :: (KnownNat n, NonZero n) => Circuit (n + n) n
  And   :: (KnownNat n, NonZero n) => Circuit (2 * n) n
  Or    :: (KnownNat n, NonZero n) => Circuit (2 * n) n
  Xor   :: (KnownNat n, NonZero n) => Circuit (2 * n) n
  Not   :: (KnownNat n, NonZero n) => Circuit n n
  Reg   :: (KnownNat n, NonZero n) => Circuit n n
  (:***:) :: Circuit i1 o1 -> Circuit i2 o2 -> Circuit (i1 + i2) (o1 + o2)
  (:>>>:) :: Circuit i m -> Circuit m o -> Circuit i o

infixr 5 :>>>:
infixr 6 :***:

-- | Enforce exact wiring with custom diagnostics
type family CheckWire (m1 :: Nat) (m2 :: Nat) :: Nat where
  CheckWire m m   = m
  CheckWire m1 m2 = TypeError
    ( 'Text "Circuit Topology Error: Wiring Invariant Violation"
    ':$$: 'Text "================================================="
    ':$$: 'Text "Upstream output bus width:   " ':<>: 'ShowType m1
    ':$$: 'Text "Downstream input bus width:  " ':<>: 'ShowType m2
    ':$$: 'Text "Cannot safely bridge "
          ':<>: 'ShowType m1 ':<>: 'Text " wires to "
          ':<>: 'ShowType m2 ':<>: 'Text " terminals."
    )

-- | Example: 64-bit bounded ALU state pipeline
aluPipeline :: Circuit 128 64
aluPipeline = (Xor :: Circuit 128 64) :>>>: (Reg :: Circuit 64 64) :>>>: (Not :: Circuit 64 64)

widths :: forall i o. Circuit i o -> (Integer,Integer)
widths Id = let n = toInteger (natVal (Proxy @i)) in (n,n)
widths Not = let n = toInteger (natVal (Proxy @i)) in (n,n)
widths Reg = let n = toInteger (natVal (Proxy @i)) in (n,n)
widths Split = let n = toInteger (natVal (Proxy @i)) in (n,2*n)
widths Join = let n = toInteger (natVal (Proxy @o)) in (2*n,n)
widths And = let n = toInteger (natVal (Proxy @o)) in (2*n,n)
widths Or = let n = toInteger (natVal (Proxy @o)) in (2*n,n)
widths Xor = let n = toInteger (natVal (Proxy @o)) in (2*n,n)
widths (a :***: b) = let (i,o)=widths a; (j,p)=widths b in (i+j,o+p)
widths (a :>>>: b) = (fst (widths a),snd (widths b))
