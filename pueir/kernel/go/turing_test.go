// PUEIR-001 Phase 14 continuation: Go serialization tests (section 3)
// and the cross-language Go side (section 4). Package main, Go standard
// library only. Tests the EXISTING Turing.go implementation; it does not
// rewrite the serializer. Where the existing format lacks a check
// (magic, version, stored checksum), the test asserts the absence
// explicitly instead of pretending the check exists.
package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/binary"
	"fmt"
	"os"
	"strconv"
	"strings"
	"testing"
)

// ---------------------------------------------------------------------------
// Section 3: record round-trips.
// ---------------------------------------------------------------------------

func TestGateMarshalRoundTrip(t *testing.T) {
	g := NewParameterizedGate(7, GateTypeRz, []uint32{2}, 0.5)
	b, err := g.MarshalBinary()
	if err != nil {
		t.Fatalf("marshal gate: %v", err)
	}
	// Big-endian field order: GateID (4) then Type (2).
	if len(b) < 6 || b[0] != 0 || b[1] != 0 || b[2] != 0 || b[3] != 7 {
		t.Fatalf("gate bytes do not start with big-endian id 7: % x", b[:6])
	}
	if b[4] != 0 || b[5] != 10 {
		t.Fatalf("gate type bytes are not big-endian 10 (Rz): % x", b[:6])
	}
	var g2 QuipperGate
	if err := g2.UnmarshalBinary(b); err != nil {
		t.Fatalf("unmarshal gate: %v", err)
	}
	if g2.GateID != 7 || g2.Type != GateTypeRz || g2.Parameter != 0.5 || !g2.HasParameter {
		t.Fatalf("gate round-trip mismatch: %+v", g2)
	}
	if len(g2.TargetQubits) != 1 || g2.TargetQubits[0] != 2 {
		t.Fatalf("gate targets mismatch: %+v", g2)
	}
	// Truncated input must be rejected.
	if err := new(QuipperGate).UnmarshalBinary(b[:5]); err == nil {
		t.Fatalf("truncated gate bytes accepted")
	}
	// A controlled gate round-trips its control list.
	c := NewQuipperGate(8, GateTypeCNOT, []uint32{1})
	if err := c.AddControl(0); err != nil {
		t.Fatalf("AddControl: %v", err)
	}
	cb, err := c.MarshalBinary()
	if err != nil {
		t.Fatalf("marshal cnot: %v", err)
	}
	var c2 QuipperGate
	if err := c2.UnmarshalBinary(cb); err != nil {
		t.Fatalf("unmarshal cnot: %v", err)
	}
	if len(c2.ControlQubits) != 1 || c2.ControlQubits[0] != 0 || c2.ControlCount != 1 {
		t.Fatalf("cnot controls mismatch: %+v", c2)
	}
}

func TestWireMarshalRoundTrip(t *testing.T) {
	w := NewQubit(0, 0)
	b, err := w.MarshalBinary()
	if err != nil {
		t.Fatalf("marshal wire: %v", err)
	}
	if len(b) != 44 {
		t.Fatalf("wire marshal length %d, want 44", len(b))
	}
	wantHash := sha256.Sum256([]byte("q0"))
	if w.NameHash != wantHash {
		t.Fatalf("wire name hash is not sha256(\"q0\")")
	}
	var w2 WireDeclaration
	if err := w2.UnmarshalBinary(b); err != nil {
		t.Fatalf("unmarshal wire: %v", err)
	}
	if w2 != *w {
		t.Fatalf("wire round-trip mismatch: %+v vs %+v", w2, *w)
	}
	if err := new(WireDeclaration).UnmarshalBinary(b[:10]); err == nil {
		t.Fatalf("truncated wire bytes accepted")
	}
	c := NewClassicalBit(5, 3)
	cb, err := c.MarshalBinary()
	if err != nil {
		t.Fatalf("marshal classical wire: %v", err)
	}
	var c2 WireDeclaration
	if err := c2.UnmarshalBinary(cb); err != nil {
		t.Fatalf("unmarshal classical wire: %v", err)
	}
	if c2.Type != WireTypeClassical || c2.BitWidth != 1 {
		t.Fatalf("classical wire mismatch: %+v", c2)
	}
}

