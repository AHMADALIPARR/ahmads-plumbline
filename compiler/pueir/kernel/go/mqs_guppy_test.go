// SPDX-License-Identifier: MPL-2.0
package main

import (
	"bytes"
	"encoding/binary"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"testing"
)

func mqsFixture(t *testing.T, path string) []byte {
	t.Helper()
	b, e := os.ReadFile(filepath.Join("../../../../research/mqs", path))
	if e != nil {
		t.Fatal(e)
	}
	return b
}
func TestMQSGuppyBellAndGrover(t *testing.T) {
	bell, e := mqsLower(string(mqsFixture(t, "native/bell.sexp")))
	if e != nil {
		t.Fatal(e)
	}
	var old mqsQIR
	if e = json.Unmarshal(mqsFixture(t, "original/voxel/demo/bell_state_guppy.json"), &old); e != nil {
		t.Fatal(e)
	}
	if !reflect.DeepEqual(bell.QIR.Ops, old.Ops) || bell.QIR.Resources != old.Resources || bell.QIR.Qubits != old.Qubits || bell.QIR.Cbits != old.Cbits || !reflect.DeepEqual(bell.QIR.Metadata.Unsupported, old.Metadata.Unsupported) {
		t.Fatalf("Bell fixture mismatch %+v", bell)
	}
	if bell.GateJobStatus != "PREFIX_BOUND_UNADMITTED" || len(bell.GateJobDigest) != 64 || bell.Authority != "UNADMITTED" {
		t.Fatal(bell)
	}
	grover, e := mqsLower(string(mqsFixture(t, "native/grover.sexp")))
	if e != nil {
		t.Fatal(e)
	}
	if grover.QIR.Resources != (mqsResources{12, 8, 0, 2}) || grover.QIR.Cbits != 2 || grover.GateJobStatus != "UNSUPPORTED" {
		t.Fatalf("Grover resources %+v", grover)
	}
	if len(grover.PUEIRPrefix) == 0 {
		t.Fatal("missing prefix")
	}
}
func TestMQSGuppyControls(t *testing.T) {
	bad := []string{
		"(guppy (qubits 1) (ops (h (0 0)) (measure (0 0))))",
		"(guppy (qubits 2) (ops (cx (0 0) (0 0)) (measure (0 1)) (measure (1 0))))",
		"(guppy (qubits 1) (ops (measure (0 0)) (x (0 0))))",
		"(guppy (qubits 1) (ops (h (0 0))))",
		"(guppy (qubits 1) (ops (measure (1 0))))",
		"(guppy (qubits 1) (ops (h (0 0) (0 0))))",
		"(guppy (qubits 1) (ops (rz (0 0))))",
		"(guppy (qubits 1) (ops (barrier (0 0)) (measure (0 0)) (barrier (0 0))))",
		"(guppy (qubits 1) (ops (reset (0 0))))",
		"(guppy (qubits 257) (ops))",
		"(guppy (qubits 1) (ops (measure (-1 0))))",
		"(guppy (qubits 1) (ops (measure (0 00))))",
		"(guppy (qubits 1) (ops (measure (0 0))) (ops))",
		strings.Repeat("(", 10) + strings.Repeat(")", 10),
		strings.Repeat(" ", mqsMaxInput+1),
	}
	for _, x := range bad {
		if _, e := mqsLower(x); e == nil {
			t.Fatalf("accepted %s", x[:min(len(x), 100)])
		}
	}
	good := []string{
		"(guppy (qubits 1) (ops (barrier (0 0)) (measure (0 0))))",
		"(guppy (qubits 1) (ops (reset (0 0)) (measure (0 1))))",
		"(guppy (qubits 1) (ops (init) (measure (0 0)) (measure (1 0))))",
		"(guppy (qubits 3) (ops (ccx (0 0) (1 0) (2 0)) (measure (0 1)) (measure (1 1)) (measure (2 1))))",
	}
	for _, x := range good {
		if r, e := mqsLower(x); e != nil || r.Authority != "UNADMITTED" || r.GateJobDigest != "" {
			t.Fatalf("%+v %v", r, e)
		}
	}
	for name, spec := range mqsGates {
		n := spec.arity
		args := []string{}
		m := []string{}
		for q := 0; q < n; q++ {
			args = append(args, fmt.Sprintf("(%d 0)", q))
			m = append(m, fmt.Sprintf("(measure (%d 1))", q))
		}
		x := fmt.Sprintf("(guppy (qubits %d) (ops (%s %s) %s))", n, name, strings.Join(args, " "), strings.Join(m, " "))
		r, e := mqsLower(x)
		if e != nil || r.QIR.Resources.GateCount != 1 || r.QIR.Cbits != uint32(n) || r.QIR.Ops[0].Name != spec.name {
			t.Fatalf("%s %+v %v", name, r, e)
		}
	}
	t.Logf("NEGATIVE_CONTROLS=%d VALID_TRANSITIONS=%d GATE_FAMILIES=%d", len(bad), len(good), len(mqsGates))
}
func TestMQSVoxelOriginalFixtures(t *testing.T) {
	want := []byte{0, 0, 0, 3, 1, 0, 0, 4, 1, 1, 0, 6, 2, 0, 0, 5, 3, 1, 0, 5}
	for _, f := range []string{"guppy", "quipper", "yao"} {
		var q mqsQIR
		if e := json.Unmarshal(mqsFixture(t, "original/voxel/demo/bell_state_"+f+".json"), &q); e != nil {
			t.Fatal(e)
		}
		got, e := mqsVox(q)
		if e != nil {
			t.Fatal(e)
		}
		if string(got[:4]) != "VOX " || binary.LittleEndian.Uint32(got[4:8]) != 150 || string(got[8:12]) != "MAIN" || int(binary.LittleEndian.Uint32(got[16:20])) != len(got)-20 {
			t.Fatal("header")
		}
		if string(got[20:24]) != "SIZE" || binary.LittleEndian.Uint32(got[32:36]) != 4 || binary.LittleEndian.Uint32(got[36:40]) != 2 || binary.LittleEndian.Uint32(got[40:44]) != 1 {
			t.Fatal("size")
		}
		if string(got[44:48]) != "XYZI" || binary.LittleEndian.Uint32(got[56:60]) != 5 || !bytes.Equal(got[60:80], want) {
			t.Fatalf("%s incorrect coordinates: %v", f, got[60:80])
		}
		if string(got[80:84]) != "RGBA" || binary.LittleEndian.Uint32(got[84:88]) != 1024 {
			t.Fatal("palette")
		}
	}
	v := uint32(0)
	q := mqsQIR{Qubits: 1, Ops: make([]mqsOp, 257)}
	for i := range q.Ops {
		q.Ops[i] = mqsOp{Type: "reset", Qubit: &v}
	}
	if _, e := mqsVox(q); e == nil {
		t.Fatal("time overflow accepted")
	}
}
func TestMQSLegacyQIRGateBinding(t *testing.T) {
	var digest string
	for _, lang := range []string{"guppy", "quipper", "yao"} {
		var q mqsQIR
		if e := json.Unmarshal(mqsFixture(t, "original/voxel/demo/bell_state_"+lang+".json"), &q); e != nil {
			t.Fatal(e)
		}
		got, e := mqsLegacyQIR(q)
		if e != nil {
			t.Fatal(e)
		}
		if got.Result.QIR.SourceLang != lang || got.Result.GateJobStatus != "PREFIX_BOUND_UNADMITTED" || got.Result.Authority != "UNADMITTED" {
			t.Fatal(got)
		}
		if digest == "" {
			digest = got.Result.GateJobDigest
		} else if digest != got.Result.GateJobDigest {
			t.Fatal("gate namespace digest mismatch")
		}
		// Leading reset is a zero-state convention; never drop a later reset.
		q0, q1 := uint32(0), uint32(1)
		q.Ops = append([]mqsOp{{Type: "reset", Qubit: &q0}, {Type: "reset", Qubit: &q1}}, q.Ops...)
		got, e = mqsLegacyQIR(q)
		if e != nil || got.InitialZeroResets != 2 || got.Result.GateJobDigest != digest {
			t.Fatalf("initial resets %+v %v", got, e)
		}
		q.Ops = append(q.Ops, mqsOp{Type: "reset", Qubit: &q0})
		if _, e := mqsLegacyQIR(q); e == nil {
			t.Fatal("post-measure reset silently dropped")
		}
	}
	t.Logf("LEGACY_BELL_DIALECTS=3 GATE_FRAME_DIGEST=%s", digest)
}
func TestMQSFrameOperands(t *testing.T) {
	r, e := mqsLower(string(mqsFixture(t, "native/bell.sexp")))
	if e != nil {
		t.Fatal(e)
	}
	raw, e := hex.DecodeString(r.GateJobDigest)
	if e != nil || len(raw) != 32 {
		t.Fatal(e)
	}
	var hash [32]byte
	copy(hash[:], raw)
	c, m, e := DecodeGateJobFrame(r.GateJobFrame, hash)
	if e != nil || len(c.Gates) != 2 || len(m.Instructions) != 2 {
		t.Fatal(e)
	}
	if m.Instructions[0].OpCode != GateTypeHadamard || !reflect.DeepEqual(m.Instructions[0].Arguments, []uint32{0}) || m.Instructions[1].OpCode != GateTypeCNOT || !reflect.DeepEqual(m.Instructions[1].Arguments, []uint32{0, 1}) {
		t.Fatal(m.Instructions)
	}
	x := append([]byte{}, r.GateJobFrame...)
	x[len(x)-1] ^= 1
	if _, _, e := DecodeGateJobFrame(x, hash); e == nil {
		t.Fatal("tampered frame accepted")
	}
	if e := mqsUniqueJSON("{\"qubits\":2,\"qubits\":3}"); e == nil {
		t.Fatal("duplicate JSON accepted")
	}
	if e := mqsUniqueJSON("{\"ops\":[{\"qubit\":0,\"qubit\":1}]}"); e == nil {
		t.Fatal("nested duplicate JSON accepted")
	}
}
