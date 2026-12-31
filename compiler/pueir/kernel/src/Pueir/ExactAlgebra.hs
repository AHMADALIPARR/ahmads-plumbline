-- | PUEIR-008 exact algebraic arithmetic over Q(sqrt 2) and its
-- complex extension C(sqrt 2).
--
-- Base only. Reuses Rational (Data.Ratio, in base) for the
-- coefficients; no new external dependency, no floating point.
--
-- Q(sqrt 2) = { a + b*sqrt(2) : a, b in Q }. It is a field:
--   (a + b s)(c + d s) = (ac + 2bd) + (ad + bc) s, where s = sqrt 2.
-- The Galois conjugate sends s to -s: conj(a + b s) = a - b s.
-- The field norm is N(a + b s) = (a + b s)(a - b s) = a^2 - 2 b^2.
--
-- C(sqrt 2) = Q(sqrt 2, i): complex numbers whose real and imaginary
-- parts are in Q(sqrt 2). Written x + i y with x, y in Q(sqrt 2).
-- The complex conjugate sends i to -i (leaving sqrt 2 fixed).
-- |z|^2 = z * conj(z) = x^2 + y^2, a (non-negative real) element
-- of Q(sqrt 2).
--
-- Representable here (exact): the Bell state, H, T, T-dagger, Y and
-- CNOT, and the identities among them (H^2 = I, T^8 = I, T-dagger = T^7,
-- T-dagger*T = I, T*T-dagger = I, Y^2 = I, Y-dagger*Y = I, CNOT^2 = I,
-- CNOT(|+>|0>) = |Phi+>). Arbitrary rotations (Rx/Ry/Rz with
-- transcendental angles) and transcendental operations are NOT
-- representable exactly and are not claimed here. The existing
-- floating-point implementations are preserved separately as numerical
-- evaluators; this module is the exact symbolic counterpart.
--
-- No numerical tolerance is used anywhere: equality is exact
-- (component-wise rational equality).
module Pueir.ExactAlgebra
  ( Qsqrt2 (..)
  , qZero
  , qOne
  , qSqrt2
  , qFromRational
  , qFromInt
  , qAdd
  , qSub
  , qMul
  , qNeg
  , qConj
  , qNormSq
  , qIsNonNegRational
  , Csqrt2 (..)
  , cZero
  , cOne
  , cI
  , cFromQsqrt2
  , cFromRational
  , cFromInt
  , cAdd
  , cSub
  , cMul
  , cNeg
  , cConj
  , cNormSq
  , sqrt2Inv
  , bellPlus
  , bellConcurrence
  , bellNormSq
  , hGate
  , tGate
  , tDagGate
  , yGate
  , cnotGate
  , matMul2
  , matMul4
  , matVec2
  , matVec4
  , identity2
  , identity4
  ) where

import Data.Ratio (Rational, (%))

-- ---------------------------------------------------------------------------
-- Q(sqrt 2)
-- ---------------------------------------------------------------------------

-- | a + b*sqrt(2), with a, b rational. The first component is the
-- rational part, the second the sqrt(2) coefficient.
data Qsqrt2 = Qsqrt2 Rational Rational
  deriving (Eq, Show)

qZero :: Qsqrt2
qZero = Qsqrt2 0 0

qOne :: Qsqrt2
qOne = Qsqrt2 1 0

-- | sqrt(2) itself.
qSqrt2 :: Qsqrt2
qSqrt2 = Qsqrt2 0 1

qFromRational :: Rational -> Qsqrt2
qFromRational r = Qsqrt2 r 0

qFromInt :: Integer -> Qsqrt2
qFromInt n = Qsqrt2 (n % 1) 0

qAdd :: Qsqrt2 -> Qsqrt2 -> Qsqrt2
qAdd (Qsqrt2 a b) (Qsqrt2 c d) = Qsqrt2 (a + c) (b + d)

qSub :: Qsqrt2 -> Qsqrt2 -> Qsqrt2
qSub (Qsqrt2 a b) (Qsqrt2 c d) = Qsqrt2 (a - c) (b - d)

-- | (a + b s)(c + d s) = (ac + 2 bd) + (ad + bc) s, since s^2 = 2.
qMul :: Qsqrt2 -> Qsqrt2 -> Qsqrt2
qMul (Qsqrt2 a b) (Qsqrt2 c d) = Qsqrt2 (a * c + 2 * b * d) (a * d + b * c)

qNeg :: Qsqrt2 -> Qsqrt2
qNeg (Qsqrt2 a b) = Qsqrt2 (-a) (-b)