func TestCircuitHeaderRoundTripAndLoss(t *testing.T) {
	c := &QuipperCircuit{
		CircuitID: 1, GateCount: 2, WireCount: 2, Depth: 3,
		QubitCount: 2, ClassicalBitCount: 0,
	}
	b, err := c.MarshalBinary()
	if err != nil {
		t.Fatalf("marshal circuit: %v", err)
	}
	if len(b) != 24 {
		t.Fatalf("circuit marshal length %d, want 24 (six uint32 header fields)", len(b))
	}
	var c2 QuipperCircuit
	if err := c2.UnmarshalBinary(b); err != nil {
		t.Fatalf("unmarshal circuit: %v", err)
	}
	if c2.CircuitID != c.CircuitID || c2.GateCount != c.GateCount || c2.WireCount != c.WireCount ||
		c2.Depth != c.Depth || c2.QubitCount != c.QubitCount || c2.ClassicalBitCount != c.ClassicalBitCount {
		t.Fatalf("circuit header round-trip mismatch: %+v vs %+v", c2, *c)
	}
	// DOCUMENTED FORMAT LIMIT: MarshalBinary writes only the six scalar
	// header fields. Gates and Wires are NOT in the bytes.
	c.Gates = []QuipperGate{*NewQuipperGate(1, GateTypeHadamard, []uint32{0})}
	c.Wires = []WireDeclaration{*NewQubit(0, 0)}
	b2, err := c.MarshalBinary()
	if err != nil {
		t.Fatalf("marshal circuit with records: %v", err)
	}
	if !bytes.Equal(b, b2) {
		t.Fatalf("circuit bytes changed when gates/wires were added (they are not serialized)")
	}
	var c3 QuipperCircuit
	if err := c3.UnmarshalBinary(b2); err != nil {
		t.Fatalf("unmarshal circuit with records: %v", err)
	}
	if len(c3.Gates) != 0 || len(c3.Wires) != 0 {
		t.Fatalf("expected gates/wires dropped by the format, got %d/%d", len(c3.Gates), len(c3.Wires))
	}
}

func TestManifestRoundTripAndLoss(t *testing.T) {
	m := NewJCLManifest(1, 1, 1)
	if err := m.AddInstruction(*NewJCLInstruction(1, JCLOpcodeSubmit)); err != nil {
		t.Fatalf("AddInstruction: %v", err)
	}
	b, err := m.MarshalBinary()
	if err != nil {
		t.Fatalf("marshal manifest: %v", err)
	}
	var m2 JCLManifest
	if err := m2.UnmarshalBinary(b); err != nil {
		t.Fatalf("unmarshal manifest: %v", err)
	}
	if m2.ManifestID != 1 || m2.JobID != 1 || m2.CircuitID != 1 || m2.InstructionCount != 1 {
		t.Fatalf("manifest scalar mismatch: %+v", m2)
	}
	// DOCUMENTED FORMAT LIMIT: Instructions are not in the bytes.
	if len(m2.Instructions) != 0 {
		t.Fatalf("expected instructions dropped by the format, got %d", len(m2.Instructions))
	}
}

func TestTraceRoundTrip(t *testing.T) {
	tr := &CircuitExecutionTrace{
		TraceID: 1, CircuitID: 1, ExecutionTimeNS: 42,
		SuccessCount: 100, TotalShots: 100, FidelityEstimate: 0.99,
		MeasurementCount: 2, Measurements: []uint64{0, 1},
	}
	b, err := tr.MarshalBinary()
	if err != nil {
		t.Fatalf("marshal trace: %v", err)
	}
	var tr2 CircuitExecutionTrace
	if err := tr2.UnmarshalBinary(b); err != nil {
		t.Fatalf("unmarshal trace: %v", err)
	}
	if tr2.TraceID != 1 || tr2.SuccessCount != 100 || tr2.FidelityEstimate != 0.99 ||
		len(tr2.Measurements) != 2 || tr2.Measurements[1] != 1 {
		t.Fatalf("trace round-trip mismatch: %+v", tr2)
	}
}

