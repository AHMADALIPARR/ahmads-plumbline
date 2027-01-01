// SPDX-License-Identifier: MPL-2.0
// Derived from SNAPKITTYWEST/BOBS-Many-Voxel-Worlds guppy/ at 1650b49.
// Bounded symbolic frontend: no Python, simulation or execution authority.
package main

import (
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"os"
	"strconv"
	"strings"
)

const mqsMaxQ = 256
const mqsMaxOps = 4096
const mqsMaxInput = 64 * 1024

type mqsOp struct {
	Type   string         `json:"type"`
	Name   string         `json:"name,omitempty"`
	Qubits []uint32       `json:"qubits,omitempty"`
	Params *[]json.Number `json:"params,omitempty"`
	Qubit  *uint32        `json:"qubit,omitempty"`
	Cbit   *uint32        `json:"cbit,omitempty"`
}
type mqsResources struct {
	GateCount uint32 `json:"gate_count"`
	Depth     uint32 `json:"depth"`
	TCount    uint32 `json:"t_count"`
	Width     uint32 `json:"width"`
}
type mqsMeta struct {
	SourceLang     string   `json:"source_lang"`
	Version        string   `json:"version"`
	Unsupported    []string `json:"unsupported"`
	SimulationNote string   `json:"simulation_note"`
}
type mqsQIR struct {
	Version    string       `json:"version"`
	SourceLang string       `json:"source_lang"`
	Qubits     uint32       `json:"qubits"`
	Cbits      uint32       `json:"cbits"`
	Ops        []mqsOp      `json:"ops"`
	Metadata   mqsMeta      `json:"metadata"`
	Resources  mqsResources `json:"resources"`
}
type mqsResult struct {
	QIR       mqsQIR `json:"qir"`
	Authority string `json:"authority"`
	// A separate restricted pre-measurement projection; never a measurement result.
	PUEIRPrefix   string `json:"pueir_prefix,omitempty"`
	GateJobDigest string `json:"gate_job_digest,omitempty"`
	GateJobFrame  []byte `json:"gate_job_frame,omitempty"`
	GateJobStatus string `json:"gate_job_status"`
}
type mqsRef struct {
	generation uint32
	live       bool
}
type mqsGate struct {
	name, pueir     string
	code            uint16
	arity, controls int
}

var mqsGates = map[string]mqsGate{
	"h": {"H", "h", GateTypeHadamard, 1, 0}, "x": {"X", "x", GateTypePauliX, 1, 0},
	"y": {"Y", "y", GateTypePauliY, 1, 0}, "z": {"Z", "z", GateTypePauliZ, 1, 0},
	"s": {"S", "s", GateTypeS, 1, 0}, "sdg": {"Sdg", "", 0, 1, 0},
	"t": {"T", "t", GateTypeT, 1, 0}, "tdg": {"Tdg", "tdg", GateTypeTDagger, 1, 0},
	"cx": {"CX", "cnot", GateTypeCNOT, 2, 1}, "cz": {"CZ", "cz", GateTypeCZ, 2, 1},
	"swap": {"SWAP", "swap", GateTypeSWAP, 2, 0}, "ccx": {"CCX", "toffoli", GateTypeToffoli, 3, 2},
}

