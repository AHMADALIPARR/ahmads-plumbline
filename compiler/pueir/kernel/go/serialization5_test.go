// PUEIR-005 serialization tests (section 5). Go standard library
// only. Inverse gates (TDagger, ControlledPhase) through the complete
// v2 serialization and decoding path, with canonical semantic
// equality after reconstruction (checked on the Haskell side by
// driver5 crosscheck5 against cross-decoded5.sexp).
package main

import (
	"os"
	"reflect"
	"testing"
)

// TestTDaggerV2RoundTrip: a TDagger gate (local extension code 20)
// round-trips through v2 with its type and name intact.
func TestTDaggerV2RoundTrip(t *testing.T) {
	c := &QuipperCircuit{
		CircuitID: 1, GateCount: 2, WireCount: 1, Depth: 2, QubitCount: 1,
		Gates: []QuipperGate{
			*NewQuipperGate(1, GateTypeT, []uint32{0}),
			*NewQuipperGate(2, GateTypeTDagger, []uint32{0}),
		},
		Wires: []WireDeclaration{
			*NewQubit(1, 0),
		},
	}
	if gateTypeName(GateTypeTDagger) != "TDagger" {
		t.Fatalf("TDagger name %q, want TDagger", gateTypeName(GateTypeTDagger))
	}
	if code := ValidateCanonicalGate(&c.Gates[1]); code != ErrNone {
		t.Fatalf("TDagger fails canonical validation: code %d", int(code))
	}
	data, err := MarshalV2(c, nil)
	if err != nil {
		t.Fatalf("marshal v2: %v", err)
	}
	c2, _, code, err := UnmarshalV2(data)
	if err != nil || code != ErrNone {
		t.Fatalf("unmarshal v2: code %d, err %v", int(code), err)
	}
	if !reflect.DeepEqual(c, c2) {
		t.Errorf("TDagger circuit round-trip mismatch:\n got %+v\nwant %+v", c2, c)
	}
	if c2.Gates[1].Type != GateTypeTDagger {
		t.Errorf("decoded gate type %d, want TDagger (20)", c2.Gates[1].Type)
	}
}

// TestControlledPhaseV2RoundTrip: a ControlledPhase gate (local
// extension code 21, parameter required) round-trips through v2.
func TestControlledPhaseV2RoundTrip(t *testing.T) {
	c := &QuipperCircuit{
		CircuitID: 1, GateCount: 1, WireCount: 2, Depth: 1, QubitCount: 2,
		Gates: []QuipperGate{
			*NewParameterizedGate(1, GateTypeControlledPhase, []uint32{1}, 0.5),
		},
		Wires: []WireDeclaration{
			*NewQubit(1, 0),
			*NewQubit(2, 1),
		},
	}
	if err := c.Gates[0].AddControl(0); err != nil {
		t.Fatalf("AddControl: %v", err)
	}
	if gateTypeName(GateTypeControlledPhase) != "ControlledPhase" {
		t.Fatalf("ControlledPhase name %q, want ControlledPhase", gateTypeName(GateTypeControlledPhase))
	}
	if code := ValidateCanonicalGate(&c.Gates[0]); code != ErrNone {
		t.Fatalf("ControlledPhase fails canonical validation: code %d", int(code))
	}
	data, err := MarshalV2(c, nil)
	if err != nil {
		t.Fatalf("marshal v2: %v", err)
	}
	c2, _, code, err := UnmarshalV2(data)
	if err != nil || code != ErrNone {
		t.Fatalf("unmarshal v2: code %d, err %v", int(code), err)
	}
	if !reflect.DeepEqual(c, c2) {
		t.Errorf("ControlledPhase circuit round-trip mismatch:\n got %+v\nwant %+v", c2, c)
	}
	if c2.Gates[0].Type != GateTypeControlledPhase || !c2.Gates[0].HasParameter || c2.Gates[0].Parameter != 0.5 {
		t.Errorf("decoded ControlledPhase gate %+v, want type 21 with parameter 0.5", c2.Gates[0])
	}
}

// TestCanonicalNewGates: the canonical contract accepts the new
// gate types only in their valid forms.
func TestCanonicalNewGates(t *testing.T) {
	cases := []struct {
		name string
		gate QuipperGate
		want TuringError
	}{
		{"TDagger valid", *NewQuipperGate(1, GateTypeTDagger, []uint32{0}), ErrNone},
		{"TDagger with parameter rejected", *NewParameterizedGate(1, GateTypeTDagger, []uint32{0}, 0.5), ErrInvalidGate},
		{"ControlledPhase valid", func() QuipperGate {
			g := NewParameterizedGate(1, GateTypeControlledPhase, []uint32{1}, 0.5)
			_ = g.AddControl(0)
			return *g
		}(), ErrNone},
		{"ControlledPhase without parameter rejected", func() QuipperGate {
			g := NewQuipperGate(1, GateTypeControlledPhase, []uint32{1})
			_ = g.AddControl(0)
			return *g
		}(), ErrInvalidGate},
		{"ControlledPhase without control rejected", *NewParameterizedGate(1, GateTypeControlledPhase, []uint32{1}, 0.5), ErrInvalidGate},
		{"unknown type 22 rejected", *NewQuipperGate(1, 22, []uint32{0}), ErrInvalidGate},
	}
	for _, tc := range cases {
		if got := ValidateCanonicalGate(&tc.gate); got != tc.want {
			t.Errorf("%s: code %d, want %d", tc.name, int(got), int(tc.want))
		}
	}
}