func TestInstructionRoundTrip(t *testing.T) {
	j := NewJCLInstruction(3, JCLOpcodeBatch)
	if err := j.AddArgument(7); err != nil {
		t.Fatalf("AddArgument: %v", err)
	}
	if err := j.AddArgument(9); err != nil {
		t.Fatalf("AddArgument: %v", err)
	}
	b, err := j.MarshalBinary()
	if err != nil {
		t.Fatalf("marshal instruction: %v", err)
	}
	var j2 JCLInstruction
	if err := j2.UnmarshalBinary(b); err != nil {
		t.Fatalf("unmarshal instruction: %v", err)
	}
	if j2.InstructionID != 3 || j2.OpCode != JCLOpcodeBatch ||
		len(j2.Arguments) != 2 || j2.Arguments[0] != 7 || j2.Arguments[1] != 9 {
		t.Fatalf("instruction round-trip mismatch: %+v", j2)
	}
}

// ---------------------------------------------------------------------------
// Section 3: hashes. The hash functions hash only scalar fields.
// ---------------------------------------------------------------------------

func TestHashes(t *testing.T) {
	c := &QuipperCircuit{CircuitID: 1, GateCount: 2, QubitCount: 2, Depth: 3}
	s1, cr1, f1 := ComputeCircuitHash(c)
	s2, cr2, f2 := ComputeCircuitHash(c)
	if s1 != s2 || cr1 != cr2 || f1 != f2 {
		t.Fatalf("circuit hash is not deterministic")
	}
	c2 := *c
	c2.CircuitID = 2
	s3, cr3, f3 := ComputeCircuitHash(&c2)
	if s3 == s1 || cr3 == cr1 || f3 == f1 {
		t.Fatalf("circuit hash did not change when CircuitID changed")
	}
	// DOCUMENTED: gates are NOT hashed. Changing the gate list leaves
	// all three hashes unchanged.
	c3 := *c
	c3.Gates = []QuipperGate{*NewQuipperGate(1, GateTypeHadamard, []uint32{0})}
	s4, cr4, f4 := ComputeCircuitHash(&c3)
	if s4 != s1 || cr4 != cr1 || f4 != f1 {
		t.Fatalf("circuit hash changed when only the gate list changed (gates are not hashed)")
	}
	m := NewJCLManifest(1, 1, 1)
	ms1, mc1, mf1 := ComputeManifestHash(m)
	ms2, mc2, mf2 := ComputeManifestHash(m)
	if ms1 != ms2 || mc1 != mc2 || mf1 != mf2 {
		t.Fatalf("manifest hash is not deterministic")
	}
	tr := &CircuitExecutionTrace{TraceID: 1, CircuitID: 1, TotalShots: 100, SuccessCount: 100}
	ts1, tc1, tf1 := ComputeTraceHash(tr)
	ts2, tc2, tf2 := ComputeTraceHash(tr)
	if ts1 != ts2 || tc1 != tc2 || tf1 != tf2 {
		t.Fatalf("trace hash is not deterministic")
	}
}

// ---------------------------------------------------------------------------
// Section 3: validators and error codes.
// ---------------------------------------------------------------------------

