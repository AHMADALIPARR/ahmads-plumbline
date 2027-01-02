// SPDX-License-Identifier: MPL-2.0
// Port of semantics.py, SNAPKITTYWEST/bio-semantics c1e104ac48982641207cb684c5c9cac832fdf852.
// Original authors Ahmad Ali Parr and Jessica L. Williams (SNAPKITTYWEST).
// Flat validator compatibility only; no biological inference or clinical use.
package main

import (
	"bufio"
	"bytes"
	"crypto/sha256"
	"encoding/json"
	"fmt"
	"io"
	"math"
	"os"
	"strconv"
	"strings"
	"unicode"
	"unicode/utf8"
)

const maxInput = 8 << 20
const stanIntMax = "2147483647"

var fields = []string{"observation_id", "sample_id", "gene_id", "condition", "timepoint", "replicate", "batch", "cell_type", "count", "missing_reason", "exposure", "normalized_expression", "normalization", "measurement_quality"}

// Preserve Python's whitespace identifier semantics, including its four
// additional ASCII information separators. Do not trim stored identifiers.
func id(v any) bool {
	s, ok := v.(string)
	return ok && strings.TrimFunc(s, func(r rune) bool { return unicode.IsSpace(r) || (r >= 0x1c && r <= 0x1f) }) != ""
}
func finite(v any) (float64, bool) {
	s, ok := v.(json.Number)
	if !ok {
		return 0, false
	}
	n, e := strconv.ParseFloat(string(s), 64)
	return n, e == nil && !math.IsNaN(n) && !math.IsInf(n, 0)
}
func required(m map[string]any, ks ...string) bool {
	for _, k := range ks {
		if _, ok := m[k]; !ok {
			return false
		}
	}
	return true
}
func countOK(v any) bool {
	s, ok := v.(string)
	if !ok || s == "" || (len(s) > 1 && s[0] == '0') {
		return false
	}
	for i := range s {
		if s[i] < '0' || s[i] > '9' {
			return false
		}
	}
	return len(s) < len(stanIntMax) || len(s) == len(stanIntMax) && s <= stanIntMax
}

