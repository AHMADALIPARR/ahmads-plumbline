// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/binary"
	"fmt"
	"hash/crc32"
	"strings"
	"testing"
)

var tensorD1 = strings.Repeat("1", 64)
var tensorD2 = strings.Repeat("2", 64)

func tensorRow(output, mode, bound, backend, digest string) string {
	return strings.Join([]string{"DEX_APL", "2", "RATIONAL", "outer", "fixture-a", output, mode, bound, "row-major-v1", backend, digest}, "\t")
}
func tensorMust(t *testing.T, row string) tensorClaim {
	t.Helper()
	c, ok := tensorParse(row)
	if !ok {
		t.Fatalf("invalid test row %s", row)
	}
	return c
}
func TestTensorSchema(t *testing.T) {
	valid := tensorRow("0.500,2/4", "EXACT", "0", "dex", tensorD1)
	c := tensorMust(t, valid)
	if c.Output != "1/2,1/2" {
		t.Fatal(c.Output)
	}
	for _, row := range []string{
		tensorRow("NaN,0", "EXACT", "0", "dex", tensorD1),
		tensorRow("Inf,0", "EXACT", "0", "dex", tensorD1),
		tensorRow("1/0,1", "EXACT", "0", "dex", tensorD1),
		tensorRow("0", "EXACT", "0", "dex", tensorD1),
		tensorRow("1,2", "EXACT", "1", "dex", tensorD1),
		tensorRow("1,2", "APPROX", "0", "dex", tensorD1),
		tensorRow("1,2", "APPROX", "-1", "dex", tensorD1),
		strings.Replace(valid, "DEX_APL", "OTHER", 1),
		strings.Replace(valid, "\t2\t", "\t257\t", 1),
		strings.Replace(valid, "\t2\t", "\t9999,9999\t", 1),
		strings.Replace(valid, "dex", "backend containing spaces", 1),
		strings.Replace(valid, "\tRATIONAL\t", "\tBIT\t", 1),
		strings.Replace(valid, "row-major-v1", "unknown metadata?", 1),
	} {
		if _, ok := tensorParse(row); ok {
			t.Fatalf("accepted %s", row)
		}
	}
	transfer := strings.Replace(strings.Replace(valid, "DEX_APL", "SYMBOLIC_TRANSFER", 1), "0.500,2/4", "0,1", 1)
	tensorMust(t, transfer)
	if _, ok := tensorParse(strings.Replace(strings.Replace(transfer, "EXACT", "APPROX", 1), "\t0\trow", "\t1/10\trow", 1)); ok {
		t.Fatal("approx transfer")
	}
}
func TestTensorBound(t *testing.T) {
	r := tensorMust(t, tensorRow("1,0", "APPROX", "0.000000001", "ref", tensorD1))
	for _, v := range []struct {
		output string
		want   bool
	}{
		{"1.000000001,-0.000000001", true},
		{"1.0000000011,0", false},
		{"1,0.000000001000001", false},
		{"1,0", true},
	} {
		c := tensorMust(t, tensorRow(v.output, "APPROX", "1/1000000000", "dex", tensorD2))
		if tensorEqual(c, r) != v.want {
			t.Fatal(v)
		}
	}
}
func TestTensorAdmission(t *testing.T) {
	rawSources := []byte("ref\t" + tensorD1 + "\ndex\t" + tensorD2 + "\n")
	sources, e := tensorParseSources(rawSources)
	if e != nil {
		t.Fatal(e)
	}
	good := tensorRow("1/2,0", "EXACT", "0", "dex", tensorD2)
	ref := tensorRow("0.5,0", "EXACT", "0", "ref", tensorD1)
	refRaw := []byte(ref + "\n")
	refs, e := tensorReference(refRaw, sources)
	if e != nil {
		t.Fatal(e)
	}
	p := trainingPolicy{Source: sha256.Sum256(rawSources), Reference: sha256.Sum256(refRaw), Anchor: [32]byte{1}}
	raw := strings.Join([]string{good, tensorRow("0.5000,0.0", "EXACT", "0", "dex", tensorD2), tensorRow("3,0", "EXACT", "0", "dex", tensorD2), ref, tensorRow("1/2,0", "EXACT", "0", "dex", tensorD1), strings.Replace(good, "fixture-a", "fixture-b", 1), "malformed"}, "\n") + "\n"
	g, n, r, e := admitTensor([]byte(raw), p, refs, sources)
	if e != nil {
		t.Fatal(e)
	}
	if r.Positive != 1 || r.Negative != 1 || r.Duplicate != 1 || r.Unauthorized != 1 || r.Unqualified != 2 || r.Malformed != 1 {
		t.Fatal(r)
	}
	for i, stream := range [][][]byte{g, n} {
		status := []byte{trainingEqual, trainingMismatch}[i]
		data := trainingStream(stream)
		if count, e := walkTensor(data, p, refs, sources, status, nil); e != nil || count != 1 {
			t.Fatal(count, e)
		}
		if _, e := walkTensor(append(data, data...), p, refs, sources, status, nil); e == nil {
			t.Fatal("duplicate stream")
		}
		if _, e := walkTensor(data, trainingPolicy{}, refs, sources, status, nil); e == nil {
			t.Fatal("foreign policy")
		}
		frame := append([]byte(nil), stream[0]...)
		frame[0] ^= 1
		if _, e := unmarshalTensor(frame); e == nil {
			t.Fatal("tamper")
		}
		body := frame[:len(frame)-v2ChecksumLen]
		binary.BigEndian.PutUint32(frame[len(body):], crc32.ChecksumIEEE(body))
		d := sha256.Sum256(body)
		copy(frame[len(frame)-32:], d[:])
		if _, e := unmarshalTensor(frame); e == nil {
			t.Fatal("resealed invalid magic")
		}
		if _, e := unmarshalTensor(stream[0][:len(stream[0])-1]); e == nil {
			t.Fatal("truncated frame")
		}
	}
	rows := strings.Split(strings.TrimSuffix(raw, "\n"), "\n")
	for i, j := 0, len(rows)-1; i < j; i, j = i+1, j-1 {
		rows[i], rows[j] = rows[j], rows[i]
	}
	gg, nn, rr, e := admitTensor([]byte(strings.Join(rows, "\n")+"\n"), p, refs, sources)
	if e != nil || r != rr || !bytes.Equal(trainingStream(g), trainingStream(gg)) || !bytes.Equal(trainingStream(n), trainingStream(nn)) {
		t.Fatal("order drift")
	}
	forged, _ := unmarshalTensor(g[0])
	forged.Reference.Output = "3,0"
	forged.Status = trainingMismatch
	frame, e := marshalTensor(forged)
	if e != nil {
		t.Fatal(e)
	}
	if _, e = walkTensor(trainingStream([][]byte{frame}), p, refs, sources, trainingMismatch, nil); e == nil {
		t.Fatal("forged ref")
	}
	if _, e = tensorReference(append(refRaw, refRaw...), sources); e == nil {
		t.Fatal("duplicate reference")
	}
	if _, e = tensorParseSources(append(rawSources, rawSources...)); e == nil {
		t.Fatal("duplicate manifest")
	}
}
func TestTensorPolicy(t *testing.T) {
	src := sha256.Sum256([]byte("source"))
	ref := sha256.Sum256([]byte("ref"))
	raw := []byte(fmt.Sprintf("TRAINING_POLICY_V1\t%x\t%x\t%s\n", src, ref, trainingLicense))
	anchor := sha256.Sum256(raw)
	if _, e := parseTrainingPolicy(raw, anchor, src, ref); e != nil {
		t.Fatal(e)
	}
	if _, e := parseTrainingPolicy(raw, anchor, src, [32]byte{}); e == nil {
		t.Fatal("changed reference")
	}
}
func TestTensorComplexAndBoundPin(t *testing.T) {
	row := func(value, bound, backend, digest string) string {
		return strings.Join([]string{"DEX_QASM", "2", "COMPLEX", "phase", "basis0", value, "APPROX", bound, "component-v1", backend, digest}, "\t")
	}
	ref := tensorMust(t, row("0:1,0:0", "1/100", "ref", tensorD1))
	for _, v := range []struct {
		out  string
		want bool
	}{{"0.01:0.99,0:0", true}, {"0:0.989999,0:0", false}, {"0:1,0.02:0", false}} {
		c := tensorMust(t, row(v.out, "0.01", "dex", tensorD2))
		if tensorEqual(c, ref) != v.want {
			t.Fatal(v)
		}
	}
	if _, ok := tensorParse(row("0,0:0", "0.01", "dex", tensorD2)); ok {
		t.Fatal("complex component omitted")
	}
	s, e := tensorParseSources([]byte("ref\t" + tensorD1 + "\ndex\t" + tensorD2 + "\n"))
	if e != nil {
		t.Fatal(e)
	}
	refs, e := tensorReference([]byte(ref.text()+"\n"), s)
	if e != nil {
		t.Fatal(e)
	}
	_, _, report, e := admitTensor([]byte(row("0:0,0:0", "10", "dex", tensorD2)+"\n"), trainingPolicy{}, refs, s)
	if e != nil || report.Unqualified != 1 || report.Positive != 0 {
		t.Fatal(e, report)
	}
}
func TestTensorSinglePositivePerFixture(t *testing.T) {
	s, e := tensorParseSources([]byte("ref\t" + tensorD1 + "\ndex\t" + tensorD2 + "\n"))
	if e != nil {
		t.Fatal(e)
	}
	ref := tensorRow("0,1", "APPROX", "1/10", "ref", tensorD1)
	refs, e := tensorReference([]byte(ref+"\n"), s)
	if e != nil {
		t.Fatal(e)
	}
	a, b := tensorRow("0.1,1", "APPROX", "1/10", "dex", tensorD2), tensorRow("-0.1,1", "APPROX", "1/10", "dex", tensorD2)
	p := trainingPolicy{}
	g, n, r, e := admitTensor([]byte(a+"\n"+b+"\n"), p, refs, s)
	gg, nn, rr, ee := admitTensor([]byte(b+"\n"+a+"\n"), p, refs, s)
	if e != nil || ee != nil || r.Positive != 1 || r.Duplicate != 1 || rr != r || !bytes.Equal(trainingStream(g), trainingStream(gg)) || len(n)+len(nn) != 0 {
		t.Fatal(r, rr, e, ee)
	}
	af, _, _, _ := admitTensor([]byte(a+"\n"), p, refs, s)
	bf, _, _, _ := admitTensor([]byte(b+"\n"), p, refs, s)
	if bytes.Compare(af[0][len(af[0])-32:], bf[0][len(bf[0])-32:]) > 0 {
		af, bf = bf, af
	}
	if _, e := walkTensor(trainingStream([][]byte{af[0], bf[0]}), p, refs, s, trainingEqual, nil); e == nil {
		t.Fatal("duplicate positive fixture in readback")
	}
}
func TestTensorNumericInputCanonical(t *testing.T) {
	valid := strings.Replace(tensorRow("0,1", "EXACT", "0", "dex", tensorD1), "fixture-a", "0.500,2/4:0.0", 1)
	c := tensorMust(t, valid)
	if c.Input != "1/2,1/2:0" {
		t.Fatal(c.Input)
	}
	for _, v := range []string{"001", "1e3", "9-fixture", "-", "0/0"} {
		if _, ok := tensorParse(strings.Replace(valid, "0.500,2/4:0.0", v, 1)); ok {
			t.Fatalf("accepted ambiguous input %s", v)
		}
	}
}