func TestValidators(t *testing.T) {
	if err := (&QuipperGate{GateID: 0, Type: GateTypeHadamard, TargetCount: 1}).Validate(); err == nil {
		t.Fatalf("gate with id 0 accepted")
	}
	if err := (&QuipperGate{GateID: 1, Type: 99, TargetCount: 1}).Validate(); err == nil {
		t.Fatalf("gate with type 99 accepted")
	}
	if err := (&QuipperGate{GateID: 1, Type: GateTypeHadamard, TargetCount: 0}).Validate(); err == nil {
		t.Fatalf("gate with no targets accepted")
	}
	if err := NewParameterizedGate(1, GateTypeHadamard, []uint32{0}, 0.5).Validate(); err == nil {
		t.Fatalf("parameterized Hadamard accepted (Go rejects parameters on non-parameterized gates)")
	}
	if err := NewParameterizedGate(1, GateTypeRx, []uint32{0}, 0.5).Validate(); err != nil {
		t.Fatalf("parameterized Rx rejected: %v", err)
	}
	// Validator disagreement (recorded, not hidden): Haskell validateGate
	// accepts a parameter on CNOT; Go rejects it.
	if err := NewParameterizedGate(1, GateTypeCNOT, []uint32{1}, 0.5).Validate(); err == nil {
		t.Fatalf("parameterized CNOT accepted by Go (expected rejection; Haskell accepts it)")
	}
	if err := (&WireDeclaration{WireID: 0, Type: WireTypeQubit, BitWidth: 1}).Validate(); err == nil {
		t.Fatalf("wire with id 0 accepted")
	}
	if err := (&WireDeclaration{WireID: 1, Type: 99, BitWidth: 1}).Validate(); err == nil {
		t.Fatalf("wire with type 99 accepted")
	}
	if err := (&WireDeclaration{WireID: 1, Type: WireTypeQubit, BitWidth: 0}).Validate(); err == nil {
		t.Fatalf("wire with bit width 0 accepted")
	}
	if err := (&WireDeclaration{WireID: 1, Type: WireTypeQubit, BitWidth: 2}).Validate(); err == nil {
		t.Fatalf("qubit wire with bit width 2 accepted")
	}
	if err := (&QuipperCircuit{CircuitID: 0, QubitCount: 1}).Validate(); err == nil {
		t.Fatalf("circuit with id 0 accepted")
	}
	if err := (&QuipperCircuit{CircuitID: 1, QubitCount: 0}).Validate(); err == nil {
		t.Fatalf("circuit with 0 qubits accepted")
	}
	if err := (&QuipperCircuit{CircuitID: 1, QubitCount: 1, GateCount: 1, Depth: 0}).Validate(); err == nil {
		t.Fatalf("circuit with gates and depth 0 accepted")
	}
	if err := (&JCLManifest{ManifestID: 1, JobID: 1, CircuitID: 1, MaxRetries: 101}).Validate(); err == nil {
		t.Fatalf("manifest with 101 retries accepted")
	}
	if err := (&CircuitExecutionTrace{TraceID: 1, CircuitID: 1, TotalShots: 100, SuccessCount: 101}).Validate(); err == nil {
		t.Fatalf("trace with success > shots accepted")
	}
}

func TestValidateCircuitWithCodes(t *testing.T) {
	cases := []struct {
		c    *QuipperCircuit
		want TuringError
	}{
		{nil, ErrEmptyCircuit},
		{&QuipperCircuit{}, ErrEmptyCircuit},
		{&QuipperCircuit{CircuitID: 0, GateCount: 1}, ErrInvalidMagic},
		{&QuipperCircuit{CircuitID: 1, GateCount: 2, Gates: []QuipperGate{{}}}, ErrGateCountMismatch},
		{&QuipperCircuit{CircuitID: 1, GateCount: 1, Gates: []QuipperGate{{}}, WireCount: 1}, ErrWireCountMismatch},
		{&QuipperCircuit{CircuitID: 1, GateCount: 1, Gates: []QuipperGate{{}}}, ErrNone},
	}
	for i, tc := range cases {
		if got := ValidateCircuitWithCodes(tc.c); got != tc.want {
			t.Fatalf("case %d: got %v (%d), want %v (%d)", i, got, uint16(got), tc.want, uint16(tc.want))
		}
	}
	// Numeric codes 0..9 in the same order as the Haskell TuringError.
	want := []TuringError{ErrNone, ErrInvalidMagic, ErrUnsupportedVersion, ErrChecksumMismatch,
		ErrGateCountMismatch, ErrWireCountMismatch, ErrEmptyCircuit, ErrInvalidGate,
		ErrDuplicateWire, ErrQubitCountMismatch}
	for i, e := range want {
		if uint16(e) != uint16(i) {
			t.Fatalf("error code %v is %d, want %d", e, uint16(e), i)
		}
	}
	if ErrNone.Error() != "no error" || ErrInvalidMagic.Error() != "invalid magic header" ||
		ErrChecksumMismatch.Error() != "checksum mismatch" || ErrQubitCountMismatch.Error() != "qubit count mismatch" {
		t.Fatalf("error strings mismatch")
	}
}

