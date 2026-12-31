// S-expression helpers for the cross-language tests (PUEIR-002).
// Go standard library only. Minimal parser/printer for the canonical
// forms shared with the Haskell driver, plus the record builders
// used to turn a parsed (circuit ...) form into Go records and back.
package main

import (
	"fmt"
	"strconv"
	"strings"
)

// SExpr is one parsed S-expression form.
type SExpr struct {
	Atom     string
	IsList   bool
	Children []*SExpr
}

func (e *SExpr) String() string {
	if !e.IsList {
		return e.Atom
	}
	parts := make([]string, 0, len(e.Children))
	for _, c := range e.Children {
		parts = append(parts, c.String())
	}
	return "(" + strings.Join(parts, " ") + ")"
}

// ParseSExpr parses one S-expression from the input string.
func ParseSExpr(s string) (*SExpr, error) {
	tokens := []string{}
	var cur strings.Builder
	flush := func() {
		if cur.Len() > 0 {
			tokens = append(tokens, cur.String())
			cur.Reset()
		}
	}
	for _, r := range s {
		switch {
		case r == '(' || r == ')':
			flush()
			tokens = append(tokens, string(r))
		case r == ' ' || r == '\t' || r == '\n' || r == '\r':
			flush()
		default:
			cur.WriteRune(r)
		}
	}
	flush()
	pos := 0
	e, err := parseTokens(tokens, &pos)
	if err != nil {
		return nil, err
	}
	if pos != len(tokens) {
		return nil, fmt.Errorf("trailing tokens after S-expression")
	}
	return e, nil
}

func parseTokens(tokens []string, pos *int) (*SExpr, error) {
	if *pos >= len(tokens) {
		return nil, fmt.Errorf("unexpected end of input")
	}
	tok := tokens[*pos]
	*pos++
	if tok == "(" {
		node := &SExpr{IsList: true}
		for *pos < len(tokens) && tokens[*pos] != ")" {
			child, err := parseTokens(tokens, pos)
			if err != nil {
				return nil, err
			}
			node.Children = append(node.Children, child)
		}
		if *pos >= len(tokens) {
			return nil, fmt.Errorf("unclosed list")
		}
		*pos++ // consume ')'
		return node, nil
	}
	if tok == ")" {
		return nil, fmt.Errorf("unexpected ')'")
	}
	return &SExpr{Atom: tok}, nil
}

// field returns the values after the head atom of the first sublist
// whose head is key, or nil.
func (e *SExpr) field(key string) []*SExpr {
	if !e.IsList {
		return nil
	}
	for _, c := range e.Children {
		if c.IsList && len(c.Children) > 0 && !c.Children[0].IsList && c.Children[0].Atom == key {
			return c.Children[1:]
		}
	}
	return nil
}

// findChild returns the first sublist whose head atom is key.
func (e *SExpr) findChild(key string) *SExpr {
	if !e.IsList {
		return nil
	}
	for _, c := range e.Children {
		if c.IsList && len(c.Children) > 0 && !c.Children[0].IsList && c.Children[0].Atom == key {
			return c
		}
	}
	return nil
}

func atomUint(s string) (uint32, error) {
	n, err := strconv.ParseUint(s, 10, 32)
	if err != nil {
		return 0, err
	}
	return uint32(n), nil
}

func atomFloat(s string) (float64, error) {
	return strconv.ParseFloat(s, 64)
}

// gateTypeName maps a gate type code to the canonical Haskell name.
// Codes 20 (TDagger) and 21 (ControlledPhase) are the PUEIR-005
// local extensions (see gates_ext.go).
func gateTypeName(t uint16) string {
	names := []string{"Hadamard", "PauliX", "PauliY", "PauliZ", "S", "T",
		"SGate", "TGate", "Rx", "Ry", "Rz", "CNOT", "CZ", "SWAP",
		"Toffoli", "Measure", "ControlledU", "ControlledRz", "QFT", "QFTInverse",
		"TDagger", "ControlledPhase"}
	if int(t) < 0 || int(t) >= len(names) {
		return "Unknown"
	}
	return names[t]
}

// parseGateTypeName maps a canonical name to a gate type code.
func parseGateTypeName(s string) (uint16, error) {
	names := []string{"Hadamard", "PauliX", "PauliY", "PauliZ", "S", "T",
		"SGate", "TGate", "Rx", "Ry", "Rz", "CNOT", "CZ", "SWAP",
		"Toffoli", "Measure", "ControlledU", "ControlledRz", "QFT", "QFTInverse",
		"TDagger", "ControlledPhase"}
	for i, n := range names {
		if n == s {
			return uint16(i), nil
		}
	}
	return 0, fmt.Errorf("unknown gate type %q", s)
}

func wireTypeName(t uint16) string {
	switch t {
	case WireTypeQubit:
		return "Qubit"
	case WireTypeClassical:
		return "Classical"
	case WireTypeMixed:
		return "Mixed"
	}
	return "Unknown"
}

