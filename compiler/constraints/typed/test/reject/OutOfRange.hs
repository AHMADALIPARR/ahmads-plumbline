{-# LANGUAGE DataKinds, ConstraintKinds, FlexibleContexts, TypeApplications #-}
module OutOfRange where
import Dsss.Circuit.TypeNat
import Data.Proxy
valid :: Fits i n => Proxy i -> Proxy n -> ()
valid _ _ = ()
bad :: ()
bad = valid (Proxy @2) (Proxy @2)
