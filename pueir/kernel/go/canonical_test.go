// Canonical validation corpus test (PUEIR-002 section 5).
// Reads the corpus written by the Haskell driver (driver2 validators
// mode) and executes the same records through the Go canonical
// validator, requiring identical acceptance decisions and error
// codes. Go standard library only.
package main

import (
	"fmt"
	"os"
	"strconv"
	"testing"
)

func manifestFromSExpr(e *SExpr) (*JCLManifest, error) {
	if e == nil || !e.IsList || len(e.Children) == 0 || e.Children[0].Atom != "manifest" {
		return nil, fmt.Errorf("not a manifest form")
	}
	m := &JCLManifest{}
	u := func(key string) (uint32, error) {
		f := e.field(key)
		if len(f) != 1 {
			return 0, fmt.Errorf("manifest: missing %s", key)
		}
		return atomUint(f[0].Atom)
	}
	var err error
	if m.ManifestID, err = u("id"); err != nil {
		return nil, err
	}
	if m.JobID, err = u("job"); err != nil {
		return nil, err
	}
	if m.CircuitID, err = u("circuit"); err != nil {
		return nil, err
	}
	if m.InstructionCount, err = u("instructions"); err != nil {
		return nil, err
	}
	retriesF := e.field("retries")
	if len(retriesF) != 1 {
		return nil, fmt.Errorf("manifest: missing retries")
	}
	r, err := atomUint(retriesF[0].Atom)
	if err != nil {
		return nil, err
	}
	m.MaxRetries = uint16(r)
	return m, nil
}

func traceFromSExpr(e *SExpr) (*CircuitExecutionTrace, error) {
	if e == nil || !e.IsList || len(e.Children) == 0 || e.Children[0].Atom != "trace" {
		return nil, fmt.Errorf("not a trace form")
	}
	t := &CircuitExecutionTrace{}
	u := func(key string) (uint32, error) {
		f := e.field(key)
		if len(f) != 1 {
			return 0, fmt.Errorf("trace: missing %s", key)
		}
		return atomUint(f[0].Atom)
	}
	var err error
	if t.TraceID, err = u("id"); err != nil {
		return nil, err
	}
	if t.CircuitID, err = u("circuit"); err != nil {
		return nil, err
	}
	if t.TotalShots, err = u("shots"); err != nil {
		return nil, err
	}
	if t.SuccessCount, err = u("success"); err != nil {
		return nil, err
	}
	return t, nil
}

func TestCanonicalCorpus(t *testing.T) {
	data, err := os.ReadFile("corpus.sexp")
	if err != nil {
		t.Fatalf("read corpus: %v", err)
	}
	root, err := ParseSExpr(string(data))
	if err != nil {
		t.Fatalf("parse corpus: %v", err)
	}
	if !root.IsList || len(root.Children) == 0 || root.Children[0].Atom != "corpus" {
		t.Fatalf("corpus top form is not a corpus")
	}
	cases := root.Children[1:]
	if len(cases) == 0 {
		t.Fatalf("corpus has no cases")
	}
	for i, cs := range cases {
		kindF := cs.field("kind")
		if len(kindF) != 1 {
			t.Errorf("case %d: missing kind", i+1)
			continue
		}
		kind := kindF[0].Atom
		expectF := cs.field("expect")
		if len(expectF) != 1 {
			t.Errorf("case %d: missing expect", i+1)
			continue
		}
		expect, err := strconv.Atoi(expectF[0].Atom)
		if err != nil {
			t.Errorf("case %d: bad expect: %v", i+1, err)
			continue
		}
		var got TuringError
		switch kind {
		case "gate":
			g, err := gateFromSExpr(cs.findChild("gate"))
			if err != nil {
				t.Errorf("case %d: %v", i+1, err)
				continue
			}
			got = ValidateCanonicalGate(g)
		case "wire":
			w, err := wireFromSExpr(cs.findChild("wire"))
			if err != nil {
				t.Errorf("case %d: %v", i+1, err)
				continue
			}
			got = ValidateCanonicalWire(w)
		case "circuit":
			c, err := circuitFromSExpr(cs.findChild("circuit"))
			if err != nil {
				t.Errorf("case %d: %v", i+1, err)
				continue
			}
			got = ValidateCanonicalCircuit(c)
		case "manifest":
			m, err := manifestFromSExpr(cs.findChild("manifest"))
			if err != nil {
				t.Errorf("case %d: %v", i+1, err)
				continue
			}
			got = ValidateCanonicalManifest(m)
		case "trace":
			tr, err := traceFromSExpr(cs.findChild("trace"))
			if err != nil {
				t.Errorf("case %d: %v", i+1, err)
				continue
			}
			got = ValidateCanonicalTrace(tr)
		default:
			t.Errorf("case %d: unknown kind %q", i+1, kind)
			continue
		}
		if int(got) != expect {
			t.Errorf("case %d (%s): got code %d, want %d", i+1, kind, int(got), expect)
		}
	}
}

// TestCanonicalDirect covers canonical rules that the S-expression
// corpus cannot express (it uses type names, not raw codes), and
// records that the two reconciled rules are grounded in the existing
// Go validators, not invented.
func TestCanonicalDirect(t *testing.T) {
	if got := ValidateCanonicalWire(&WireDeclaration{WireID: 1, Type: 99, BitWidth: 1}); got != ErrInvalidGate {
		t.Errorf("wire type 99: got %d, want %d (ErrInvalidGate)", int(got), int(ErrInvalidGate))
	}
	if got := ValidateCanonicalGate(&QuipperGate{GateID: 1, Type: 99, TargetQubits: []uint32{0}, TargetCount: 1}); got != ErrInvalidGate {
		t.Errorf("gate type 99: got %d, want %d (ErrInvalidGate)", int(got), int(ErrInvalidGate))
	}
	if got := ValidateCanonicalGate(&QuipperGate{GateID: 1, Type: GateTypeCNOT, ControlCount: 1, TargetQubits: []uint32{0}, TargetCount: 1}); got != ErrGateCountMismatch {
		t.Errorf("control count mismatch: got %d, want %d (ErrGateCountMismatch)", int(got), int(ErrGateCountMismatch))
	}
	// The historical Go validators already reject both reconciled
	// cases; the canonical contract adopts their rules.
	if err := (&WireDeclaration{WireID: 0, Type: WireTypeQubit, BitWidth: 1}).Validate(); err == nil {
		t.Error("historical WireDeclaration.Validate should reject wire id 0")
	}
	if err := (&QuipperGate{GateID: 1, Type: GateTypeCNOT, ControlQubits: []uint32{0}, TargetQubits: []uint32{1}, ControlCount: 1, TargetCount: 1, HasParameter: true, Parameter: 0.5}).Validate(); err == nil {
		t.Error("historical QuipperGate.Validate should reject a parameterized CNOT")
	}
}