// ---------------------------------------------------------------------------
// Section 3: missing rejections, asserted as absent (not fabricated).
// MagicHeaderQuipper and VersionQuipper are declared constants only;
// they are never written by MarshalBinary and never checked by
// UnmarshalBinary. No checksum is stored in any record, and Unmarshal
// never verifies one. These tests prove the absence by execution.
// ---------------------------------------------------------------------------

func TestNoMagicVersionOrChecksumCheck(t *testing.T) {
	// All-zero 24-byte circuit header unmarshals without error: there
	// is no magic check.
	var c QuipperCircuit
	if err := c.UnmarshalBinary(make([]byte, 24)); err != nil {
		t.Fatalf("all-zero circuit header rejected (expected acceptance: no magic check exists): %v", err)
	}
	// Flipping a payload bit in a marshaled gate still unmarshals: there
	// is no checksum check.
	g := NewQuipperGate(1, GateTypeHadamard, []uint32{0})
	b, err := g.MarshalBinary()
	if err != nil {
		t.Fatalf("marshal: %v", err)
	}
	b[3] ^= 0x01 // change GateID 1 -> 0 in the bytes
	var g2 QuipperGate
	if err := g2.UnmarshalBinary(b); err != nil {
		t.Fatalf("bit-flipped gate rejected (expected acceptance: no checksum check exists): %v", err)
	}
	if g2.GateID != 0 {
		t.Fatalf("bit flip did not change the decoded gate id (want 0, got %d)", g2.GateID)
	}
	// The magic/version constants exist but are unused in the format.
	if MagicHeaderQuipper != 0x5149505F || VersionQuipper != 0x0001 {
		t.Fatalf("magic/version constants changed")
	}
	_ = binary.BigEndian // encoding/binary is the byte-order authority
}

// ---------------------------------------------------------------------------
// Section 4: minimal S-expression reader for the canonical circuit form.
// (circuit (id N) (gates (gate ...) ...) (wires (wire ...) ...))
// ---------------------------------------------------------------------------

type sexpr struct {
	atom  string
	kids  []*sexpr
	isList bool
}

func parseSExpr(s string) (*sexpr, error) {
	toks, err := tokenizeSExpr(s)
	if err != nil {
		return nil, err
	}
	e, rest, err := parseOneSExpr(toks)
	if err != nil {
		return nil, err
	}
	if len(rest) != 0 {
		return nil, fmt.Errorf("trailing tokens: %v", rest)
	}
	return e, nil
}

func tokenizeSExpr(s string) ([]string, error) {
	var toks []string
	for i := 0; i < len(s); {
		c := s[i]
		switch {
		case c == '(' || c == ')':
			toks = append(toks, string(c))
			i++
		case c == ' ' || c == '\n' || c == '\t' || c == '\r':
			i++
		default:
			j := i
			for j < len(s) && s[j] != '(' && s[j] != ')' && s[j] != ' ' && s[j] != '\n' && s[j] != '\t' && s[j] != '\r' {
				j++
			}
			toks = append(toks, s[i:j])
			i = j
		}
	}
	return toks, nil
}

