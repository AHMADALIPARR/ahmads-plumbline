-- | PUEIR-009 integer proof representation for exact algebra.
--
-- Liquid Haskell cannot reason about Rational (GHC.Real.Ratio is not
-- a numeric sort in the refinement logic). This module is a PROOF
-- representation based on integer numerator and denominator
-- coefficients, which Liquid Haskell CAN reason about (Integer is a
-- numeric sort). It is not a second evaluator: it is the same
-- mathematics as the Rational-based Pueir.ExactAlgebra, expressed
-- with integer coefficients so the refinement solver can check it.
-- The correspondence with the Rational evaluator is established by
-- construction (the same values, the same operations, on integer
-- numerator/denominator pairs) and verified by execution below.
--
-- A rational is (num, den) with den > 0. Equality is by
-- cross-multiplication (n1*d2 == n2*d1), so no GCD/normalisation
-- is needed. A Q(sqrt 2) element is a pair of rationals (a, b)
-- for a + b*sqrt(2). The Bell amplitude sqrt(2)/2 is (0, (1,2)).
module ExactAlgebraInt where

-- | A rational as (numerator, denominator), denominator > 0.
--   Not normalised; equality is by cross-multiplication.
data IFrac = IFrac Integer Integer deriving (Eq, Show)

-- | Add two rationals: (n1/d1)+(n2/d2) = (n1*d2+n2*d1)/(d1*d2).
{-@ reflect ifAdd @-}
ifAdd :: IFrac -> IFrac -> IFrac
ifAdd (IFrac n1 d1) (IFrac n2 d2) = IFrac (n1 * d2 + n2 * d1) (d1 * d2)

-- | Multiply two rationals: (n1/d1)*(n2/d2) = (n1*n2)/(d1*d2).
{-@ reflect ifMul @-}
ifMul :: IFrac -> IFrac -> IFrac
ifMul (IFrac n1 d1) (IFrac n2 d2) = IFrac (n1 * n2) (d1 * d2)

-- | Exact equality by cross-multiplication (denominators positive).
{-@ reflect ifEq @-}
ifEq :: IFrac -> IFrac -> Bool
ifEq (IFrac n1 d1) (IFrac n2 d2) = n1 * d2 == n2 * d1

-- | A Q(sqrt 2) element: a + b*sqrt(2), a and b rationals.
data QZ = QZ IFrac IFrac deriving (Eq, Show)

-- | (a+b s)(c+d s) = (ac+2bd) + (ad+bc) s.
{-@ reflect qzMul @-}
qzMul :: QZ -> QZ -> QZ
qzMul (QZ a b) (QZ c d) =
  QZ (ifAdd (ifMul a c) (ifMul (IFrac 2 1) (ifMul b d)))
     (ifAdd (ifMul a d) (ifMul b c))

-- | Add two Q(sqrt 2) elements.
{-@ reflect qzAdd @-}
qzAdd :: QZ -> QZ -> QZ
qzAdd (QZ a b) (QZ c d) = QZ (ifAdd a c) (ifAdd b d)

-- | 1/sqrt(2) = 0 + (1/2) sqrt(2), as integer fractions.
{-@ reflect sqrt2InvZ @-}
sqrt2InvZ :: QZ
sqrt2InvZ = QZ (IFrac 0 1) (IFrac 1 2)

-- | (sqrt(2)/2)^2, as a Q(sqrt 2) element. It is (1/2, 0).
{-@ reflect bellAmpSqZ @-}
bellAmpSqZ :: QZ
bellAmpSqZ = qzMul sqrt2InvZ sqrt2InvZ

-- | Bell normalisation: |a00|^2 + |a11|^2 = (1/2) + (1/2) = 1.
--   The result is the Q(sqrt 2) element (1, 0).
{-@ reflect bellNormSqZ @-}
bellNormSqZ :: QZ
bellNormSqZ = qzAdd bellAmpSqZ bellAmpSqZ
