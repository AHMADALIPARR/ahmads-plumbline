// SPDX-License-Identifier: MPL-2.0
// Bounded legacy Quipper/Yao shared QIR adapter into the original Go Turing/JCL
// gate namespace. No Python, Julia, Quipper libraries or QPU execution.
package main

import (
	"encoding/json"
	"fmt"
	"io"
	"os"
	"strings"
)

type mqsLegacyResult struct {
	Result            mqsResult    `json:"result"`
	OriginalResources mqsResources `json:"original_resources"`
	InitialZeroResets uint32       `json:"initial_zero_resets"`
}

func mqsLegacyQIR(q mqsQIR) (mqsLegacyResult, error) {
	var out mqsLegacyResult
	if q.Version != "0.1.0" || !(q.SourceLang == "quipper" || q.SourceLang == "yao" || q.SourceLang == "guppy") || q.Metadata.SourceLang != q.SourceLang || q.Metadata.Version != q.Version || len(q.Metadata.Unsupported) == 0 {
		return out, fmt.Errorf("legacy QIR provenance")
	}
	if q.Qubits == 0 || q.Qubits > mqsMaxQ || q.Cbits > mqsMaxQ || len(q.Ops) > mqsMaxOps {
		return out, fmt.Errorf("legacy QIR bounds")
	}
	gen := make([]uint32, q.Qubits)
	live := make([]bool, q.Qubits)
	for i := range live {
		live[i] = true
	}
	initialized := map[uint32]bool{}
	leading := true
	var cb uint32
	var gateRows []string
	for _, op := range q.Ops {
		switch op.Type {
		case "reset":
			if op.Qubit == nil || op.Cbit != nil || op.Name != "" || len(op.Qubits) != 0 || op.Params != nil {
				return out, fmt.Errorf("reset shape")
			}
			n := *op.Qubit
			if !leading || n >= q.Qubits || initialized[n] {
				return out, fmt.Errorf("only distinct initial zero resets may be projected")
			}
			initialized[n] = true
			out.InitialZeroResets++
		case "measure":
			leading = false
			if op.Qubit == nil || op.Cbit == nil || op.Name != "" || len(op.Qubits) != 0 || op.Params != nil || *op.Cbit != cb {
				return out, fmt.Errorf("measurement shape or noncanonical classical ordering")
			}
			n := *op.Qubit
			if n >= q.Qubits || !live[n] {
				return out, fmt.Errorf("measurement lifetime")
			}
			gateRows = append(gateRows, fmt.Sprintf("(measure (%d %d))", n, gen[n]))
			cb++
			live[n] = false
		case "gate":
			leading = false
			if cb != 0 || op.Qubit != nil || op.Cbit != nil || op.Params == nil || len(*op.Params) != 0 {
				return out, fmt.Errorf("only nonparameterized gates before terminal measurement")
			}
			name := strings.ToLower(op.Name)
			if name == "cnot" {
				name = "cx"
			}
			if name == "toffoli" {
				name = "ccx"
			}
			spec, ok := mqsGates[name]
			if !ok || len(op.Qubits) != spec.arity {
				return out, fmt.Errorf("unsupported legacy gate")
			}
			seen := map[uint32]bool{}
			row := "(" + name
			for _, n := range op.Qubits {
				if n >= q.Qubits || !live[n] || seen[n] {
					return out, fmt.Errorf("legacy wire reference")
				}
				seen[n] = true
				row += fmt.Sprintf(" (%d %d)", n, gen[n])
				gen[n]++
			}
			gateRows = append(gateRows, row+")")
		default:
			return out, fmt.Errorf("legacy operation not admitted")
		}
	}
	if cb != q.Cbits {
		return out, fmt.Errorf("classical count mismatch")
	}
	r, e := mqsLower(fmt.Sprintf("(guppy (qubits %d) (ops %s))", q.Qubits, strings.Join(gateRows, " ")))
	if e != nil {
		return out, e
	}
	if r.QIR.Resources.GateCount != q.Resources.GateCount || r.QIR.Resources.Width != q.Resources.Width {
		return out, fmt.Errorf("legacy resource mismatch")
	}
	// Historical depth conventions differ (original Haskell counts only gates,
	// Guppy includes measurements). Preserve original metadata and resource record.
	out.OriginalResources = q.Resources
	r.QIR.Ops = q.Ops
	r.QIR.SourceLang = q.SourceLang
	r.QIR.Metadata = q.Metadata
	r.QIR.Metadata.SimulationNote = "Structurally checked legacy QIR; unitary prefix only; no QPU execution."
	out.Result = r
	return out, nil
}
func runMQSQuipper(args []string) error {
	if len(args) != 1 {
		return fmt.Errorf("usage: --mqs-qir INPUT.json")
	}
	f, e := os.Open(args[0])
	if e != nil {
		return e
	}
	defer f.Close()
	data, e := io.ReadAll(io.LimitReader(f, mqsMaxInput+1))
	if e != nil {
		return e
	}
	if len(data) > mqsMaxInput {
		return fmt.Errorf("legacy JSON bound")
	}
	if e = mqsUniqueJSON(string(data)); e != nil {
		return e
	}
	d := json.NewDecoder(strings.NewReader(string(data)))
	d.DisallowUnknownFields()
	var q mqsQIR
	if e = d.Decode(&q); e != nil {
		return e
	}
	var trailing interface{}
	if e = d.Decode(&trailing); e != io.EOF {
		return fmt.Errorf("trailing JSON")
	}
	out, e := mqsLegacyQIR(q)
	if e != nil {
		return e
	}
	enc := json.NewEncoder(os.Stdout)
	enc.SetIndent("", "  ")
	return enc.Encode(out)
}

// No object member can shadow another one. The input limit is checked first.
func mqsUniqueJSON(data string) error {
	d := json.NewDecoder(strings.NewReader(data))
	var walk func(int) error
	walk = func(depth int) error {
		if depth > 12 {
			return fmt.Errorf("legacy JSON nesting bound")
		}
		token, e := d.Token()
		if e != nil {
			return e
		}
		switch token {
		case json.Delim('{'):
			seen := map[string]bool{}
			for d.More() {
				k, e := d.Token()
				if e != nil {
					return e
				}
				s, ok := k.(string)
				if !ok || seen[s] {
					return fmt.Errorf("duplicate or invalid JSON key")
				}
				seen[s] = true
				if e = walk(depth + 1); e != nil {
					return e
				}
			}
			z, e := d.Token()
			if e != nil || z != json.Delim('}') {
				return fmt.Errorf("object close")
			}
		case json.Delim('['):
			for d.More() {
				if e = walk(depth + 1); e != nil {
					return e
				}
			}
			z, e := d.Token()
			if e != nil || z != json.Delim(']') {
				return fmt.Errorf("array close")
			}
		}
		return nil
	}
	if e := walk(0); e != nil {
		return e
	}
	if _, e := d.Token(); e != io.EOF {
		return fmt.Errorf("trailing JSON")
	}
	return nil
}
