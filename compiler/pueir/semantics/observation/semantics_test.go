// SPDX-License-Identifier: MPL-2.0
package main

import (
	"bytes"
	"encoding/json"
	"strings"
	"testing"
)

const fixture = `{"dataset_id":"synthetic-validator-fixture","synthetic":true,"observations":[{"observation_id":"fixture-o1","sample_id":"fixture-s1","gene_id":"fixture-g1","condition":"control","timepoint":null,"replicate":null,"batch":null,"cell_type":null,"count":"0","missing_reason":null,"exposure":1.0,"normalized_expression":null,"normalization":null,"measurement_quality":null}]}`

var conditions = []string{"control", "comparison"}

func fresh(t *testing.T) (map[string]any, map[string]any) {
	t.Helper()
	v, e := parse([]byte(fixture))
	if e != nil {
		t.Fatal(e)
	}
	d := v.(map[string]any)
	return d, d["observations"].([]any)[0].(map[string]any)
}
func bad(t *testing.T, k string, v any) {
	t.Helper()
	d, r := fresh(t)
	r[k] = v
	if validateDataset(d, conditions) == nil {
		t.Fatalf("accepted %s=%v", k, v)
	}
}
func TestZeroMissing(t *testing.T) {
	d, r := fresh(t)
	m := map[string]any{}
	for k, v := range r {
		m[k] = v
	}
	m["observation_id"] = "fixture-o2"
	m["count"] = nil
	m["missing_reason"] = "not_measured"
	d["observations"] = append(d["observations"].([]any), m)
	before, _ := json.Marshal(d)
	if e := validateDataset(d, conditions); e != nil {
		t.Fatal(e)
	}
	after, _ := json.Marshal(d)
	if !bytes.Equal(before, after) || r["count"] != "0" || m["count"] != nil {
		t.Fatal("input mutated or missing conflated")
	}
}
func TestSourceBadCounts(t *testing.T) {
	for _, x := range []any{json.Number("0"), true, "-1", "1.5", "1e3", "01", " 1", "2147483648"} {
		bad(t, "count", x)
	}
}
func TestSourceInvalidStates(t *testing.T) {
	for _, x := range []struct {
		k string
		v any
	}{{"count", nil}, {"missing_reason", "not_measured"}, {"exposure", json.Number("0")}, {"exposure", json.Number("1e309")}, {"exposure", true}, {"condition", "undeclared"}, {"normalized_expression", json.Number("1.2")}, {"measurement_quality", json.Number("NaN")}} {
		bad(t, x.k, x.v)
	}
}
func TestSourceDuplicateAndConfig(t *testing.T) {
	d, r := fresh(t)
	d["observations"] = append(d["observations"].([]any), r)
	if validateDataset(d, conditions) == nil {
		t.Fatal("duplicate")
	}
	d, _ = fresh(t)
	if validateDataset(d, []string{"control", "control"}) == nil {
		t.Fatal("config")
	}
}
func TestSourceNormalization(t *testing.T) {
	d, r := fresh(t)
	r["normalized_expression"] = json.Number("2.5")
	r["normalization"] = map[string]any{"method": "synthetic-test-transform", "source_ids": []any{"synthetic-source-artifact"}}
	if e := validateDataset(d, conditions); e != nil {
		t.Fatal(e)
	}
}
func TestSourcePTM(t *testing.T) {
	for _, x := range []struct{ bits, out string }{{"", "0"}, {"0", "0"}, {"1", "1"}, {"1011", "1"}} {
		p := parity(x.bits)
		if p.Status != "accepted" || *p.Output != x.out || p.Transitions != len(x.bits)+1 || *p.TotalTapeCells != len(x.bits)+1 || *p.OutputCell != len(x.bits) || *p.AuxiliaryTapeCells != 1 {
			t.Fatal(x)
		}
	}
	if p := parity("102"); p.Status != "rejected" || p.Transitions != 0 || p.Output != nil {
		t.Fatal("malformed")
	}
}
func TestAdditionalBoundaries(t *testing.T) {
	for _, x := range []struct {
		k string
		v any
	}{{"observation_id", "\x1c"}, {"sample_id", nil}, {"gene_id", false}, {"replicate", 1}, {"batch", " "}, {"cell_type", false}, {"timepoint", true}, {"timepoint", json.Number("1e310")}, {"exposure", json.Number("1e-999")}, {"normalized_expression", false}, {"measurement_quality", "1"}, {"normalization", map[string]any{"method": "m", "source_ids": []any{"a", "a"}}}, {"normalization", map[string]any{"method": "m", "source_ids": []any{}}}} {
		bad(t, x.k, x.v)
	}
	d, r := fresh(t)
	r["count"] = "2147483647"
	r["timepoint"] = json.Number("-1.5")
	r["exposure"] = json.Number("1e-10")
	if e := validateDataset(d, conditions); e != nil {
		t.Fatal(e)
	}
	delete(r, "batch")
	if validateDataset(d, conditions) == nil {
		t.Fatal("missing field")
	}
	d, _ = fresh(t)
	d["synthetic"] = json.Number("1")
	if validateDataset(d, conditions) == nil {
		t.Fatal("synthetic flag")
	}
}
func TestTransport(t *testing.T) {
	for _, raw := range []string{`{"a":1,"a":2}`, `{"a":{"b":1,"b":null}}`, `{} {}`, `{"x":NaN}`, `{"x":Infinity}`, strings.Repeat("[", 66) + strings.Repeat("]", 66), string([]byte{0xff})} {
		if _, e := parse([]byte(raw)); e == nil {
			t.Fatalf("transport accepted %q", raw)
		}
	}
	v, e := parse([]byte(fixture))
	if e != nil || validateDataset(v, conditions) != nil {
		t.Fatal("fixture rejected")
	}
}
func TestPTMExhaustive(t *testing.T) {
	for n := 0; n <= 11; n++ {
		for x := 0; x < 1<<n; x++ {
			b := make([]byte, n)
			ones := 0
			for i := range b {
				b[i] = '0' + byte((x>>i)&1)
				if b[i] == '1' {
					ones++
				}
			}
			p := parity(string(b))
			if *p.Output != string(byte('0'+ones%2)) || p.Transitions != n+1 || *p.TotalTapeCells != n+1 {
				t.Fatalf("PTM %q", b)
			}
		}
	}
	for _, b := range []string{"2", "_", " 1", "1\n", "１", "1\x00"} {
		if p := parity(b); p.Status != "rejected" || p.Transitions != 0 {
			t.Fatalf("PTM accepted %q", b)
		}
	}
	b := strings.Repeat("1011", 1024)
	p := parity(b)
	if *p.Output != "0" || p.Transitions != 4097 {
		t.Fatal("long parity")
	}
}