// A duplicate JSON key cannot silently overwrite an observation field.
// This transport guard is stricter than Python's already-decoded dict API.
func parseValue(d *json.Decoder, depth int) (any, error) {
	if depth > 64 {
		return nil, fmt.Errorf("JSON nesting bound")
	}
	t, e := d.Token()
	if e != nil {
		return nil, e
	}
	if delim, ok := t.(json.Delim); ok {
		switch delim {
		case '{':
			m := map[string]any{}
			for d.More() {
				kt, e := d.Token()
				if e != nil {
					return nil, e
				}
				k, ok := kt.(string)
				if !ok {
					return nil, fmt.Errorf("object key")
				}
				if _, exists := m[k]; exists {
					return nil, fmt.Errorf("duplicate JSON key %q", k)
				}
				v, e := parseValue(d, depth+1)
				if e != nil {
					return nil, e
				}
				m[k] = v
			}
			end, e := d.Token()
			if e != nil || end != json.Delim('}') {
				return nil, fmt.Errorf("object end")
			}
			return m, nil
		case '[':
			a := []any{}
			for d.More() {
				v, e := parseValue(d, depth+1)
				if e != nil {
					return nil, e
				}
				a = append(a, v)
			}
			end, e := d.Token()
			if e != nil || end != json.Delim(']') {
				return nil, fmt.Errorf("array end")
			}
			return a, nil
		default:
			return nil, fmt.Errorf("unexpected delimiter")
		}
	}
	return t, nil
}
func parse(raw []byte) (any, error) {
	if len(raw) > maxInput || !utf8.Valid(raw) {
		return nil, fmt.Errorf("input encoding/size")
	}
	d := json.NewDecoder(bytes.NewReader(raw))
	d.UseNumber()
	v, e := parseValue(d, 0)
	if e != nil {
		return nil, e
	}
	if _, e = d.Token(); e != io.EOF {
		return nil, fmt.Errorf("trailing JSON data")
	}
	return v, nil
}
func validateDataset(data any, conditions []string) error {
	if len(conditions) != 2 || !id(conditions[0]) || !id(conditions[1]) || conditions[0] == conditions[1] {
		return fmt.Errorf("config requires two distinct explicit conditions")
	}
	ds, ok := data.(map[string]any)
	if !ok {
		return fmt.Errorf("dataset must be an object")
	}
	if !required(ds, "dataset_id", "synthetic", "observations") {
		return fmt.Errorf("missing dataset fields")
	}
	if !id(ds["dataset_id"]) {
		return fmt.Errorf("invalid dataset_id")
	}
	if _, ok := ds["synthetic"].(bool); !ok {
		return fmt.Errorf("synthetic must be boolean")
	}
	rows, ok := ds["observations"].([]any)
	if !ok {
		return fmt.Errorf("observations must be a list")
	}
	seen := map[string]bool{}
	for i, v := range rows {
		p := fmt.Sprintf("observations[%d]", i)
		bad := func(s string) error { return fmt.Errorf("%s: %s", p, s) }
		r, ok := v.(map[string]any)
		if !ok {
			return bad("expected object")
		}
		if !required(r, fields...) {
			return bad("missing required fields")
		}
		for _, k := range []string{"observation_id", "sample_id", "gene_id"} {
			if !id(r[k]) {
				return bad("invalid " + k)
			}
		}
		identity := r["observation_id"].(string)
		if seen[identity] {
			return bad("duplicate observation_id")
		}
		seen[identity] = true
		if r["condition"] != nil {
			c, ok := r["condition"].(string)
			if !ok || c != conditions[0] && c != conditions[1] {
				return bad("unknown condition")
			}
		}
		for _, k := range []string{"replicate", "batch", "cell_type"} {
			if r[k] != nil && !id(r[k]) {
				return bad(k + " must be null or nonempty string")
			}
		}
		if r["timepoint"] != nil {
			if _, ok := finite(r["timepoint"]); !ok {
				return bad("timepoint must be null or finite number")
			}
		}
		if r["count"] == nil {
			if !id(r["missing_reason"]) {
				return bad("missing count requires reason")
			}
		} else {
			if r["missing_reason"] != nil {
				return bad("present count cannot have missing reason")
			}
			if !countOK(r["count"]) {
				return bad("count must be canonical unsigned decimal within Stan integer range")
			}
		}
		if n, ok := finite(r["exposure"]); !ok || n <= 0 {
			return bad("exposure must be positive and finite")
		}
		for _, k := range []string{"normalized_expression", "measurement_quality"} {
			if r[k] != nil {
				if _, ok := finite(r[k]); !ok {
					return bad(k + " must be null or finite number")
				}
			}
		}
		norm := r["normalization"]
		if r["normalized_expression"] != nil && norm == nil {
			return bad("normalization provenance required")
		}
		if norm != nil {
			m, ok := norm.(map[string]any)
			if !ok || !required(m, "method", "source_ids") {
				return bad("invalid normalization provenance")
			}
			if !id(m["method"]) {
				return bad("missing normalization method")
			}
			sources, ok := m["source_ids"].([]any)
			if !ok || len(sources) == 0 {
				return bad("normalization source_ids required")
			}
			seenSources := map[string]bool{}
			for _, s := range sources {
				if !id(s) {
					return bad("normalization source_ids required")
				}
				k := s.(string)
				if seenSources[k] {
					return bad("duplicate source_ids")
				}
				seenSources[k] = true
			}
		}
	}
	return nil
}

type transition struct {
	next, write byte
	move        int
}

// State 0 even, 1 odd, 2 accept. Columns 0, 1, blank. The read-only
// input cells never change; the only written cell is the trailing blank.
var delta = [2][3]transition{{{0, '0', 1}, {1, '1', 1}, {2, '0', 0}}, {{1, '0', 1}, {0, '1', 1}, {2, '1', 0}}}