func mqsUint(e *SExpr) (uint32, error) {
	if e == nil || e.IsList {
		return 0, fmt.Errorf("expected integer")
	}
	n, err := strconv.ParseUint(e.Atom, 10, 32)
	if err != nil || strconv.FormatUint(n, 10) != e.Atom {
		return 0, fmt.Errorf("noncanonical integer")
	}
	return uint32(n), nil
}
func mqsHead(e *SExpr, name string) bool {
	return e != nil && e.IsList && len(e.Children) > 0 && !e.Children[0].IsList && e.Children[0].Atom == name
}
func mqsParse(s string) (*SExpr, error) {
	if len(s) > mqsMaxInput {
		return nil, fmt.Errorf("input bound")
	}
	depth := 0
	for _, c := range s {
		if c == '(' {
			depth++
			if depth > 8 {
				return nil, fmt.Errorf("nesting bound")
			}
		}
		if c == ')' {
			depth--
			if depth < 0 {
				return nil, fmt.Errorf("unbalanced")
			}
		}
	}
	if depth != 0 {
		return nil, fmt.Errorf("unbalanced")
	}
	return ParseSExpr(s)
}
func mqsRefs(args []*SExpr, refs []mqsRef) ([]uint32, error) {
	qs := make([]uint32, 0, len(args))
	seen := map[uint32]bool{}
	for _, a := range args {
		if !a.IsList || len(a.Children) != 2 {
			return nil, fmt.Errorf("expected (qubit generation)")
		}
		q, e := mqsUint(a.Children[0])
		if e != nil || q >= uint32(len(refs)) {
			return nil, fmt.Errorf("qubit range")
		}
		g, e := mqsUint(a.Children[1])
		if e != nil || !refs[q].live || g != refs[q].generation || seen[q] {
			return nil, fmt.Errorf("stale, dead or duplicated linear reference")
		}
		seen[q] = true
		qs = append(qs, q)
	}
	return qs, nil
}
func mqsLower(s string) (mqsResult, error) {
	out := mqsResult{Authority: "UNADMITTED", GateJobStatus: "UNSUPPORTED"}
	root, e := mqsParse(s)
	if e != nil {
		return out, e
	}
	if !mqsHead(root, "guppy") || len(root.Children) != 3 || !mqsHead(root.Children[1], "qubits") || len(root.Children[1].Children) != 2 || !mqsHead(root.Children[2], "ops") {
		return out, fmt.Errorf("expected (guppy (qubits N) (ops ...))")
	}
	initial, e := mqsUint(root.Children[1].Children[1])
	if e != nil || initial == 0 || initial > mqsMaxQ {
		return out, fmt.Errorf("qubit bound")
	}
	ops := root.Children[2].Children[1:]
	if len(ops) > mqsMaxOps {
		return out, fmt.Errorf("operation bound")
	}
	refs := make([]mqsRef, initial)
	for i := range refs {
		refs[i].live = true
	}
	levels := make([]uint32, initial)
	qir := &out.QIR
	qir.Version = "0.1.0"
	qir.SourceLang = "guppy"
	qir.Ops = []mqsOp{}
	qir.Metadata = mqsMeta{"guppy", "0.1.0", []string{"HUGR graph structure (flattened to sequential ops)", "inductive type recursion (not representable in QIR v0.1)"}, "Symbolic resource-checked port of the historical Guppy simulation; no physical QPU execution."}
	prefix := []string{}
	c := &QuipperCircuit{CircuitID: 1, QubitCount: initial}
	prefixOK, frameOK, measured := true, true, false
	for i, op := range ops {
		if !op.IsList || len(op.Children) == 0 || op.Children[0].IsList {
			return out, fmt.Errorf("operation %d malformed", i)
		}
		name, args := op.Children[0].Atom, op.Children[1:]
		if name == "init" {
			if len(args) != 0 || len(refs) >= mqsMaxQ {
				return out, fmt.Errorf("init arity or bound")
			}
			q := uint32(len(refs))
			refs = append(refs, mqsRef{0, true})
			levels = append(levels, 0)
			qir.Ops = append(qir.Ops, mqsOp{Type: "reset", Qubit: &q})
			prefixOK = false
			frameOK = false
			continue
		}
		qs, e := mqsRefs(args, refs)
		if e != nil {
			return out, fmt.Errorf("op %d: %w", i, e)
		}
		advanceDepth := func() {
			var level uint32
			for _, q := range qs {
				if levels[q] > level {
					level = levels[q]
				}
			}
			level++
			for _, q := range qs {
				levels[q] = level
			}
			if level > qir.Resources.Depth {
				qir.Resources.Depth = level
			}
		}
		switch name {
		case "measure":
			if len(qs) != 1 {
				return out, fmt.Errorf("measure arity")
			}
			q, b := qs[0], qir.Cbits
			refs[q].live = false
			qir.Cbits++
			measured = true
			advanceDepth()
			qir.Ops = append(qir.Ops, mqsOp{Type: "measure", Qubit: &q, Cbit: &b})
		case "reset":
			if len(qs) != 1 {
				return out, fmt.Errorf("reset arity")
			}
			q := qs[0]
			refs[q].generation++
			qir.Ops = append(qir.Ops, mqsOp{Type: "reset", Qubit: &q})
			prefixOK = false
			frameOK = false
		case "barrier":
			if len(qs) == 0 {
				return out, fmt.Errorf("empty barrier")
			}
			qir.Ops = append(qir.Ops, mqsOp{Type: "barrier", Qubits: qs})
			prefixOK = false
			frameOK = false
		default:
			spec, ok := mqsGates[name]
			if !ok {
				return out, fmt.Errorf("unsupported symbolic operation %s (arbitrary rotations not exact here)", name)
			}
			if len(qs) != spec.arity {
				return out, fmt.Errorf("gate arity")
			}
			for _, q := range qs {
				refs[q].generation++
			}
			params := []json.Number{}
			qir.Ops = append(qir.Ops, mqsOp{Type: "gate", Name: spec.name, Qubits: qs, Params: &params})
			qir.Resources.GateCount++
			advanceDepth()
			switch name {
			case "t", "tdg":
				qir.Resources.TCount++
			case "ccx":
				qir.Resources.TCount += 7
				qir.Metadata.Unsupported = append(qir.Metadata.Unsupported, "CCX T-count approximation: 7T without decomposition")
			}
			if measured {
				prefixOK = false
				frameOK = false
			}
			if spec.pueir == "" {
				prefixOK = false
			} else {
				row := "(" + spec.pueir
				for _, q := range qs {
					row += fmt.Sprintf(" %d", q)
				}
				prefix = append(prefix, row+")")
			}
			if name == "sdg" {
				frameOK = false
				continue
			}
			g := NewQuipperGate(uint32(len(c.Gates)+1), spec.code, qs[spec.controls:])
			for _, q := range qs[:spec.controls] {
				if e := g.AddControl(q); e != nil {
					return out, e
				}
			}
			c.Gates = append(c.Gates, *g)
		}
	}
	for _, r := range refs {
		if r.live {
			return out, fmt.Errorf("linear resource leak")
		}
	}
	qir.Qubits = uint32(len(refs))
	qir.Resources.Width = qir.Qubits
	if prefixOK && len(prefix) > 0 {
		out.PUEIRPrefix = fmt.Sprintf("(circuit (name mqs-guppy) (qubits %d) (gates %s))", initial, strings.Join(prefix, " "))
	}
	if frameOK && len(c.Gates) > 0 {
		c.GateCount = uint32(len(c.Gates))
		touches := make([]uint32, initial)
		for i := range c.Gates {
			g := &c.Gates[i]
			for _, q := range append(append([]uint32{}, g.ControlQubits...), g.TargetQubits...) {
				touches[q]++
				if touches[q] > c.Depth {
					c.Depth = touches[q]
				}
			}
		}
		for q := uint32(0); q < initial; q++ {
			c.Wires = append(c.Wires, *NewQubit(q+1, q))
		}
		c.WireCount = uint32(len(c.Wires))
		if er := ValidateCanonicalCircuit(c); er != ErrNone {
			return out, fmt.Errorf("canonical circuit: %v", er)
		}
		m, er := ProjectGateJobs(c, 1, 1)
		if er == nil {
			frame, digest, er := EncodeGateJobFrame(c, m)
			if er != nil {
				return out, er
			}
			if _, _, er = DecodeGateJobFrame(frame, digest); er != nil {
				return out, er
			}
			out.GateJobDigest = hex.EncodeToString(digest[:])
			out.GateJobFrame = frame
			out.GateJobStatus = "PREFIX_BOUND_UNADMITTED"
		}
	}
	return out, nil
}
func runMQSGuppy(args []string) error {
	if len(args) != 1 && !(len(args) == 2 && args[1] == "--prefix") {
		return fmt.Errorf("usage: --mqs-guppy INPUT.sexp [--prefix]")
	}
	f, e := os.Open(args[0])
	if e != nil {
		return e
	}
	defer f.Close()
	b, e := io.ReadAll(io.LimitReader(f, mqsMaxInput+1))
	if e != nil {
		return e
	}
	result, e := mqsLower(string(b))
	if e != nil {
		return e
	}
	if len(args) == 2 {
		if result.PUEIRPrefix == "" {
			return fmt.Errorf("no unitary prefix")
		}
		_, e := fmt.Fprintln(os.Stdout, result.PUEIRPrefix)
		return e
	}
	enc := json.NewEncoder(os.Stdout)
	enc.SetIndent("", "  ")
	return enc.Encode(result)
}
