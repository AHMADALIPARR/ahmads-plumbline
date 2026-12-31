// Complete v2 serialization tests (PUEIR-002 section 6) and the
// cross-language v2 chain (section 7). Go standard library only.
package main

import (
	"os"
	"reflect"
	"testing"
)

func TestV2RoundTrip(t *testing.T) {
	c := &QuipperCircuit{
		CircuitID: 1, GateCount: 3, WireCount: 2, Depth: 2, QubitCount: 2, ClassicalBitCount: 0,
		Gates: []QuipperGate{
			*NewQuipperGate(1, GateTypeHadamard, []uint32{0}),
			*NewParameterizedGate(2, GateTypeRz, []uint32{0}, 0.5),
			*NewQuipperGate(3, GateTypeCNOT, []uint32{1}),
		},
		Wires: []WireDeclaration{
			*NewQubit(1, 0),
			*NewQubit(2, 1),
		},
	}
	// The CNOT needs its control set (the constructor takes targets only).
	if err := c.Gates[2].AddControl(0); err != nil {
		t.Fatalf("AddControl: %v", err)
	}
	m := &JCLManifest{
		ManifestID: 1, JobID: 1, CircuitID: 1, InstructionCount: 2,
		Priority: 1, Deadline: 0, RetryPolicy: 0, MaxRetries: 3, TimeoutMS: 1000, ResourceRequest: 0,
		Instructions: []JCLInstruction{
			*NewJCLInstruction(1, GateTypeHadamard),
			*NewJCLInstruction(2, GateTypeCNOT),
		},
	}
	m.Instructions[0].Arguments = []uint32{0}
	m.Instructions[0].ArgumentCount = 1
	m.Instructions[1].Arguments = []uint32{0, 1}
	m.Instructions[1].ArgumentCount = 2
	data, err := MarshalV2(c, m)
	if err != nil {
		t.Fatalf("marshal v2: %v", err)
	}
	// Magic and version bytes are the first six bytes.
	if len(data) < 6 || data[0] != 0x51 || data[1] != 0x49 || data[2] != 0x50 || data[3] != 0x5F {
		t.Fatalf("magic bytes wrong: % x", data[:4])
	}
	if data[4] != 0 || data[5] != 2 {
		t.Fatalf("version bytes wrong: % x", data[4:6])
	}
	c2, m2, code, err := UnmarshalV2(data)
	if err != nil || code != ErrNone {
		t.Fatalf("unmarshal v2: code %d, err %v", int(code), err)
	}
	if !reflect.DeepEqual(c, c2) {
		t.Errorf("circuit round-trip mismatch:\n got %+v\nwant %+v", c2, c)
	}
	if !reflect.DeepEqual(m, m2) {
		t.Errorf("manifest round-trip mismatch:\n got %+v\nwant %+v", m2, m)
	}
}

func TestV2NoManifest(t *testing.T) {
	c := &QuipperCircuit{
		CircuitID: 1, GateCount: 1, WireCount: 1, Depth: 1, QubitCount: 1,
		Gates: []QuipperGate{*NewQuipperGate(1, GateTypeHadamard, []uint32{0})},
		Wires: []WireDeclaration{*NewQubit(1, 0)},
	}
	data, err := MarshalV2(c, nil)
	if err != nil {
		t.Fatalf("marshal v2: %v", err)
	}
	c2, m2, code, err := UnmarshalV2(data)
	if err != nil || code != ErrNone {
		t.Fatalf("unmarshal v2: code %d, err %v", int(code), err)
	}
	if m2 != nil {
		t.Errorf("manifest should be nil, got %+v", m2)
	}
	if !reflect.DeepEqual(c, c2) {
		t.Errorf("circuit round-trip mismatch: got %+v, want %+v", c2, c)
	}
}

