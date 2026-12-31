-- SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
module OmegaTypes (StageError(..)) where

data StageError = StageUnimplemented String | StageFailed String deriving (Show, Eq)
