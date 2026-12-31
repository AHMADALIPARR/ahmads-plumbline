// Canonical validation contract (PUEIR-002 section 5). Go standard
// library only. This file does NOT modify Turing.go's historical
// validators; it implements the single canonical contract both
// languages execute against the same record corpus.
//
// The contract is the union of both sides' stated rules:
//   - identifier zero is invalid for every identifier (Go's
//     format-wide rule; Haskell's manifest/trace rules agree where
//     they exist)
//   - parameters allowed only on Rx, Ry, Rz, ControlledRz,
//     ControlledPhase, ControlledU; required on Rx, Ry, Rz,
//     ControlledRz, ControlledPhase (Haskell's rule; Go's
//     historical validator is silent on the requirement)
//   - control/target arity rules (Haskell's rules; Go's historical
//     validator is silent on control counts)
//   - manifest/trace id and bound rules (both sides agree)
// PUEIR-005: ControlledPhase (code 21) and TDagger (code 20) are
// local extension codes (see gates_ext.go); the type bound is
// GateTypeControlledPhase.
package main

// ValidateCanonicalGate validates one gate against the canonical
// contract and returns the corresponding TuringError code.
// PUEIR-005: the type bound is the local extension code
// GateTypeControlledPhase (21); ControlledPhase takes one control
// and a required parameter (the recovered controlled_phase
// convention); TDagger takes no parameter.
func ValidateCanonicalGate(g *QuipperGate) TuringError {
	if g == nil {
		return ErrInvalidGate
	}
	if g.GateID == 0 {
		return ErrInvalidGate
	}
	if g.Type > GateTypeControlledPhase {
		return ErrInvalidGate
	}
	if g.ControlCount != uint16(len(g.ControlQubits)) ||
		g.TargetCount != uint16(len(g.TargetQubits)) {
		return ErrGateCountMismatch
	}
	switch g.Type {
	case GateTypeCNOT, GateTypeCZ:
		if len(g.ControlQubits) != 1 {
			return ErrInvalidGate
		}
	case GateTypeToffoli:
		if len(g.ControlQubits) != 2 {
			return ErrInvalidGate
		}
	case GateTypeControlledU, GateTypeControlledRz, GateTypeControlledPhase:
		if len(g.ControlQubits) < 1 {
			return ErrInvalidGate
		}
	}
	switch g.Type {
	case GateTypeMeasure:
		if len(g.TargetQubits) != 1 {
			return ErrInvalidGate
		}
	case GateTypeSWAP:
		if len(g.TargetQubits) != 2 {
			return ErrInvalidGate
		}
	default:
		if len(g.TargetQubits) < 1 {
			return ErrInvalidGate
		}
	}
	switch g.Type {
	case GateTypeRx, GateTypeRy, GateTypeRz, GateTypeControlledRz, GateTypeControlledPhase:
		if !g.HasParameter {
			return ErrInvalidGate
		}
	case GateTypeControlledU:
		// Parameter optional: its semantics are undefined locally.
	default:
		if g.HasParameter {
			return ErrInvalidGate
		}
	}
	return ErrNone
}

// ValidateCanonicalWire validates one wire declaration.
func ValidateCanonicalWire(w *WireDeclaration) TuringError {
	if w == nil {
		return ErrInvalidGate
	}
	if w.WireID == 0 {
		return ErrInvalidGate
	}
	if w.Type > WireTypeMixed {
		return ErrInvalidGate
	}
	if w.BitWidth == 0 {
		return ErrInvalidGate
	}
	if w.Type == WireTypeQubit && w.BitWidth != 1 {
		return ErrInvalidGate
	}
	return ErrNone
}

// ValidateCanonicalCircuit validates a whole circuit record,
// including its gates and wires.
func ValidateCanonicalCircuit(c *QuipperCircuit) TuringError {
	if c == nil {
		return ErrEmptyCircuit
	}
	if c.CircuitID == 0 {
		return ErrInvalidMagic
	}
	if c.GateCount == 0 || len(c.Gates) == 0 {
		return ErrEmptyCircuit
	}
	if uint32(len(c.Gates)) != c.GateCount {
		return ErrGateCountMismatch
	}
	if uint32(len(c.Wires)) != c.WireCount {
		return ErrWireCountMismatch
	}
	for i := range c.Gates {
		if e := ValidateCanonicalGate(&c.Gates[i]); e != ErrNone {
			return e
		}
	}
	seen := map[uint32]bool{}
	for i := range c.Wires {
		if e := ValidateCanonicalWire(&c.Wires[i]); e != ErrNone {
			return e
		}
		if seen[c.Wires[i].WireID] {
			return ErrDuplicateWire
		}
		seen[c.Wires[i].WireID] = true
	}
	return ErrNone
}

// ValidateCanonicalManifest validates a manifest record.
func ValidateCanonicalManifest(m *JCLManifest) TuringError {
	if m == nil {
		return ErrInvalidMagic
	}
	if m.ManifestID == 0 {
		return ErrInvalidMagic
	}
	if m.JobID == 0 {
		return ErrInvalidMagic
	}
	if m.CircuitID == 0 {
		return ErrEmptyCircuit
	}
	if m.MaxRetries > 100 {
		return ErrUnsupportedVersion
	}
	return ErrNone
}

// ValidateCanonicalTrace validates an execution trace record.
func ValidateCanonicalTrace(t *CircuitExecutionTrace) TuringError {
	if t == nil {
		return ErrInvalidMagic
	}
	if t.TraceID == 0 {
		return ErrInvalidMagic
	}
	if t.CircuitID == 0 {
		return ErrEmptyCircuit
	}
	if t.TotalShots == 0 {
		return ErrEmptyCircuit
	}
	if t.SuccessCount > t.TotalShots {
		return ErrChecksumMismatch
	}
	return ErrNone
}
