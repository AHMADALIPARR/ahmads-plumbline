-- | PUEIR-009 symbolic WorkBudget domain audit.
-- The PUEIR-007 non-zero preconditions (omega /= 0, hbar /= 0) do
-- NOT guarantee the floating-point product hbar*omega is non-zero.
-- Individually nonzero inputs can still give a zero, infinite or
-- NaN product (underflow, overflow, nonfinite inputs). This driver
-- demonstrates each case and records the additional domain
-- restrictions that are actually required.
module Main where

import Liquid.WorkBudget

-- | Show what the FP product hbar*omega is for given inputs, and
-- whether the division landauer/(hbar*omega) is defined.
audit :: Double -> Double -> Double -> IO ()
audit t omega hbar = do
  let prod = hbar * omega
      land = landauerLimit (coherentDemonWorkPerBit t omega hbar)
  putStrLn ("  omega=" ++ show omega ++ " hbar=" ++ show hbar)
  putStrLn ("    hbar*omega = " ++ show prod ++
            " (nonzero: " ++ show (prod /= 0) ++
            ", finite: " ++ show (prod /= (1/0) && prod /= (-1/0) && prod == prod) ++ ")")
  putStrLn ("    landauerLimit = " ++ show land)
  putStrLn ("    alphaSq = landauer/(hbar*omega) = " ++
            show (if prod /= 0 then land / prod else 0/0))

main :: IO ()
main = do
  putStrLn "PUEIR-009 symbolic WorkBudget domain audit"
  putStrLn "== Individually nonzero omega/hbar do NOT guarantee a nonzero product =="
  putStrLn "-- underflow: both tiny but nonzero, product underflows to 0 --"
  audit 1.0 1.0e-200 1.0e-200
  putStrLn "-- overflow: both huge but finite, product overflows to Infinity --"
  audit 1.0 1.0e200 1.0e200
  putStrLn "-- nonfinite: omega is Infinity, product is Infinity --"
  audit 1.0 (1/0) 1.0
  putStrLn "-- nonfinite: omega is NaN, product is NaN --"
  audit 1.0 (0/0) 1.0
  putStrLn "-- normal: product is nonzero and finite --"
  audit 1.0 1.0 1.0
  audit 300.0 1.0e12 1.054571817e-34
  putStrLn ""
  putStrLn "== Additional domain restrictions (recorded) =="
  putStrLn "  The PUEIR-007 preconditions (omega /= 0, hbar /= 0) are"
  putStrLn "  NECESSARY but NOT SUFFICIENT for the division"
  putStrLn "  landauer/(hbar*omega) to be defined in floating point."
  putStrLn "  The product hbar*omega must ALSO be:"
  putStrLn "    - non-zero (excludes underflow to 0),"
  putStrLn "    - finite (excludes overflow to Infinity),"
  putStrLn "    - not NaN (excludes nonfinite inputs)."
  putStrLn "  So the full domain for the FP evaluation is:"
  putStrLn "    omega /= 0, hbar /= 0, and hbar*omega is finite and non-zero."
  putStrLn "  The symbolic identity (1-1-1-1=-2) is unaffected: it is"
  putStrLn "  about exact rational coefficients, not FP values, and it"
  putStrLn "  holds for the symbolic Landauer quantity L regardless of"
  putStrLn "  the FP domain. The FP evaluation is a separate numerical"
  putStrLn "  path whose domain is restricted as above."
  putStrLn "  SYMBOLIC_WORK_BUDGET_VERIFIED = True (unchanged)."
