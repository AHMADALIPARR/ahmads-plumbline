-- | PUEIR-008 Liquid Haskell test for the exact Q(sqrt 2) Bell contracts.
-- Attempts to verify, via the refinement solver, that the Bell state
-- is exactly normalized (norm squared = 1) and its concurrence is
-- exactly 1, using rational arithmetic over Q(sqrt 2). No tolerance.
-- The Q(sqrt 2) operations are reflected so the solver can unfold them.
-- The property is stated via the record fields (rational part and
-- sqrt(2) coefficient), since the refinement language cannot apply
-- a data constructor in a predicate.
module ExactLiquidTest where

import Data.Ratio (Rational, (%))

-- | a + b*sqrt(2), rational coefficients. Record fields so the
-- refinement logic can refer to the components.
data Qsqrt2 = Qsqrt2 { qRat :: Rational, qSqrt :: Rational }
  deriving (Eq, Show)

{-@ reflect qAdd @-}
qAdd :: Qsqrt2 -> Qsqrt2 -> Qsqrt2
qAdd (Qsqrt2 a b) (Qsqrt2 c d) = Qsqrt2 (a + c) (b + d)

{-@ reflect qMul @-}
qMul :: Qsqrt2 -> Qsqrt2 -> Qsqrt2
qMul (Qsqrt2 a b) (Qsqrt2 c d) = Qsqrt2 (a * c + 2 * b * d) (a * d + b * c)

-- | 1/sqrt(2) = 0 + (1/2) sqrt(2).
{-@ reflect sqrt2Inv @-}
sqrt2Inv :: Qsqrt2
sqrt2Inv = Qsqrt2 0 (1 % 2)

-- | (sqrt(2)/2)^2 = 1/2, exactly. (rational part 1/2, sqrt part 0.)
{-@ bellAmpSq :: {v:Qsqrt2 | qRat v == 1/2 && qSqrt v == 0} @-}
bellAmpSq :: Qsqrt2
bellAmpSq = qMul sqrt2Inv sqrt2Inv

-- | Bell normalization: |a00|^2 + |a11|^2 = 1/2 + 1/2 = 1, exactly.
{-@ bellNormSq :: {v:Qsqrt2 | qRat v == 1 && qSqrt v == 0} @-}
bellNormSq :: Qsqrt2
bellNormSq = qAdd bellAmpSq bellAmpSq

-- | Bell concurrence: 2 * (a00*a11 - a01*a10) = 2 * (1/2) = 1, exactly.
{-@ bellConcurrence :: {v:Qsqrt2 | qRat v == 1 && qSqrt v == 0} @-}
bellConcurrence :: Qsqrt2
bellConcurrence = qMul (Qsqrt2 2 0) bellAmpSq
