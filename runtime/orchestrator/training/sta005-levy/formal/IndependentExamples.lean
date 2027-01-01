/- SPDX-License-Identifier: AGPL-3.0-only -/
/- Independent exact rational fixture; no concrete RealField instance is asserted.
   This is one arithmetic witness, not an interval-containment theorem. -/
import Init.Data.Rat

namespace LevyQualification

def t : Rat := 1
def U : Rat := 2/3
def D : Rat := 2
def E : Rat := -2

#guard (E-U)*(E*E-D*D/4)-4*t*t*E == 0
#guard (E+D/2)/(E-D/2) == 1/3
#guard (1/9 : Rat)/(1+1/9+(E+D/2)^2/(2*t^2)) == 2/29
#guard 2*t^2/((E+D/2)^2+2*t^2) == 2/3
#guard (2 : Rat)/29 != 2/3
#guard 2*t^2/((U+D/2)*D) == 3/5
#guard 2*t^2/(U*D) == 3/2
#guard (let k : Rat := 3/5; let m := k*D/(1-k);
        let lo := 2*t^2/((U+D/2+m)*(D+m)); let hi := k/(1-k);
        lo == 3/35 && hi == 3/2 && decide (lo ≤ (1:Rat)/3) && decide ((1:Rat)/3 ≤ hi))

#eval (E-U)*(E*E-D*D/4)-4*t*t*E
#eval (E+D/2)/(E-D/2)
#eval (1/9 : Rat)/(1+1/9+(E+D/2)^2/(2*t^2))
#eval 2*t^2/((E+D/2)^2+2*t^2)
#eval 2*t^2/((U+D/2)*D)
#eval 2*t^2/(U*D)

/- Independent integer cross-product certificates on the same finite fixture.
   These proofs check the cleared-denominator arithmetic, not the abstract field
   or a universal relation between the two formulas. -/
theorem secular_fixture_cross_product : ((-2 : Int)*3-2)*(4-1)-4*(-2)*3=0 := by decide
theorem amplitude_fixture_cross_product : (-1 : Int)*3=(-3)*1 := by decide
theorem source_rare_fixture_cross_product : (18 : Nat)*29=2*9*29 := by decide
theorem source_and_display_differ : (2 : Nat)*3 ≠ 2*29 := by decide
theorem on_shell_fixture_cross_product : (2 : Nat)*3*5=3*10 := by decide
theorem paper_fixture_cross_product : (2 : Nat)*3*2=3*4 := by decide
theorem interval_fixture_cross_product : (6 : Nat)*35=3*70 ∧ 3*3≤35 ∧ 2≤3*3 := by decide

#print axioms secular_fixture_cross_product
#print axioms amplitude_fixture_cross_product
#print axioms source_rare_fixture_cross_product
#print axioms source_and_display_differ
#print axioms on_shell_fixture_cross_product
#print axioms paper_fixture_cross_product
#print axioms interval_fixture_cross_product

end LevyQualification
