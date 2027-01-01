// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// JCL-GATE-001: bounded, explicitly typed gate-to-job projection.
// No gate evaluator, job executor or authority is introduced.
package main

import (
	"crypto/sha256"
	"fmt"
	"math"
)

// gateJobDomain is an external domain separation for a pinned frame digest.
// The historical QIP_ v2 wire format is unchanged.
const gateJobDomain = "PLUMBLINE-GATE-JOB-1\x00"

func gateJobDigest(frame []byte) [32]byte {
	h := sha256.New()
	h.Write([]byte(gateJobDomain))
	h.Write(frame)
	var digest [32]byte
	copy(digest[:], h.Sum(nil))
	return digest
}

// gateJobShape restricts this lane to the five requested unitary gate
// families and the existing local T-adjoint code. It does not simulate them.
func gateJobShape(g *QuipperGate, qubits uint32) error {
	if e := ValidateCanonicalGate(g); e != ErrNone {
		return fmt.Errorf("canonical gate: %v", e)
	}
	if len(g.TargetQubits) != 1 {
		return fmt.Errorf("gate job requires exactly one target")
	}
	target := g.TargetQubits[0]
	if target >= qubits {
		return fmt.Errorf("target outside qubit domain")
	}
	switch g.Type {
	case GateTypeCNOT:
		if len(g.ControlQubits) != 1 || g.ControlQubits[0] >= qubits || g.ControlQubits[0] == target {
			return fmt.Errorf("invalid CNOT control")
		}
	case GateTypeHadamard, GateTypePauliX, GateTypeT, GateTypeTDagger, GateTypeRz:
		if len(g.ControlQubits) != 0 {
			return fmt.Errorf("unexpected control")
		}
	default:
		return fmt.Errorf("unsupported gate job code %d", g.Type)
	}
	if math.IsNaN(g.Parameter) || math.IsInf(g.Parameter, 0) || (!g.HasParameter && g.Parameter != 0) {
		return fmt.Errorf("invalid gate parameter")
	}
	return nil
}

// ProjectGateJobs reuses the original gate-code-as-opcode fixture convention.
// Arguments are control indices followed by target indices; the circuit
// remains the source of the parameter and the control/target split.
func ProjectGateJobs(c *QuipperCircuit, manifestID, jobID uint32) (*JCLManifest, error) {
	if e := ValidateCanonicalCircuit(c); e != ErrNone {
		return nil, fmt.Errorf("canonical circuit: %v", e)
	}
	if manifestID == 0 || jobID == 0 {
		return nil, fmt.Errorf("zero manifest or job ID")
	}
	m := NewJCLManifest(manifestID, jobID, c.CircuitID)
	seen := make(map[uint32]bool)
	for i := range c.Gates {
		g := &c.Gates[i]
		if err := gateJobShape(g, c.QubitCount); err != nil {
			return nil, fmt.Errorf("gate %d: %w", i, err)
		}
		if seen[g.GateID] {
			return nil, fmt.Errorf("duplicate gate ID %d", g.GateID)
		}
		seen[g.GateID] = true
		j := NewJCLInstruction(g.GateID, g.Type)
		for _, q := range g.ControlQubits {
			if err := j.AddArgument(q); err != nil {
				return nil, err
			}
		}
		for _, q := range g.TargetQubits {
			if err := j.AddArgument(q); err != nil {
				return nil, err
			}
		}
		if err := m.AddInstruction(*j); err != nil {
			return nil, err
		}
	}
	return m, nil
}

// ValidateGateJobBinding is explicitly a gate namespace check, NOT
// JCLInstruction.Validate (which describes the control opcode namespace).
func ValidateGateJobBinding(c *QuipperCircuit, m *JCLManifest) error {
	if e := ValidateCanonicalManifest(m); e != ErrNone {
		return fmt.Errorf("canonical manifest: %v", e)
	}
	want, err := ProjectGateJobs(c, m.ManifestID, m.JobID)
	if err != nil {
		return err
	}
	if m.CircuitID != want.CircuitID || m.InstructionCount != want.InstructionCount || len(m.Instructions) != len(want.Instructions) {
		return fmt.Errorf("circuit/manifest count or identity mismatch")
	}
	for i, j := range m.Instructions {
		w := want.Instructions[i]
		if j.InstructionID != w.InstructionID || j.OpCode != w.OpCode || j.ControlFlags != 0 ||
			j.ArgumentCount != w.ArgumentCount || len(j.Arguments) != len(w.Arguments) {
			return fmt.Errorf("gate job %d binding mismatch", i)
		}
		for k, q := range j.Arguments {
			if q != w.Arguments[k] {
				return fmt.Errorf("gate job %d operand mismatch", i)
			}
		}
	}
	return nil
}

// EncodeGateJobFrame preserves the existing v2 format and binds the entire
// circuit and manifest (including rotation parameters) under a distinct
// digest domain. A digest is not a signature or execution authorization.
func EncodeGateJobFrame(c *QuipperCircuit, m *JCLManifest) ([]byte, [32]byte, error) {
	if err := ValidateGateJobBinding(c, m); err != nil {
		return nil, [32]byte{}, err
	}
	frame, err := MarshalV2(c, m)
	if err != nil {
		return nil, [32]byte{}, err
	}
	return frame, gateJobDigest(frame), nil
}

// DecodeGateJobFrame requires the caller's independently pinned gate-domain
// digest; raw v2 data must never be auto-dispatched as a gate or a job.
func DecodeGateJobFrame(frame []byte, expected [32]byte) (*QuipperCircuit, *JCLManifest, error) {
	if gateJobDigest(frame) != expected {
		return nil, nil, fmt.Errorf("gate-domain digest mismatch")
	}
	c, m, code, err := UnmarshalV2(frame)
	if err != nil || code != ErrNone {
		return nil, nil, fmt.Errorf("v2 decode: %v (%v)", err, code)
	}
	if err := ValidateGateJobBinding(c, m); err != nil {
		return nil, nil, err
	}
	return c, m, nil
}