func TestV2Rejects(t *testing.T) {
	c := &QuipperCircuit{
		CircuitID: 1, GateCount: 2, WireCount: 1, Depth: 1, QubitCount: 1,
		Gates: []QuipperGate{
			*NewQuipperGate(1, GateTypeHadamard, []uint32{0}),
			*NewParameterizedGate(2, GateTypeRz, []uint32{0}, 0.5),
		},
		Wires: []WireDeclaration{*NewQubit(1, 0)},
	}
	data, err := MarshalV2(c, nil)
	if err != nil {
		t.Fatalf("marshal v2: %v", err)
	}
	// Truncated (last byte missing).
	if _, _, code, err := UnmarshalV2(data[:len(data)-1]); err == nil {
		t.Errorf("truncated record accepted (code %d)", int(code))
	}
	// Truncated in the middle of the gate section.
	if _, _, code, err := UnmarshalV2(data[:20]); err == nil {
		t.Errorf("short record accepted (code %d)", int(code))
	}
	// Incorrect magic.
	badMagic := append([]byte(nil), data...)
	badMagic[0] = 0x00
	if _, _, code, err := UnmarshalV2(badMagic); err == nil || code != ErrInvalidMagic {
		t.Errorf("bad magic: got code %d err %v, want ErrInvalidMagic", int(code), err)
	}
	// Unsupported version (version bytes 0x0003).
	badVer := append([]byte(nil), data...)
	badVer[4] = 0
	badVer[5] = 3
	if _, _, code, err := UnmarshalV2(badVer); err == nil || code != ErrUnsupportedVersion {
		t.Errorf("bad version: got code %d err %v, want ErrUnsupportedVersion", int(code), err)
	}
	// Checksum mismatch: flip a payload byte that does not break
	// the structure (a gate parameter byte near the end of the
	// payload, before the checksums).
	badSum := append([]byte(nil), data...)
	// Flip a byte inside the second gate's parameter field.
	badSum[len(badSum)-40] ^= 0xFF
	if _, _, code, err := UnmarshalV2(badSum); err == nil || code != ErrChecksumMismatch {
		t.Errorf("bad checksum: got code %d err %v, want ErrChecksumMismatch", int(code), err)
	}
	// Invalid length: inflate the gate count in the header.
	// Header layout: magic 4, version 2, circuitId 4, gateCount 4
	// (offset 10).
	badLen := append([]byte(nil), data...)
	badLen[10] = 0x00
	badLen[11] = 0x00
	badLen[12] = 0xFF
	badLen[13] = 0xFF
	if _, _, code, err := UnmarshalV2(badLen); err == nil || code != ErrGateCountMismatch {
		t.Errorf("bad gate count: got code %d err %v, want ErrGateCountMismatch", int(code), err)
	}
	// Trailing bytes after the checksums.
	trailing := append(append([]byte(nil), data...), 0x00)
	if _, _, code, err := UnmarshalV2(trailing); err == nil {
		t.Errorf("trailing bytes accepted (code %d)", int(code))
	}
}

func TestV2RejectsV1(t *testing.T) {
	// A v1 record (header only, no magic) must be rejected as
	// ErrInvalidMagic by the v2 decoder.
	c := &QuipperCircuit{
		CircuitID: 1, GateCount: 1, WireCount: 1, Depth: 1, QubitCount: 1,
		Gates: []QuipperGate{*NewQuipperGate(1, GateTypeHadamard, []uint32{0})},
		Wires: []WireDeclaration{*NewQubit(1, 0)},
	}
	b, err := c.MarshalBinary()
	if err != nil {
		t.Fatalf("marshal v1: %v", err)
	}
	if _, _, code, err := UnmarshalV2(b); err == nil || code != ErrInvalidMagic {
		t.Errorf("v1 record: got code %d err %v, want ErrInvalidMagic", int(code), err)
	}
}

// TestV2CrossLanguage runs the section-7 chain for the N=2 DemonHole
// circuit: S-expression -> Go records -> complete v2 serialization
// -> binary decoding -> decoded S-expression for the Haskell
// crosscheck. The fixture is written by the Haskell driver
// (driver2 demonhole-circ mode).
func TestV2CrossLanguage(t *testing.T) {
	path := os.Getenv("PUEIR_FIXTURE_V2")
	if path == "" {
		path = "cross-fixture-v2.sexp"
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
	if code := ValidateCanonicalCircuit(c); code != ErrNone {
		t.Fatalf("fixture fails canonical validation: code %d", int(code))
	}
	// Manifest: one instruction per gate.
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
	// Write the decoded form for the Haskell crosscheck.
	dec := decodedCircuitSExpr(c2)
	if err := os.WriteFile("cross-decoded-v2.sexp", []byte(dec.String()+"\n"), 0644); err != nil {
		t.Fatalf("write decoded fixture: %v", err)
	}
}
