// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/binary"
	"fmt"
	"hash/crc32"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

const operatorTestReference = "(identity (eca 204))\tTRUE\t-\n" +
	"(commutes (eca 30) (eca 90))\tFALSE\t00001\n" +
	"(constant (eca 90))\tFALSE\t00000:00001\n"

func operatorTestPolicy(t *testing.T) (trainingPolicy, map[string]operatorClaim) {
	t.Helper()
	p := trainingPolicy{Source: sha256.Sum256([]byte("source")), Reference: sha256.Sum256([]byte(operatorTestReference)), Anchor: sha256.Sum256([]byte("anchor"))}
	ref, e := parseOperatorReference([]byte(operatorTestReference))
	if e != nil {
		t.Fatal(e)
	}
	return p, ref
}
func TestOperatorTypedClaims(t *testing.T) {
	valid := []string{
		"(identity (eca 204))\tTRUE\t-",
		"(constant (eca 90))\tFALSE\t00000:00001",
		"(idempotent (eca 1))\tFALSE\t10101",
		"(involution (eca 0))\tFALSE\t00001",
		"(commutes (eca 30) (eca 90))\tFALSE\t00001",
		"(left-absorption (eca 0) (eca 255))\tTRUE\t-",
		"(right-absorption (eca 204) (eca 3))\tTRUE\t-",
		"(two-sided-inverse (eca 204) (eca 204))\tTRUE\t-",
		"(equivalent (eca 204) (compose (eca 204) (eca 204)))\tTRUE\t-",
		"(equivalent (compose (eca 0) (eca 1)) (compose (eca 0) (eca 2)))\tTRUE\t-",
	}
	for _, s := range valid {
		if _, ok := parseOperatorClaim(s); !ok {
			t.Errorf("rejected canonical row %q", s)
		}
	}
	invalid := []string{
		"(identity (eca 0204))\tTRUE\t-", "(identity (eca 256))\tTRUE\t-",
		"(identity (eca -1))\tTRUE\t-", "(identity 204)\tTRUE\t-",
		"(identity (eca 204))\tTRUE\t00000", "(identity (eca 204))\tFALSE\t-",
		"(identity (eca 204))\tFALSE\t0000", "(identity (eca 204))\tFALSE\t00002",
		"(constant (eca 90))\tFALSE\t00001", "(constant (eca 90))\tFALSE\t00001:00001",
		"(commutes (eca 30) (eca 90))\tFALSE\t00000:00001",
		"(identity (eca 204) (eca 0))\tTRUE\t-", "(arbitrary (eca 1))\tTRUE\t-",
		"(identity  (eca 204))\tTRUE\t-", "(identity (eca 204)) ()\tTRUE\t-",
		"(equivalent (compose (compose (eca 0) (eca 0)) (eca 1)) (eca 0))\tTRUE\t-",
		"(identity (eca 204))\ttrue\t-", "(identity (eca 204))\tTRUE\t-\textra",
	}
	for _, s := range invalid {
		if _, ok := parseOperatorClaim(s); ok {
			t.Errorf("accepted malformed row %q", s)
		}
	}
}
func TestOperatorAdmission(t *testing.T) {
	p, ref := operatorTestPolicy(t)
	raw := operatorTestReference +
		"(identity (eca 204))\tTRUE\t-\n" + // exact duplicate
		"(commutes (eca 30) (eca 90))\tTRUE\t-\n" + // wrong claim
		"(identity (eca 1))\tFALSE\t00001\n" + // absent reference
		"(identity (eca 204))\tTRUE\tbad\n" // malformed
	g, n, r, e := admitOperator([]byte(raw), p, ref)
	if e != nil {
		t.Fatal(e)
	}
	if r.Positive != 3 || r.Negative != 1 || r.Duplicate != 1 || r.Unqualified != 1 || r.Malformed != 1 || r.Unauthorized != 0 {
		t.Fatalf("report %+v", r)
	}
	pos, neg := trainingStream(g), trainingStream(n)
	falseFacts := 0
	if count, e := walkOperatorStream(pos, p, ref, trainingEqual, func(r operatorRecord, _ []byte) error {
		if r.Claim.Verdict == "FALSE" {
			falseFacts++
		}
		return nil
	}); e != nil || count != 3 || falseFacts != 2 {
		t.Fatalf("qualified false lost %d %d %v", count, falseFacts, e)
	}
	if count, e := walkOperatorStream(neg, p, ref, trainingMismatch, nil); e != nil || count != 1 {
		t.Fatalf("negative %d %v", count, e)
	}
	if _, e := walkOperatorStream(neg, p, ref, trainingEqual, nil); e == nil {
		t.Fatal("wrong stream class accepted")
	}
	// Source order has no effect on canonical digest-sorted streams.
	rows := strings.Split(strings.TrimSuffix(raw, "\n"), "\n")
	for i, j := 0, len(rows)-1; i < j; i, j = i+1, j-1 {
		rows[i], rows[j] = rows[j], rows[i]
	}
	g2, n2, r2, e := admitOperator([]byte(strings.Join(rows, "\n")+"\n"), p, ref)
	if e != nil || r2 != r || !bytes.Equal(pos, trainingStream(g2)) || !bytes.Equal(neg, trainingStream(n2)) {
		t.Fatal("nondeterministic admission")
	}
}
func TestOperatorCodecTamper(t *testing.T) {
	p, ref := operatorTestPolicy(t)
	c := ref["(identity (eca 204))"]
	r := operatorRecord{Policy: p, Claim: c, ExpectedVerdict: c.Verdict, ExpectedWitness: c.Witness, Status: trainingEqual}
	f, e := marshalOperator(r)
	if e != nil {
		t.Fatal(e)
	}
	r2, e := unmarshalOperator(f)
	if e != nil || r2 != r {
		t.Fatalf("round trip %v", e)
	}
	for _, i := range []int{0, 6, 45, len(f) - 1} {
		tampered := append([]byte(nil), f...)
		tampered[i] ^= 1
		if _, e := unmarshalOperator(tampered); e == nil {
			t.Fatalf("accepted tamper at %d", i)
		}
	}
	if _, e := unmarshalOperator(f[:len(f)-1]); e == nil {
		t.Fatal("truncated frame accepted")
	}
	if _, e := unmarshalOperator(append(append([]byte(nil), f...), 0)); e == nil {
		t.Fatal("trailing byte accepted")
	}
	// Re-seal a noncanonical atom: matching checksums cannot certify syntax.
	tampered := append([]byte(nil), f...)
	i := bytes.Index(tampered, []byte("(identity (eca 204))"))
	if i < 0 {
		t.Fatal("fixture expression missing")
	}
	tampered[i+len("(identity (eca ")] = '0'
	body := tampered[:len(tampered)-v2ChecksumLen]
	binary.BigEndian.PutUint32(tampered[len(body):], crc32.ChecksumIEEE(body))
	h := sha256.Sum256(body)
	copy(tampered[len(tampered)-32:], h[:])
	if _, e := unmarshalOperator(tampered); e == nil {
		t.Fatal("resealed malformed atom accepted")
	}
	// A newly sealed but false expected fact is syntactically valid and
	// must still fail complete stream validation against the pinned oracle.
	r.Claim.Verdict = "FALSE"
	r.Claim.Witness = "00000"
	r.ExpectedVerdict = "FALSE"
	r.ExpectedWitness = "00000"
	forged, e := marshalOperator(r)
	if e != nil {
		t.Fatal(e)
	}
	if _, e := walkOperatorStream(trainingStream([][]byte{forged}), p, ref, trainingEqual, nil); e == nil {
		t.Fatal("forged expected claim accepted")
	}
	r.Claim = c
	r.ExpectedVerdict = c.Verdict
	r.ExpectedWitness = c.Witness
	r.Policy.Anchor[0] ^= 1
	forged, e = marshalOperator(r)
	if e != nil {
		t.Fatal(e)
	}
	if _, e := walkOperatorStream(trainingStream([][]byte{forged}), p, ref, trainingEqual, nil); e == nil {
		t.Fatal("foreign policy accepted")
	}
	if _, e := walkOperatorStream(trainingStream([][]byte{f, f}), p, ref, trainingEqual, nil); e == nil {
		t.Fatal("duplicate stream accepted")
	}
}
func TestOperatorStrictReference(t *testing.T) {
	for _, s := range []string{
		operatorTestReference + "(identity (eca 204))\tTRUE\t-\n",
		operatorTestReference + "(identity (eca 204))\tFALSE\t00001\n",
		strings.TrimSuffix(operatorTestReference, "\n"),
		strings.ReplaceAll(operatorTestReference, "\n", "\r\n"),
	} {
		if _, e := parseOperatorReference([]byte(s)); e == nil {
			t.Fatal("bad reference accepted")
		}
	}
}
func TestOperatorPolicyAndEntryPoint(t *testing.T) {
	d := t.TempDir()
	write := func(n, s string) string {
		p := filepath.Join(d, n)
		if e := os.WriteFile(p, []byte(s), 0600); e != nil {
			t.Fatal(e)
		}
		return p
	}
	source := write("source", "source\n")
	expected := write("reference", operatorTestReference)
	candidate := write("candidate", operatorTestReference+"(identity (eca 204))\tFALSE\t00000\n")
	policyRaw := fmt.Sprintf("TRAINING_POLICY_V1\t%x\t%x\t%s\n", sha256.Sum256([]byte("source\n")), sha256.Sum256([]byte(operatorTestReference)), trainingLicense)
	policy := write("policy", policyRaw)
	anchor := fmt.Sprintf("%x", sha256.Sum256([]byte(policyRaw)))
	admitted := filepath.Join(d, "out")
	args := []string{policy, anchor, source, expected, candidate, admitted}
	if e := runOperator(args, "--operator-admit"); e != nil {
		t.Fatal(e)
	}
	check := append(append([]string(nil), args[:4]...), filepath.Join(admitted, "positive.bin"), filepath.Join(admitted, "counterexamples.bin"))
	if e := runOperator(check, "--operator-check"); e != nil {
		t.Fatal(e)
	}
	for name, n := range map[string]int{"qualified.tsv": 3, "mismatches.tsv": 1} {
		b, e := os.ReadFile(filepath.Join(admitted, name))
		if e != nil || bytes.Count(b, []byte("\n")) != n {
			t.Fatalf("unexpected %s: %v", name, e)
		}
	}
	if e := runOperator(args, "--operator-admit"); e == nil {
		t.Fatal("existing output overwritten")
	}
	bad := append([]string(nil), args...)
	bad[3] = write("changed", operatorTestReference+"(identity (eca 1))\tFALSE\t00001\n")
	bad[5] = filepath.Join(d, "bad-out")
	if e := runOperator(bad, "--operator-admit"); e == nil {
		t.Fatal("changed reference accepted")
	}
	if _, e := os.Stat(bad[5]); !os.IsNotExist(e) {
		t.Fatal("failed gate left output directory")
	}
}