-- | Galois conjugate: sqrt(2) -> -sqrt(2).
qConj :: Qsqrt2 -> Qsqrt2
qConj (Qsqrt2 a b) = Qsqrt2 a (-b)

-- | Field norm N(a + b s) = (a + b s)(a - b s) = a^2 - 2 b^2.
-- A Rational (the norm lands in Q).
qNormSq :: Qsqrt2 -> Rational
qNormSq (Qsqrt2 a b) = a * a - 2 * b * b

-- | True when the element is a non-negative rational (b == 0, a >= 0).
-- Used only where the mathematics guarantees it (e.g. the Bell-state
-- concurrence determinant, which is exactly 1/2).
qIsNonNegRational :: Qsqrt2 -> Bool
qIsNonNegRational (Qsqrt2 a b) = b == 0 && a >= 0

-- ---------------------------------------------------------------------------
-- C(sqrt 2): complex numbers over Q(sqrt 2)
-- ---------------------------------------------------------------------------

-- | x + i*y, with x, y in Q(sqrt 2). The first component is the real
-- part, the second the imaginary part.
data Csqrt2 = Csqrt2 Qsqrt2 Qsqrt2
  deriving (Eq, Show)

cZero :: Csqrt2
cZero = Csqrt2 qZero qZero

cOne :: Csqrt2
cOne = Csqrt2 qOne qZero

-- | The imaginary unit i.
cI :: Csqrt2
cI = Csqrt2 qZero qOne

cFromQsqrt2 :: Qsqrt2 -> Csqrt2
cFromQsqrt2 q = Csqrt2 q qZero

cFromRational :: Rational -> Csqrt2
cFromRational r = Csqrt2 (qFromRational r) qZero

cFromInt :: Integer -> Csqrt2
cFromInt n = Csqrt2 (qFromInt n) qZero

cAdd :: Csqrt2 -> Csqrt2 -> Csqrt2
cAdd (Csqrt2 x1 y1) (Csqrt2 x2 y2) = Csqrt2 (qAdd x1 x2) (qAdd y1 y2)

cSub :: Csqrt2 -> Csqrt2 -> Csqrt2
cSub (Csqrt2 x1 y1) (Csqrt2 x2 y2) = Csqrt2 (qSub x1 x2) (qSub y1 y2)

-- | (x1 + i y1)(x2 + i y2) = (x1 x2 - y1 y2) + i (x1 y2 + y1 x2).
cMul :: Csqrt2 -> Csqrt2 -> Csqrt2
cMul (Csqrt2 x1 y1) (Csqrt2 x2 y2) =
  Csqrt2 (qSub (qMul x1 x2) (qMul y1 y2)) (qAdd (qMul x1 y2) (qMul y1 x2))

cNeg :: Csqrt2 -> Csqrt2
cNeg (Csqrt2 x y) = Csqrt2 (qNeg x) (qNeg y)

-- | Complex conjugate: i -> -i, sqrt(2) fixed.
cConj :: Csqrt2 -> Csqrt2
cConj (Csqrt2 x y) = Csqrt2 x (qNeg y)

-- | |z|^2 = z * conj(z) = x^2 + y^2, an element of Q(sqrt 2)
-- (real and non-negative).
cNormSq :: Csqrt2 -> Qsqrt2
cNormSq (Csqrt2 x y) = qAdd (qMul x x) (qMul y y)

-- ---------------------------------------------------------------------------
-- 1/sqrt(2) = sqrt(2)/2, the Bell/H/T normalisation factor.
-- ---------------------------------------------------------------------------

-- | 1/sqrt(2), as an element of Q(sqrt 2): 0 + (1/2) sqrt(2).
sqrt2Inv :: Qsqrt2
sqrt2Inv = Qsqrt2 0 (1 % 2)

-- | 1/sqrt(2) as a complex number (real).
sqrt2InvC :: Csqrt2
sqrt2InvC = cFromQsqrt2 sqrt2Inv

-- ---------------------------------------------------------------------------
-- Bell state |Phi+> = (|00> + |11>)/sqrt(2), amplitudes in Q(sqrt 2).
-- ---------------------------------------------------------------------------

-- | |Phi+> as a 4-amplitude state vector [a00, a01, a10, a11],
-- each an exact element of C(sqrt 2).
bellPlus :: [Csqrt2]
bellPlus = [sqrt2InvC, cZero, cZero, sqrt2InvC]

