{-# LANGUAGE DataKinds #-}
module Wire where
import Dsss.Circuit.DSL
bad :: Circuit 1 2
bad = (Id :: Circuit 1 1) :>>>: (Id :: Circuit 2 2)