func parseOneSExpr(toks []string) (*sexpr, []string, error) {
	if len(toks) == 0 {
		return nil, nil, fmt.Errorf("unexpected end of input")
	}
	if toks[0] == "(" {
		e := &sexpr{isList: true}
		rest := toks[1:]
		for len(rest) > 0 && rest[0] != ")" {
			var kid *sexpr
			var err error
			kid, rest, err = parseOneSExpr(rest)
			if err != nil {
				return nil, nil, err
			}
			e.kids = append(e.kids, kid)
		}
		if len(rest) == 0 {
			return nil, nil, fmt.Errorf("unterminated list")
		}
		return e, rest[1:], nil
	}
	if toks[0] == ")" {
		return nil, nil, fmt.Errorf("unexpected closing paren")
	}
	return &sexpr{atom: toks[0]}, toks[1:], nil
}

func (e *sexpr) field(name string) *sexpr {
	if !e.isList {
		return nil
	}
	for _, k := range e.kids {
		if k.isList && len(k.kids) > 0 && !k.kids[0].isList && k.kids[0].atom == name {
			return k
		}
	}
	return nil
}

func atoi32(s string) (uint32, error) {
	n, err := strconv.ParseUint(s, 10, 32)
	if err != nil {
		return 0, err
	}
	return uint32(n), nil
}

var gateTypeByName = map[string]uint16{
	"Hadamard": GateTypeHadamard, "PauliX": GateTypePauliX, "PauliY": GateTypePauliY,
	"PauliZ": GateTypePauliZ, "S": GateTypeS, "T": GateTypeT, "SGate": GateTypeSGate,
	"TGate": GateTypeTGate, "Rx": GateTypeRx, "Ry": GateTypeRy, "Rz": GateTypeRz,
	"CNOT": GateTypeCNOT, "CZ": GateTypeCZ, "SWAP": GateTypeSWAP, "Toffoli": GateTypeToffoli,
	"Measure": GateTypeMeasure, "ControlledU": GateTypeControlledU,
	"ControlledRz": GateTypeControlledRz, "QFT": GateTypeQFT, "QFTInverse": GateTypeQFTInverse,
}

var gateNameByType = map[uint16]string{}

func init() {
	for n, c := range gateTypeByName {
		gateNameByType[c] = n
	}
}

func wireNameFor(wType uint16, id uint32) string {
	switch wType {
	case WireTypeQubit:
		return fmt.Sprintf("q%d", id)
	case WireTypeClassical:
		return fmt.Sprintf("c%d", id)
	default:
		return fmt.Sprintf("m%d", id)
	}
}

func printGateSExpr(g *QuipperGate) string {
	var sb strings.Builder
	sb.WriteString("(gate (id ")
	sb.WriteString(strconv.FormatUint(uint64(g.GateID), 10))
	sb.WriteString(") (type ")
	sb.WriteString(gateNameByType[g.Type])
	sb.WriteString(") (controls")
	for _, c := range g.ControlQubits {
		sb.WriteString(" ")
		sb.WriteString(strconv.FormatUint(uint64(c), 10))
	}
	sb.WriteString(") (targets")
	for _, tq := range g.TargetQubits {
		sb.WriteString(" ")
		sb.WriteString(strconv.FormatUint(uint64(tq), 10))
	}
	sb.WriteString(") (parameter ")
	if g.HasParameter {
		sb.WriteString(strconv.FormatFloat(g.Parameter, 'g', -1, 64))
	} else {
		sb.WriteString("none")
	}
	sb.WriteString("))")
	return sb.String()
}

func printWireSExpr(w *WireDeclaration) string {
	wt := "Qubit"
	if w.Type == WireTypeClassical {
		wt = "Classical"
	} else if w.Type == WireTypeMixed {
		wt = "Mixed"
	}
	return fmt.Sprintf("(wire (id %d) (type %s) (bitwidth %d) (input %v) (output %v))",
		w.WireID, wt, w.BitWidth, w.IsInput, w.IsOutput)
}