-- | Exact concurrence of the Bell state: 2*|a00*a11 - a01*a10|.
-- The determinant a00*a11 - a01*a10 is exactly 1/2 (a non-negative
-- rational), so the absolute value is the identity and the
-- concurrence is exactly 1. No tolerance is used.
bellConcurrence :: Qsqrt2
bellConcurrence =
  let [a00, a01, a10, a11] = bellPlus
      det = cSub (cMul a00 a11) (cMul a01 a10)
      -- det is a non-negative rational (1/2); |det| = det.
      detQ = case det of
               Csqrt2 q _ -> q
  in qMul (qFromInt 2) detQ

-- | Exact norm squared of the Bell state: sum of |amplitude|^2 = 1.
-- Each |sqrt(2)/2|^2 = 1/2, and 1/2 + 0 + 0 + 1/2 = 1.
bellNormSq :: Qsqrt2
bellNormSq = foldr qAdd qZero (map cNormSq bellPlus)

-- ---------------------------------------------------------------------------
-- Gate matrices (exact, over C(sqrt 2))
-- ---------------------------------------------------------------------------

type Mat2 = [[Csqrt2]]
type Mat4 = [[Csqrt2]]

-- | H = (1/sqrt 2) [[1, 1], [1, -1]].
hGate :: Mat2
hGate =
  [ [sqrt2InvC, sqrt2InvC]
  , [sqrt2InvC, cNeg sqrt2InvC]
  ]

-- | T = diag(1, e^{i pi/4}), e^{i pi/4} = (1+i)/sqrt(2)
--   = sqrt(2)/2 + i sqrt(2)/2.
tGate :: Mat2
tGate =
  [ [cOne, cZero]
  , [cZero, Csqrt2 sqrt2Inv sqrt2Inv]
  ]

-- | T-dagger = diag(1, e^{-i pi/4}), e^{-i pi/4} = (1-i)/sqrt(2)
--   = sqrt(2)/2 - i sqrt(2)/2.
tDagGate :: Mat2
tDagGate =
  [ [cOne, cZero]
  , [cZero, Csqrt2 sqrt2Inv (qNeg sqrt2Inv)]
  ]

-- | Y = [[0, -i], [i, 0]].
yGate :: Mat2
yGate =
  [ [cZero, cNeg cI]
  , [cI, cZero]
  ]

-- | CNOT (control qubit 0, target qubit 1), 4x4, integer entries.
cnotGate :: Mat4
cnotGate =
  [ [cOne,  cZero, cZero, cZero]
  , [cZero, cOne,  cZero, cZero]
  , [cZero, cZero, cZero, cOne ]
  , [cZero, cZero, cOne,  cZero]
  ]

identity2 :: Mat2
identity2 = [[cOne, cZero], [cZero, cOne]]

identity4 :: Mat4
identity4 =
  [ [cOne,  cZero, cZero, cZero]
  , [cZero, cOne,  cZero, cZero]
  , [cZero, cZero, cOne,  cZero]
  , [cZero, cZero, cZero, cOne ]
  ]

-- ---------------------------------------------------------------------------
-- Matrix arithmetic (exact)
-- ---------------------------------------------------------------------------

-- | 2x2 matrix multiplication.
matMul2 :: Mat2 -> Mat2 -> Mat2
matMul2 a b =
  [ [ dot2 (a !! 0) (col2 b 0), dot2 (a !! 0) (col2 b 1) ]
  , [ dot2 (a !! 1) (col2 b 0), dot2 (a !! 1) (col2 b 1) ]
  ]
  where
    col2 m j = [m !! 0 !! j, m !! 1 !! j]
    dot2 u v = cAdd (cMul (u !! 0) (v !! 0)) (cMul (u !! 1) (v !! 1))

-- | 4x4 matrix multiplication.
matMul4 :: Mat4 -> Mat4 -> Mat4
matMul4 a b =
  [ [ dot4 (a !! i) (col4 b j) | j <- [0 .. 3] ] | i <- [0 .. 3] ]
  where
    col4 m j = [m !! 0 !! j, m !! 1 !! j, m !! 2 !! j, m !! 3 !! j]
    dot4 u v = foldr cAdd cZero (zipWith cMul u v)

-- | 2x2 matrix applied to a 2-vector.
matVec2 :: Mat2 -> [Csqrt2] -> [Csqrt2]
matVec2 m v =
  [ cAdd (cMul (m !! 0 !! 0) (v !! 0)) (cMul (m !! 0 !! 1) (v !! 1))
  , cAdd (cMul (m !! 1 !! 0) (v !! 0)) (cMul (m !! 1 !! 1) (v !! 1))
  ]

-- | 4x4 matrix applied to a 4-vector.
matVec4 :: Mat4 -> [Csqrt2] -> [Csqrt2]
matVec4 m v =
  [ foldr cAdd cZero (zipWith cMul (m !! i) v) | i <- [0 .. 3] ]