type parityResult struct {
	Status             string  `json:"status"`
	State              string  `json:"state"`
	Reason             string  `json:"reason,omitempty"`
	Output             *string `json:"output,omitempty"`
	OutputCell         *int    `json:"output_cell,omitempty"`
	EncodedInputBits   *int    `json:"encoded_input_bits,omitempty"`
	Transitions        int     `json:"transitions"`
	TotalTapeCells     *int    `json:"total_tape_cells,omitempty"`
	AuxiliaryTapeCells *int    `json:"auxiliary_tape_cells,omitempty"`
}

func parity(bits string) parityResult {
	for i := range bits {
		if bits[i] != '0' && bits[i] != '1' {
			return parityResult{Status: "rejected", State: "q_reject", Reason: "invalid input encoding"}
		}
	}
	state, head, steps := byte(0), 0, 0
	var output string
	for state != 2 {
		col := 2
		if head < len(bits) {
			col = int(bits[head] - '0')
		}
		tr := delta[state][col]
		state = tr.next
		steps++
		if col == 2 {
			output = string(tr.write)
		}
		head += tr.move
	}
	n, tape, aux := len(bits), len(bits)+1, 1
	return parityResult{Status: "accepted", State: "q_accept", Output: &output, OutputCell: &head, EncodedInputBits: &n, Transitions: steps, TotalTapeCells: &tape, AuxiliaryTapeCells: &aux}
}
func readBounded(file string) ([]byte, error) {
	f, e := os.Open(file)
	if e != nil {
		return nil, e
	}
	defer f.Close()
	b, e := io.ReadAll(io.LimitReader(f, maxInput+1))
	if e == nil && len(b) > maxInput {
		e = fmt.Errorf("file bound")
	}
	return b, e
}
func batch(r io.Reader, w io.Writer) error {
	scanner := bufio.NewScanner(r)
	scanner.Buffer(make([]byte, 4096), maxInput)
	for n := 0; scanner.Scan(); n++ {
		bits := scanner.Text()
		p := parity(bits)
		if p.Status != "accepted" {
			return fmt.Errorf("row %d: malformed bits", n)
		}
		if _, e := fmt.Fprintf(w, "%d\t%s\t%d\t%d\t%d\n", n, *p.Output, p.Transitions, *p.TotalTapeCells, *p.AuxiliaryTapeCells); e != nil {
			return e
		}
	}
	return scanner.Err()
}
func run(args []string, out io.Writer) error {
	if len(args) == 0 {
		return fmt.Errorf("usage: validate DATASET CONDITION_A CONDITION_B | ptm BITS | ptm-batch")
	}
	switch args[0] {
	case "validate":
		if len(args) != 4 {
			return fmt.Errorf("validate arguments")
		}
		raw, e := readBounded(args[1])
		if e != nil {
			return e
		}
		v, e := parse(raw)
		if e != nil {
			return e
		}
		if e = validateDataset(v, args[2:]); e != nil {
			return e
		}
		ds := v.(map[string]any)
		_, e = fmt.Fprintf(out, "VALIDATED_FLAT_UNADMITTED\t%x\t%d\t%t\n", sha256.Sum256(raw), len(ds["observations"].([]any)), ds["synthetic"])
		return e
	case "ptm":
		if len(args) != 2 {
			return fmt.Errorf("ptm arguments")
		}
		p := parity(args[1])
		if e := json.NewEncoder(out).Encode(p); e != nil {
			return e
		}
		if p.Status != "accepted" {
			return fmt.Errorf("invalid input encoding")
		}
		return nil
	case "ptm-batch":
		if len(args) != 1 {
			return fmt.Errorf("batch arguments")
		}
		return batch(os.Stdin, out)
	default:
		return fmt.Errorf("unknown command")
	}
}
func main() {
	if e := run(os.Args[1:], os.Stdout); e != nil {
		fmt.Fprintln(os.Stderr, e)
		os.Exit(1)
	}
}