// circuitDepthGo is the test's own implementation of the touch-count
// rule (max gates touching one qubit), used to cross-check Haskell's
// circuitDepth on the same gate list.
func circuitDepthGo(gates []*QuipperGate) uint32 {
	counts := map[uint32]uint32{}
	var max uint32
	touch := func(q uint32) {
		counts[q]++
		if counts[q] > max {
			max = counts[q]
		}
	}
	for _, g := range gates {
		for _, q := range g.ControlQubits {
			touch(q)
		}
		for _, q := range g.TargetQubits {
			touch(q)
		}
	}
	return max
}

func TestCrossLanguage(t *testing.T) {
	path := os.Getenv("PUEIR_FIXTURE")
	if path == "" {
		path = "cross-fixture.sexp"
	}
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("read fixture %s: %v", path, err)
	}
	form, err := parseSExpr(string(data))
	if err != nil {
		t.Fatalf("parse fixture: %v", err)
	}
	if len(form.kids) == 0 || form.kids[0].atom != "circuit" {
		t.Fatalf("fixture top form is not a circuit")
	}
	idF := form.field("id")
	circuitID, err := atoi32(idF.kids[1].atom)
	if err != nil {
		t.Fatalf("circuit id: %v", err)
	}
	gatesF := form.field("gates")
	wiresF := form.field("wires")
	var gates []*QuipperGate
	var wires []*WireDeclaration
	for _, gf := range gatesF.kids[1:] {
		gid, err := atoi32(gf.field("id").kids[1].atom)
		if err != nil {
			t.Fatalf("gate id: %v", err)
		}
		gt, ok := gateTypeByName[gf.field("type").kids[1].atom]
		if !ok {
			t.Fatalf("unknown gate type %s", gf.field("type").kids[1].atom)
		}
		var targets, controls []uint32
		for _, a := range gf.field("targets").kids[1:] {
			n, err := atoi32(a.atom)
			if err != nil {
				t.Fatalf("target: %v", err)
			}
			targets = append(targets, n)
		}
		for _, a := range gf.field("controls").kids[1:] {
			n, err := atoi32(a.atom)
			if err != nil {
				t.Fatalf("control: %v", err)
			}
			controls = append(controls, n)
		}
		var g *QuipperGate
		pf := gf.field("parameter")
		if pf.kids[1].atom == "none" {
			g = NewQuipperGate(gid, gt, targets)
		} else {
			p, err := strconv.ParseFloat(pf.kids[1].atom, 64)
			if err != nil {
				t.Fatalf("parameter: %v", err)
			}
			g = NewParameterizedGate(gid, gt, targets, p)
		}
		for _, c := range controls {
			if err := g.AddControl(c); err != nil {
				t.Fatalf("AddControl: %v", err)
			}
		}
		if err := g.Validate(); err != nil {
			t.Fatalf("gate %d failed Go validation: %v", gid, err)
		}
		// Marshal/unmarshal round-trip of this record.
		b, err := g.MarshalBinary()
		if err != nil {
			t.Fatalf("marshal gate %d: %v", gid, err)
		}
		var g2 QuipperGate
		if err := g2.UnmarshalBinary(b); err != nil {
			t.Fatalf("unmarshal gate %d: %v", gid, err)
		}
		if g2.GateID != g.GateID || g2.Type != g.Type || g2.Parameter != g.Parameter ||
			g2.HasParameter != g.HasParameter || len(g2.TargetQubits) != len(targets) ||
			len(g2.ControlQubits) != len(controls) {
			t.Fatalf("gate %d round-trip mismatch: %+v vs %+v", gid, g2, *g)
		}
		gates = append(gates, g)
	}
	var qubitCount, classicalCount uint32
	for _, wf := range wiresF.kids[1:] {
		wid, err := atoi32(wf.field("id").kids[1].atom)
		if err != nil {
			t.Fatalf("wire id: %v", err)
		}
		wtName := wf.field("type").kids[1].atom
		var wt uint16
		switch wtName {
		case "Qubit":
			wt = WireTypeQubit
			qubitCount++
		case "Classical":
			wt = WireTypeClassical
			classicalCount++
		case "Mixed":
			wt = WireTypeMixed
		default:
			t.Fatalf("unknown wire type %s", wtName)
		}
		bw, err := atoi32(wf.field("bitwidth").kids[1].atom)
		if err != nil {
			t.Fatalf("bitwidth: %v", err)
		}
		inp := wf.field("input").kids[1].atom == "true"
		outp := wf.field("output").kids[1].atom == "true"
		// Go-side naming convention (not in the Haskell record): q<id>/c<id>.
		w := NewWireDeclaration(wid, wt, uint16(bw), wireNameFor(wt, wid), inp, outp)
		// VALIDATOR DISAGREEMENT (executed, recorded): Go's WireDeclaration
		// Validate() rejects WireID 0; Haskell's validateCircuit has no
		// such rule and accepts wire id 0. The fixture's wire ids are the
		// qubit indices 0..3, so wire 0 is rejected by Go validation but
		// its marshal/unmarshal round-trip is still verified below.
		if err := w.Validate(); err != nil {
			if wid == 0 {
				t.Logf("wire 0: Go validation rejects id 0 (Haskell accepts it) — validator disagreement, recorded")
			} else {
				t.Fatalf("wire %d failed Go validation: %v", wid, err)
			}
		}
		b, err := w.MarshalBinary()
		if err != nil {
			t.Fatalf("marshal wire %d: %v", wid, err)
		}
		var w2 WireDeclaration
		if err := w2.UnmarshalBinary(b); err != nil {
			t.Fatalf("unmarshal wire %d: %v", wid, err)
		}
		if w2 != *w {
			t.Fatalf("wire %d round-trip mismatch: %+v vs %+v", wid, w2, *w)
		}
		wires = append(wires, w)
	}
	depth := circuitDepthGo(gates)
	var sb strings.Builder
	sb.WriteString("(decoded-circuit (circuit (id ")
	sb.WriteString(strconv.FormatUint(uint64(circuitID), 10))
	sb.WriteString(") (gates")
	for _, g := range gates {
		sb.WriteString(" ")
		sb.WriteString(printGateSExpr(g))
	}
	sb.WriteString(") (wires")
	for _, w := range wires {
		sb.WriteString(" ")
		sb.WriteString(printWireSExpr(w))
	}
	sb.WriteString(")) (depth ")
	sb.WriteString(strconv.FormatUint(uint64(depth), 10))
	sb.WriteString(") (error-codes")
	codes := []struct {
		name string
		code TuringError
	}{
		{"none", ErrNone}, {"invalid-magic", ErrInvalidMagic},
		{"unsupported-version", ErrUnsupportedVersion}, {"checksum-mismatch", ErrChecksumMismatch},
		{"gate-count-mismatch", ErrGateCountMismatch}, {"wire-count-mismatch", ErrWireCountMismatch},
		{"empty-circuit", ErrEmptyCircuit}, {"invalid-gate", ErrInvalidGate},
		{"duplicate-wire", ErrDuplicateWire}, {"qubit-count-mismatch", ErrQubitCountMismatch},
	}
	for _, c := range codes {
		sb.WriteString(" (")
		sb.WriteString(c.name)
		sb.WriteString(" ")
		sb.WriteString(strconv.FormatUint(uint64(c.code), 10))
		sb.WriteString(")")
	}
	sb.WriteString("))")
	out := os.Getenv("PUEIR_DECODED")
	if out == "" {
		out = "cross-decoded.sexp"
	}
	if err := os.WriteFile(out, []byte(sb.String()+"\n"), 0644); err != nil {
		t.Fatalf("write decoded file: %v", err)
	}
	t.Logf("cross-language: %d gates, %d wires, %d qubits, %d classical, depth %d",
		len(gates), len(wires), qubitCount, classicalCount, depth)
}
