// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/binary"
	"fmt"
	"hash/crc32"
	"reflect"
	"testing"
)

func trainingFixture(t *testing.T) (trainingPolicy, map[trainingKey]string) {
	t.Helper()
	src := sha256.Sum256([]byte("fixture sources"))
	raw := []byte("30\t001\t111\n90\t1\t0\n")
	refDigest := sha256.Sum256(raw)
	policy := []byte(fmt.Sprintf("TRAINING_POLICY_V1\t%x\t%x\t%s\n", src, refDigest, trainingLicense))
	p, e := parseTrainingPolicy(policy, sha256.Sum256(policy), src, refDigest)
	if e != nil {
		t.Fatal(e)
	}
	if _, e = parseTrainingPolicy(policy, p.Anchor, [32]byte{}, refDigest); e == nil {
		t.Fatal("changed source")
	}
	if _, e = parseTrainingPolicy(policy, [32]byte{}, src, refDigest); e == nil {
		t.Fatal("changed anchor")
	}
	reference, e := parseTrainingReference(raw)
	if e != nil {
		t.Fatal(e)
	}
	return p, reference
}
func TestTrainingRecordRoundTrip(t *testing.T) {
	p, _ := trainingFixture(t)
	for _, n := range []int{1, 3, 8, 9, 8192} {
		x := string(bytes.Repeat([]byte("1"), n))
		y := "0" + x[1:]
		for _, status := range []byte{trainingEqual, trainingMismatch} {
			result := x
			if status == trainingMismatch {
				result = y
			}
			r := trainingRecord{Policy: p, Key: trainingKey{110, x}, Expected: x, Result: result, Status: status, Origin: trainingNativeOrigin}
			b, e := marshalTraining(r)
			if e != nil {
				t.Fatal(e)
			}
			got, e := unmarshalTraining(b)
			if e != nil || !reflect.DeepEqual(r, got) {
				t.Fatalf("round trip n=%d", n)
			}
			for _, i := range []int{0, 8, len(b) - 1} {
				changed := bytes.Clone(b)
				changed[i] ^= 1
				if _, e = unmarshalTraining(changed); e == nil {
					t.Fatal("tamper accepted")
				}
			}
			if _, e = unmarshalTraining(append(bytes.Clone(b), 0)); e == nil {
				t.Fatal("trailing bytes")
			}
		}
	}
}
func TestTrainingRejectResealedNoncanonical(t *testing.T) {
	p, _ := trainingFixture(t)
	r := trainingRecord{Policy: p, Key: trainingKey{30, "001"}, Expected: "111", Result: "111", Status: trainingEqual, Origin: trainingNativeOrigin}
	b, e := marshalTraining(r)
	if e != nil {
		t.Fatal(e)
	}
	// First packed bitset immediately follows width. Set its padding bit.
	i := 6 + 32 + 2 + len(trainingDomain) + 2 + len(trainingExpression(30)) + 2
	b[i] |= 1
	body := b[:len(b)-v2ChecksumLen]
	binary.BigEndian.PutUint32(b[len(body):], crc32.ChecksumIEEE(body))
	d := sha256.Sum256(body)
	copy(b[len(b)-32:], d[:])
	if _, e = unmarshalTraining(b); e == nil {
		t.Fatal("re-sealed noncanonical padding accepted")
	}
	r.Origin = trainingSyntheticOrigin
	if _, e = marshalTraining(r); e == nil {
		t.Fatal("synthetic control entered positive stream")
	}
	r.Origin = trainingNativeOrigin
	r.Status = trainingMismatch
	if _, e = marshalTraining(r); e == nil {
		t.Fatal("forged classification accepted")
	}
}
func TestTrainingAdmission(t *testing.T) {
	p, ref := trainingFixture(t)
	row := func(lic, fields string) string {
		return fmt.Sprintf("%x\t%s\t%s\t%s\n", p.Source, lic, fields, trainingNativeToken)
	}
	rows := []string{row(trainingLicense, "30\t001\t111"), row(trainingLicense, "30\t001\t111"), row(trainingLicense, "30\t001\t011"), row(trainingLicense, "90\t1\t0"), row(trainingLicense, "030\t001\t111"), row(trainingLicense, "30\t00x\t111"), row("PRIVATE_DENIED", "30\t001\t111"), row(trainingLicense, "31\t001\t111"), fmt.Sprintf("%064d\t%s\t30\t001\t111\t%s\n", 0, trainingLicense, trainingNativeToken)}
	raw := []byte{}
	rev := []byte{}
	for i, s := range rows {
		raw = append(raw, s...)
		rev = append(rev, rows[len(rows)-1-i]...)
	}
	pos, neg, r, e := admitTraining(raw, p, ref)
	if e != nil || r != (trainingReport{Positive: 2, Negative: 1, Duplicate: 1, Malformed: 2, Unauthorized: 2, Unqualified: 1}) {
		t.Fatalf("%+v %v", r, e)
	}
	p2, n2, r2, e := admitTraining(rev, p, ref)
	if e != nil || r != r2 || !reflect.DeepEqual(pos, p2) || !reflect.DeepEqual(neg, n2) {
		t.Fatal("order-dependent admission")
	}
	g, n := trainingStream(pos), trainingStream(neg)
	if c, e := checkTrainingStream(g, p, ref, trainingEqual); c != 2 || e != nil {
		t.Fatal(c, e)
	}
	if c, e := checkTrainingStream(n, p, ref, trainingMismatch); c != 1 || e != nil {
		t.Fatal(c, e)
	}
	if _, e := checkTrainingStream(n, p, ref, trainingEqual); e == nil {
		t.Fatal("negative entered positive stream")
	}
	if _, e := checkTrainingStream(g[:len(g)-1], p, ref, trainingEqual); e == nil {
		t.Fatal("truncation accepted")
	}
	if _, e := checkTrainingStream(append(bytes.Clone(g), g...), p, ref, trainingEqual); e == nil {
		t.Fatal("duplicate frame accepted")
	}
	p.Anchor = [32]byte{}
	if _, e := checkTrainingStream(g, p, ref, trainingEqual); e == nil {
		t.Fatal("rebound anchor accepted")
	}
}
func TestTrainingStrictReference(t *testing.T) {
	for _, raw := range []string{"30\t001\t111\n30\t001\t011\n", "30\t001\t111\r\n", "30\t001\t111", "256\t0\t0\n", "30\t001\t1\n", "30\t\t\n"} {
		if _, e := parseTrainingReference([]byte(raw)); e == nil {
			t.Fatalf("accepted %q", raw)
		}
	}
}
