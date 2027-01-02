--
-- Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC
-- All rights reserved.

{-# LANGUAGE BinaryLiterals #-}
{-# LANGUAGE DataKinds #-}
{-# LANGUAGE KindSignatures #-}
{-# LANGUAGE NumericUnderscores #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE TypeApplications #-}
{-# LANGUAGE TypeFamilies #-}

module MarlborgWorm.Hardware.SovereignShiftTruncator
  ( sovereignShiftTruncator
  , thetaFixed
  , topEntity
  ) where

import Clash.Prelude
import Clash.Explicit.Testbench

-- | Fixed-point parameters matching our SPICE implementation
-- theta = 89/2462, scaled by 2^12 = 4096
-- Result: floor(89 * 4096 / 2462) = 148
type ScalingFactor = 4096
type Numerator = 89
type Denominator = 2462
type FractionalBits = 12

-- | Division state for non-restoring algorithm
data TrState = TrState
  { remainder :: Unsigned 32
  , quotient  :: Unsigned 12
  , bitCnt    :: Index 13
  } deriving (Show, Eq, Generic, NFDataX)

initialState :: TrState
initialState = TrState
  { remainder = fromIntegral (89 * 4096 :: Integer)
  , quotient  = 0
  , bitCnt    = 12
  }

-- | Single division step (non-restoring)
trStep :: TrState -> (TrState, Unsigned 12)
trStep st
  | bitCnt st == 0 = (initialState, quotient st)
  | otherwise =
      let rem = remainder st
          denom = fromIntegral (2462 :: Integer) :: Unsigned 32
          (remNext, qBit) =
            if rem >= denom
              then (rem - denom, 1 :: Unsigned 1)
              else (rem, 0)
          remShifted = remNext `shiftL` 1
          qNext = (quotient st `shiftL` 1) .|. resize qBit
          bcNext = bitCnt st - 1
      in (TrState remShifted qNext bcNext, 0)

-- | Sovereign shift truncator: computes floor(theta * 2^12) where theta = 89/2462
sovereignShiftTruncator
  :: Clock System
  -> Reset System
  -> Enable System
  -> Signal System Bit
  -> Signal System (Unsigned 12)
sovereignShiftTruncator clk rst en _valid =
  mealy clk rst en trStep initialState (pure 0)

-- | Exposed output signal (for testbenches)
thetaFixed
  :: Clock System
  -> Reset System
  -> Enable System
  -> Signal System Bit
  -> Signal System (Unsigned 12)
thetaFixed = sovereignShiftTruncator

-- | Synthesis annotation (required for Clash -> SystemVerilog generation)
topEntity
  :: Clock System
  -> Reset System
  -> Enable System
  -> Signal System Bit
  -> Signal System (Unsigned 12)
topEntity = thetaFixed
{-# ANN topEntity
  (Synthesize
    { t_name   = "SovereignShiftTruncator"
    , t_inputs = [ PortName "clk"
                 , PortName "rst"
                 , PortName "en"
                 , PortName "valid"
                 ]
    , t_output = PortName "thetaFixed"
    }) #-}
