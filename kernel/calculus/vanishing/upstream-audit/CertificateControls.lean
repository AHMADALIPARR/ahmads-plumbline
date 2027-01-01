-- SPDX-License-Identifier: AGPL-3.0-or-later
-- Separate bounded certificate controls against original definitions.
import Vanish.Certificate
open Vanish

def x : Expr := Expr.var "x"
def q4 : Expr := Expr.sub (Expr.pow x 4) (Expr.lit 1)
def g2 : Expr := Expr.sub (Expr.pow x 2) (Expr.lit 1)
def badQuot : VanishingCert :=
  ⟨q4, [g2], [g2], Expr.lit 0⟩
def badLength : VanishingCert :=
  ⟨q4, [g2], [], Expr.lit 0⟩
def badRemainder : VanishingCert :=
  ⟨Expr.lit 0, [], [], Expr.lit 1⟩

theorem badQuot_invalid : ¬ ValidCert badQuot := by
  intro h
  have h0 := h.2.2 (fun _ => 0)
  simp [badQuot, q4, g2, x, eval, sumProd] at h0

theorem badLength_invalid : ¬ ValidCert badLength := by
  intro h
  have h0 := h.1
  simp [badLength] at h0

theorem badRemainder_invalid : ¬ ValidCert badRemainder := by
  intro h
  have h0 := h.2.1
  simp [badRemainder] at h0

#print axioms cert_soundness
#print axioms badQuot_invalid
#print axioms badLength_invalid
#print axioms badRemainder_invalid