func parseWireTypeName(s string) (uint16, error) {
	switch s {
	case "Qubit":
		return WireTypeQubit, nil
	case "Classical":
		return WireTypeClassical, nil
	case "Mixed":
		return WireTypeMixed, nil
	}
	return 0, fmt.Errorf("unknown wire type %q", s)
}

// circuitFromSExpr builds a QuipperCircuit from a parsed
// (circuit ...) form. Gate/wire counts are set from the record lists.
func circuitFromSExpr(e *SExpr) (*QuipperCircuit, error) {
	if e == nil || !e.IsList || len(e.Children) == 0 || e.Children[0].Atom != "circuit" {
		return nil, fmt.Errorf("not a circuit form")
	}
	c := &QuipperCircuit{}
	idF := e.field("id")
	if len(idF) != 1 {
		return nil, fmt.Errorf("circuit: missing id")
	}
	id, err := atomUint(idF[0].Atom)
	if err != nil {
		return nil, err
	}
	c.CircuitID = id
	gatesF := e.field("gates")
	for _, gf := range gatesF {
		g, err := gateFromSExpr(gf)
		if err != nil {
			return nil, err
		}
		c.Gates = append(c.Gates, *g)
	}
	wiresF := e.field("wires")
	for _, wf := range wiresF {
		w, err := wireFromSExpr(wf)
		if err != nil {
			return nil, err
		}
		c.Wires = append(c.Wires, *w)
	}
	c.GateCount = uint32(len(c.Gates))
	c.WireCount = uint32(len(c.Wires))
	// Depth: max per-qubit touch count (same algorithm as the
	// Haskell circuitDepth).
	touches := map[uint32]int{}
	for _, g := range c.Gates {
		for _, q := range append(append([]uint32{}, g.ControlQubits...), g.TargetQubits...) {
			touches[q]++
		}
	}
	maxTouch := 0
	for _, n := range touches {
		if n > maxTouch {
			maxTouch = n
		}
	}
	c.Depth = uint32(maxTouch)
	for _, w := range c.Wires {
		if w.BitWidth == 1 {
			c.QubitCount++
		} else {
			c.ClassicalBitCount++
		}
	}
	return c, nil
}

func gateFromSExpr(e *SExpr) (*QuipperGate, error) {
	if e == nil || !e.IsList || len(e.Children) == 0 || e.Children[0].Atom != "gate" {
		return nil, fmt.Errorf("not a gate form")
	}
	g := &QuipperGate{}
	// Initialize to empty (non-nil) slices: the binary decoder
	// produces empty slices for absent lists, and DeepEqual
	// distinguishes nil from empty.
	g.ControlQubits = []uint32{}
	g.TargetQubits = []uint32{}
	idF := e.field("id")
	if len(idF) != 1 {
		return nil, fmt.Errorf("gate: missing id")
	}
	id, err := atomUint(idF[0].Atom)
	if err != nil {
		return nil, err
	}
	g.GateID = id
	typeF := e.field("type")
	if len(typeF) != 1 {
		return nil, fmt.Errorf("gate: missing type")
	}
	gt, err := parseGateTypeName(typeF[0].Atom)
	if err != nil {
		return nil, err
	}
	g.Type = gt
	for _, a := range e.field("controls") {
		n, err := atomUint(a.Atom)
		if err != nil {
			return nil, err
		}
		g.ControlQubits = append(g.ControlQubits, n)
	}
	for _, a := range e.field("targets") {
		n, err := atomUint(a.Atom)
		if err != nil {
			return nil, err
		}
		g.TargetQubits = append(g.TargetQubits, n)
	}
	g.ControlCount = uint16(len(g.ControlQubits))
	g.TargetCount = uint16(len(g.TargetQubits))
	paramF := e.field("parameter")
	if len(paramF) != 1 {
		return nil, fmt.Errorf("gate: missing parameter")
	}
	if paramF[0].Atom != "none" {
		p, err := atomFloat(paramF[0].Atom)
		if err != nil {
			return nil, err
		}
		g.Parameter = p
		g.HasParameter = true
	}
	return g, nil
}

func wireFromSExpr(e *SExpr) (*WireDeclaration, error) {
	if e == nil || !e.IsList || len(e.Children) == 0 || e.Children[0].Atom != "wire" {
		return nil, fmt.Errorf("not a wire form")
	}
	w := &WireDeclaration{}
	idF := e.field("id")
	if len(idF) != 1 {
		return nil, fmt.Errorf("wire: missing id")
	}
	id, err := atomUint(idF[0].Atom)
	if err != nil {
		return nil, err
	}
	w.WireID = id
	typeF := e.field("type")
	if len(typeF) != 1 {
		return nil, fmt.Errorf("wire: missing type")
	}
	wt, err := parseWireTypeName(typeF[0].Atom)
	if err != nil {
		return nil, err
	}
	w.Type = wt
	bwF := e.field("bitwidth")
	if len(bwF) != 1 {
		return nil, fmt.Errorf("wire: missing bitwidth")
	}
	bw, err := atomUint(bwF[0].Atom)
	if err != nil {
		return nil, err
	}
	w.BitWidth = uint16(bw)
	inF := e.field("input")
	if len(inF) != 1 {
		return nil, fmt.Errorf("wire: missing input")
	}
	w.IsInput = inF[0].Atom == "true"
	outF := e.field("output")
	if len(outF) != 1 {
		return nil, fmt.Errorf("wire: missing output")
	}
	w.IsOutput = outF[0].Atom == "true"
	return w, nil
}

