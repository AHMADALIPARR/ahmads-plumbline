// Native gate-type extension codes (PUEIR-005 section 1).
// Go standard library only.
//
// These are LOCAL extension codes, appended after the repo's
// GateType enum (which ends at GateTypeQFTInverse = 19). They are
// NOT repo codes and Turing.go is untouched; the extension lives
// in this file so the historical format is preserved verbatim.
//   TDagger = 20: the adjoint of T (T-dagger = T^7).
//   ControlledPhase = 21: the recovered consumed controlled_phase
//     convention, diag(1,1,1,e^{i theta}) on (control, target).
//     This is NOT ControlledRz (code 17): ControlledRz(theta)
//     multiplies |10> by e^{-i theta/2} and |11> by e^{i theta/2},
//     while ControlledPhase(theta) leaves |10> unchanged and
//     multiplies |11> by e^{i theta}.
package main

const (
	GateTypeTDagger         uint16 = 20
	GateTypeControlledPhase uint16 = 21
)
