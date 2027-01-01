// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
package main

import (
	"crypto/sha256"
	"math"
	"testing"
)

func gateJobFixture(t *testing.T) *QuipperCircuit {
	t.Helper()
	c := &QuipperCircuit{
		CircuitID: 1, GateCount: 6, WireCount: 2, Depth: 6, QubitCount: 2,
		Gates: []QuipperGate{
			*NewQuipperGate(1, GateTypeHadamard, []uint32{0}),
			*NewQuipperGate(2, GateTypeCNOT, []uint32{1}),
			*NewQuipperGate(3, GateTypePauliX, []uint32{1}),
			*NewQuipperGate(4, GateTypeT, []uint32{0}),
			*NewParameterizedGate(5, GateTypeRz, []uint32{1}, 0.5),
			*NewQuipperGate(6, GateTypeTDagger, []uint32{0}),
		},
		Wires: []WireDeclaration{*NewQubit(1, 0), *NewQubit(2, 1)},
	}
	if err := c.Gates[1].AddControl(0); err != nil {
		t.Fatal(err)
	}
	return c
}

func TestGateJobProjection(t *testing.T) {
	c := gateJobFixture(t)
	m, err := ProjectGateJobs(c, 1, 2)
	if err != nil {
		t.Fatal(err)
	}
	want := []uint16{0, 11, 1, 5, 10, 20}
	for i, op := range want {
		if m.Instructions[i].OpCode != op {
			t.Fatalf("gate %d: wrong opcode", i)
		}
	}
	j := m.Instructions[1]
	if len(j.Arguments) != 2 || j.Arguments[0] != 0 || j.Arguments[1] != 1 {
		t.Fatal("CNOT operand order")
	}
	frame, digest, err := EncodeGateJobFrame(c, m)
	if err != nil {
		t.Fatal(err)
	}
	c2, m2, err := DecodeGateJobFrame(frame, digest)
	if err != nil {
		t.Fatal(err)
	}
	if c2.Gates[4].Parameter != 0.5 || !c2.Gates[4].HasParameter || m2.Instructions[4].OpCode != 10 {
		t.Fatal("rotation parameter or opcode lost")
	}
	// CNOT (11) is not a valid control opcode, but it is a gate opcode.
	if m2.Instructions[1].Validate() == nil {
		t.Fatal("historical JCL control validator accepted CNOT")
	}
	if _, _, err := DecodeGateJobFrame(frame, sha256.Sum256(frame)); err == nil {
		t.Fatal("undomained frame digest accepted")
	}
	altered := append([]byte(nil), frame...)
	altered[len(altered)-1] ^= 1
	if _, _, err := DecodeGateJobFrame(altered, digest); err == nil {
		t.Fatal("altered frame accepted")
	}
	c.Gates[4].Parameter = -0.5
	changed, _, err := EncodeGateJobFrame(c, m)
	if err != nil {
		t.Fatal(err)
	}
	if _, _, err := DecodeGateJobFrame(changed, digest); err == nil {
		t.Fatal("changed rotation accepted under original pin")
	}
}

func TestGateJobRejectBindings(t *testing.T) {
	cases := []struct {
		name string
		change func(*JCLManifest)
	}{
		{"wrong opcode", func(m *JCLManifest) { m.Instructions[1].OpCode = JCLOpcodeSubmit }},
		{"wrong operands", func(m *JCLManifest) { m.Instructions[1].Arguments[0] = 1 }},
		{"wrong instruction ID", func(m *JCLManifest) { m.Instructions[0].InstructionID = 99 }},
		{"wrong operand count", func(m *JCLManifest) { m.Instructions[1].ArgumentCount = 1 }},
		{"wrong circuit", func(m *JCLManifest) { m.CircuitID = 2 }},
		{"wrong count", func(m *JCLManifest) { m.InstructionCount = 0 }},
		{"control flags", func(m *JCLManifest) { m.Instructions[0].ControlFlags = 1 }},
		{"reordered", func(m *JCLManifest) { m.Instructions[0], m.Instructions[1] = m.Instructions[1], m.Instructions[0] }},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			c := gateJobFixture(t)
			m, err := ProjectGateJobs(c, 1, 2)
			if err != nil { t.Fatal(err) }
			tc.change(m)
			if ValidateGateJobBinding(c, m) == nil { t.Fatal("invalid binding accepted") }
		})
	}
}

func TestGateJobRejectGates(t *testing.T) {
	cases := []struct {
		name string
		change func(*QuipperCircuit)
	}{
		{"measurement", func(c *QuipperCircuit) { c.Gates[0].Type = GateTypeMeasure }},
		{"duplicate ID", func(c *QuipperCircuit) { c.Gates[1].GateID = c.Gates[0].GateID }},
		{"out of range", func(c *QuipperCircuit) { c.Gates[0].TargetQubits[0] = 2 }},
		{"CNOT aliases target", func(c *QuipperCircuit) { c.Gates[1].ControlQubits[0] = 1 }},
		{"NaN rotation", func(c *QuipperCircuit) { c.Gates[4].Parameter = math.NaN() }},
		{"infinite rotation", func(c *QuipperCircuit) { c.Gates[4].Parameter = math.Inf(1) }},
		{"unassigned code", func(c *QuipperCircuit) { c.Gates[0].Type = 65535 }},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			c := gateJobFixture(t)
			tc.change(c)
			if _, err := ProjectGateJobs(c, 1, 2); err == nil { t.Fatal("invalid gate accepted") }
		})
	}
}