// circuitToSExpr prints a circuit in the canonical form.
func circuitToSExpr(c *QuipperCircuit) *SExpr {
	root := &SExpr{IsList: true, Children: []*SExpr{{Atom: "circuit"}}}
	idF := &SExpr{IsList: true, Children: []*SExpr{{Atom: "id"}, {Atom: strconv.FormatUint(uint64(c.CircuitID), 10)}}}
	root.Children = append(root.Children, idF)
	gatesF := &SExpr{IsList: true, Children: []*SExpr{{Atom: "gates"}}}
	for _, g := range c.Gates {
		gatesF.Children = append(gatesF.Children, gateToSExpr(&g))
	}
	root.Children = append(root.Children, gatesF)
	wiresF := &SExpr{IsList: true, Children: []*SExpr{{Atom: "wires"}}}
	for _, w := range c.Wires {
		wiresF.Children = append(wiresF.Children, wireToSExpr(&w))
	}
	root.Children = append(root.Children, wiresF)
	return root
}

func gateToSExpr(g *QuipperGate) *SExpr {
	ctrls := &SExpr{IsList: true, Children: []*SExpr{{Atom: "controls"}}}
	for _, q := range g.ControlQubits {
		ctrls.Children = append(ctrls.Children, &SExpr{Atom: strconv.FormatUint(uint64(q), 10)})
	}
	tgts := &SExpr{IsList: true, Children: []*SExpr{{Atom: "targets"}}}
	for _, q := range g.TargetQubits {
		tgts.Children = append(tgts.Children, &SExpr{Atom: strconv.FormatUint(uint64(q), 10)})
	}
	param := "none"
	if g.HasParameter {
		param = strconv.FormatFloat(g.Parameter, 'g', -1, 64)
	}
	return &SExpr{IsList: true, Children: []*SExpr{
		{Atom: "gate"},
		{IsList: true, Children: []*SExpr{{Atom: "id"}, {Atom: strconv.FormatUint(uint64(g.GateID), 10)}}},
		{IsList: true, Children: []*SExpr{{Atom: "type"}, {Atom: gateTypeName(g.Type)}}},
		ctrls, tgts,
		{IsList: true, Children: []*SExpr{{Atom: "parameter"}, {Atom: param}}},
	}}
}

func wireToSExpr(w *WireDeclaration) *SExpr {
	boolStr := func(b bool) string {
		if b {
			return "true"
		}
		return "false"
	}
	return &SExpr{IsList: true, Children: []*SExpr{
		{Atom: "wire"},
		{IsList: true, Children: []*SExpr{{Atom: "id"}, {Atom: strconv.FormatUint(uint64(w.WireID), 10)}}},
		{IsList: true, Children: []*SExpr{{Atom: "type"}, {Atom: wireTypeName(w.Type)}}},
		{IsList: true, Children: []*SExpr{{Atom: "bitwidth"}, {Atom: strconv.FormatUint(uint64(w.BitWidth), 10)}}},
		{IsList: true, Children: []*SExpr{{Atom: "input"}, {Atom: boolStr(w.IsInput)}}},
		{IsList: true, Children: []*SExpr{{Atom: "output"}, {Atom: boolStr(w.IsOutput)}}},
	}}
}

// decodedCircuitSExpr builds the (decoded-circuit ...) form the
// Haskell crosscheck reads: the circuit, the depth, and the error
// codes in order.
func decodedCircuitSExpr(c *QuipperCircuit) *SExpr {
	codes := &SExpr{IsList: true, Children: []*SExpr{{Atom: "error-codes"}}}
	names := []string{"none", "invalid-magic", "unsupported-version",
		"checksum-mismatch", "gate-count-mismatch", "wire-count-mismatch",
		"empty-circuit", "invalid-gate", "duplicate-wire", "qubit-count-mismatch"}
	for i, n := range names {
		codes.Children = append(codes.Children, &SExpr{IsList: true, Children: []*SExpr{
			{Atom: n}, {Atom: strconv.Itoa(i)},
		}})
	}
	return &SExpr{IsList: true, Children: []*SExpr{
		{Atom: "decoded-circuit"},
		circuitToSExpr(c),
		{IsList: true, Children: []*SExpr{{Atom: "depth"}, {Atom: strconv.FormatUint(uint64(c.Depth), 10)}}},
		codes,
	}}
}