// TestCorrectedDemonHoleV2 runs the section-5 chain for the
// CORRECTED N=2 DemonHole circuit (26 gates, 2 TDagger): S-expression
// -> Go records -> complete v2 serialization -> binary decoding ->
// decoded S-expression for the Haskell crosscheck. The fixture is
// written by driver5 (demonhole5 mode).
func TestCorrectedDemonHoleV2(t *testing.T) {
	path := os.Getenv("PUEIR_FIXTURE_V2_5")
	if path == "" {
		path = "cross-fixture5.sexp"
	}
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("read fixture %s: %v", path, err)
	}
	form, err := ParseSExpr(string(data))
	if err != nil {
		t.Fatalf("parse fixture: %v", err)
	}
	c, err := circuitFromSExpr(form)
	if err != nil {
		t.Fatalf("build circuit from fixture: %v", err)
	}
	if len(c.Gates) != 26 {
		t.Fatalf("fixture gate count %d, want 26", len(c.Gates))
	}
	if len(c.Wires) != 4 {
		t.Fatalf("fixture wire count %d, want 4", len(c.Wires))
	}
	if c.Depth != 11 {
		t.Fatalf("fixture depth %d, want 11", c.Depth)
	}
	td := 0
	for _, g := range c.Gates {
		if g.Type == GateTypeTDagger {
			td++
		}
	}
	if td != 2 {
		t.Fatalf("fixture TDagger count %d, want 2", td)
	}
	if code := ValidateCanonicalCircuit(c); code != ErrNone {
		t.Fatalf("fixture fails canonical validation: code %d", int(code))
	}
	m := &JCLManifest{
		ManifestID: 1, JobID: 1, CircuitID: c.CircuitID,
		InstructionCount: uint32(len(c.Gates)),
		Priority: 1, MaxRetries: 3, TimeoutMS: 1000,
	}
	for _, g := range c.Gates {
		ins := NewJCLInstruction(g.GateID, uint16(g.Type))
		ins.Arguments = append(append([]uint32{}, g.ControlQubits...), g.TargetQubits...)
		ins.ArgumentCount = uint16(len(ins.Arguments))
		m.Instructions = append(m.Instructions, *ins)
	}
	enc, err := MarshalV2(c, m)
	if err != nil {
		t.Fatalf("marshal v2: %v", err)
	}
	c2, m2, code, err := UnmarshalV2(enc)
	if err != nil || code != ErrNone {
		t.Fatalf("unmarshal v2: code %d, err %v", int(code), err)
	}
	if !reflect.DeepEqual(c, c2) {
		t.Errorf("v2 circuit round-trip mismatch:\n got %+v\nwant %+v", c2, c)
	}
	if !reflect.DeepEqual(m, m2) {
		t.Errorf("v2 manifest round-trip mismatch:\n got %+v\nwant %+v", m2, m)
	}
	dec := decodedCircuitSExpr(c2)
	if err := os.WriteFile("cross-decoded5.sexp", []byte(dec.String()+"\n"), 0644); err != nil {
		t.Fatalf("write decoded fixture: %v", err)
	}
}

// TestLoweredDemonHoleV2 runs the same v2 chain for the LOWERED
// N=2 DemonHole circuit (38 primitive gates, all T, no TDagger).
// The fixture is written by driver5 (demonhole5 mode).
func TestLoweredDemonHoleV2(t *testing.T) {
	path := os.Getenv("PUEIR_FIXTURE_V2_5_LOWERED")
	if path == "" {
		path = "cross-fixture5-lowered.sexp"
	}
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("read fixture %s: %v", path, err)
	}
	form, err := ParseSExpr(string(data))
	if err != nil {
		t.Fatalf("parse fixture: %v", err)
	}
	c, err := circuitFromSExpr(form)
	if err != nil {
		t.Fatalf("build circuit from fixture: %v", err)
	}
	if len(c.Gates) != 38 {
		t.Fatalf("fixture gate count %d, want 38", len(c.Gates))
	}
	for _, g := range c.Gates {
		if g.Type == GateTypeTDagger {
			t.Fatalf("lowered fixture contains TDagger gate %d", g.GateID)
		}
	}
	if code := ValidateCanonicalCircuit(c); code != ErrNone {
		t.Fatalf("fixture fails canonical validation: code %d", int(code))
	}
	m := &JCLManifest{
		ManifestID: 1, JobID: 1, CircuitID: c.CircuitID,
		InstructionCount: uint32(len(c.Gates)),
		Priority: 1, MaxRetries: 3, TimeoutMS: 1000,
	}
	for _, g := range c.Gates {
		ins := NewJCLInstruction(g.GateID, uint16(g.Type))
		ins.Arguments = append(append([]uint32{}, g.ControlQubits...), g.TargetQubits...)
		ins.ArgumentCount = uint16(len(ins.Arguments))
		m.Instructions = append(m.Instructions, *ins)
	}
	enc, err := MarshalV2(c, m)
	if err != nil {
		t.Fatalf("marshal v2: %v", err)
	}
	c2, m2, code, err := UnmarshalV2(enc)
	if err != nil || code != ErrNone {
		t.Fatalf("unmarshal v2: code %d, err %v", int(code), err)
	}
	if !reflect.DeepEqual(c, c2) {
		t.Errorf("v2 circuit round-trip mismatch:\n got %+v\nwant %+v", c2, c)
	}
	if !reflect.DeepEqual(m, m2) {
		t.Errorf("v2 manifest round-trip mismatch:\n got %+v\nwant %+v", m2, m)
	}
	dec := decodedCircuitSExpr(c2)
	if err := os.WriteFile("cross-decoded5-lowered.sexp", []byte(dec.String()+"\n"), 0644); err != nil {
		t.Fatalf("write decoded fixture: %v", err)
	}
}
