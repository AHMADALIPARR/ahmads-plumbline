// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/binary"
	"fmt"
	"hash/crc32"
	"io"
	"os"
	"path/filepath"
	"sort"
	"strings"
)

const (
	operatorMagic      uint32 = 0x4f50525f // OPR_
	operatorVersion    uint16 = 1
	operatorDomain            = "ECA_OPERATOR_RADIUS2"
	operatorExprMax           = 128
	operatorWitnessMax        = 11
	operatorFrameMax          = 512
)

type operatorClaim struct {
	Expr, Verdict, Witness string
}
type operatorRecord struct {
	Policy                           trainingPolicy
	Claim                            operatorClaim
	ExpectedVerdict, ExpectedWitness string
	Status                           byte
}

func operatorAtom(s *SExpr, atom string) bool { return s != nil && !s.IsList && s.Atom == atom }
func operatorForm(s *SExpr, name string, arity int) bool {
	return s != nil && s.IsList && len(s.Children) == arity+1 && operatorAtom(s.Children[0], name)
}
func operatorBase(s *SExpr) bool {
	if !operatorForm(s, "eca", 1) || s.Children[1].IsList {
		return false
	}
	_, ok := trainingRule(s.Children[1].Atom)
	return ok
}
func operatorTerm(s *SExpr) bool {
	return operatorBase(s) || operatorForm(s, "compose", 2) && operatorBase(s.Children[1]) && operatorBase(s.Children[2])
}
func operatorPattern(s string) bool { return len(s) == 5 && trainingBits(s) }

// Only this finite-radius typed language is admitted; no evaluation of arbitrary S-expressions.
func operatorClaimValid(c operatorClaim) bool {
	if len(c.Expr) == 0 || len(c.Expr) > operatorExprMax || len(c.Witness) > operatorWitnessMax {
		return false
	}
	s, e := ParseSExpr(c.Expr)
	if e != nil || s.String() != c.Expr || !s.IsList || len(s.Children) < 2 || s.Children[0].IsList {
		return false
	}
	head := s.Children[0].Atom
	switch head {
	case "identity", "constant", "idempotent", "involution":
		if len(s.Children) != 2 || !operatorBase(s.Children[1]) {
			return false
		}
	case "commutes", "left-absorption", "right-absorption", "two-sided-inverse":
		if len(s.Children) != 3 || !operatorBase(s.Children[1]) || !operatorBase(s.Children[2]) {
			return false
		}
	case "equivalent":
		if len(s.Children) != 3 || !operatorTerm(s.Children[1]) || !operatorTerm(s.Children[2]) {
			return false
		}
	default:
		return false
	}
	if c.Verdict == "TRUE" {
		return c.Witness == "-"
	}
	if c.Verdict != "FALSE" {
		return false
	}
	if head == "constant" {
		w := strings.Split(c.Witness, ":")
		return len(w) == 2 && operatorPattern(w[0]) && operatorPattern(w[1]) && w[0] != w[1]
	}
	return operatorPattern(c.Witness)
}

func parseOperatorClaim(line string) (operatorClaim, bool) {
	f := strings.Split(line, "\t")
	if len(f) != 3 {
		return operatorClaim{}, false
	}
	c := operatorClaim{f[0], f[1], f[2]}
	return c, operatorClaimValid(c)
}
func parseOperatorReference(raw []byte) (map[string]operatorClaim, error) {
	out := map[string]operatorClaim{}
	err := trainingLines(raw, func(line string) error {
		c, ok := parseOperatorClaim(line)
		if !ok {
			return fmt.Errorf("invalid operator reference row")
		}
		if old, exists := out[c.Expr]; exists {
			if old != c {
				return fmt.Errorf("conflicting operator reference")
			}
			return fmt.Errorf("duplicate operator reference")
		}
		out[c.Expr] = c
		return nil
	})
	return out, err
}
func operatorRecordValid(r operatorRecord) bool {
	expected := operatorClaim{r.Claim.Expr, r.ExpectedVerdict, r.ExpectedWitness}
	if !operatorClaimValid(r.Claim) || !operatorClaimValid(expected) {
		return false
	}
	return r.Status == trainingEqual && r.Claim == expected || r.Status == trainingMismatch && r.Claim != expected
}

// OPR_ is independent of TRN_. The same big-endian length + CRC32 + SHA256
// framing is used, and both observed and expected claims are digest-bound.
func marshalOperator(r operatorRecord) ([]byte, error) {
	if !operatorRecordValid(r) {
		return nil, fmt.Errorf("invalid typed operator record")
	}
	b := new(bytes.Buffer)
	put := func(v any) { _ = binary.Write(b, binary.BigEndian, v) }
	field := func(v string) { put(uint16(len(v))); b.WriteString(v) }
	put(operatorMagic)
	put(operatorVersion)
	b.Write(r.Policy.Source[:])
	field(operatorDomain)
	field(r.Claim.Expr)
	field(r.Claim.Verdict)
	field(r.Claim.Witness)
	field(r.ExpectedVerdict)
	field(r.ExpectedWitness)
	put(r.Status)
	b.Write(r.Policy.Reference[:])
	b.Write(r.Policy.Anchor[:])
	field(trainingLicense)
	crc := crc32.ChecksumIEEE(b.Bytes())
	sha := sha256.Sum256(b.Bytes())
	put(crc)
	b.Write(sha[:])
	if b.Len() > operatorFrameMax {
		return nil, fmt.Errorf("operator record exceeds frame bound")
	}
	return b.Bytes(), nil
}
func unmarshalOperator(data []byte) (operatorRecord, error) {
	var r operatorRecord
	bad := fmt.Errorf("invalid operator frame")
	if len(data) < v2ChecksumLen+6 || len(data) > operatorFrameMax {
		return r, bad
	}
	body := data[:len(data)-v2ChecksumLen]
	h := sha256.Sum256(body)
	if !bytes.Equal(h[:], data[len(data)-32:]) || binary.BigEndian.Uint32(data[len(body):]) != crc32.ChecksumIEEE(body) {
		return r, bad
	}
	b := bytes.NewReader(body)
	read := func(v any) bool { return binary.Read(b, binary.BigEndian, v) == nil }
	raw := func(v []byte) bool { _, e := io.ReadFull(b, v); return e == nil }
	field := func(max int) (string, bool) {
		var n uint16
		if !read(&n) || int(n) > max || int(n) > b.Len() {
			return "", false
		}
		x := make([]byte, n)
		if !raw(x) {
			return "", false
		}
		return string(x), true
	}
	want := func(v string) bool { s, ok := field(len(v)); return ok && s == v }
	var magic uint32
	var version uint16
	var ok bool
	if !read(&magic) || magic != operatorMagic || !read(&version) || version != operatorVersion || !raw(r.Policy.Source[:]) || !want(operatorDomain) {
		return r, bad
	}
	if r.Claim.Expr, ok = field(operatorExprMax); !ok {
		return r, bad
	}
	if r.Claim.Verdict, ok = field(5); !ok {
		return r, bad
	}
	if r.Claim.Witness, ok = field(operatorWitnessMax); !ok {
		return r, bad
	}
	if r.ExpectedVerdict, ok = field(5); !ok {
		return r, bad
	}
	if r.ExpectedWitness, ok = field(operatorWitnessMax); !ok {
		return r, bad
	}
	if !read(&r.Status) || !raw(r.Policy.Reference[:]) || !raw(r.Policy.Anchor[:]) || !want(trainingLicense) || b.Len() != 0 || !operatorRecordValid(r) {
		return r, bad
	}
	// The body is entirely canonical, including field lengths, predicate
	// schema, witness and verdict/status. Re-encode to reject alternate forms.
	canonical, e := marshalOperator(r)
	if e != nil || !bytes.Equal(canonical, data) {
		return r, bad
	}
	return r, nil
}

func admitOperator(raw []byte, p trainingPolicy, ref map[string]operatorClaim) ([][]byte, [][]byte, trainingReport, error) {
	var good, negative [][]byte
	var report trainingReport
	seen := map[[32]byte]bool{}
	err := trainingLines(raw, func(line string) error {
		c, ok := parseOperatorClaim(line)
		if !ok {
			report.Malformed++
			return nil
		}
		expected, ok := ref[c.Expr]
		if !ok {
			report.Unqualified++
			return nil
		}
		r := operatorRecord{Policy: p, Claim: c, ExpectedVerdict: expected.Verdict, ExpectedWitness: expected.Witness, Status: trainingEqual}
		if c != expected {
			r.Status = trainingMismatch
		}
		f, e := marshalOperator(r)
		if e != nil {
			return e
		}
		var d [32]byte
		copy(d[:], f[len(f)-32:])
		if seen[d] {
			report.Duplicate++
			return nil
		}
		seen[d] = true
		if r.Status == trainingEqual {
			good = append(good, f)
			report.Positive++
		} else {
			negative = append(negative, f)
			report.Negative++
		}
		return nil
	})
	less := func(a, b []byte) bool { return bytes.Compare(a[len(a)-32:], b[len(b)-32:]) < 0 }
	sort.Slice(good, func(i, j int) bool { return less(good[i], good[j]) })
	sort.Slice(negative, func(i, j int) bool { return less(negative[i], negative[j]) })
	return good, negative, report, err
}

func walkOperatorStream(data []byte, p trainingPolicy, ref map[string]operatorClaim, status byte, visit func(operatorRecord, []byte) error) (int, error) {
	if len(data) > trainingMaxBytes {
		return 0, fmt.Errorf("operator stream byte bound")
	}
	b := bytes.NewReader(data)
	var prev []byte
	n := 0
	for b.Len() > 0 {
		n++
		if n > trainingMaxRows {
			return n, fmt.Errorf("operator stream row bound")
		}
		var size uint32
		if binary.Read(b, binary.BigEndian, &size) != nil || size > operatorFrameMax || size < 32 || uint64(size) > uint64(b.Len()) {
			return n, fmt.Errorf("operator stream frame length")
		}
		frame := make([]byte, size)
		if _, e := io.ReadFull(b, frame); e != nil {
			return n, e
		}
		r, e := unmarshalOperator(frame)
		want, ok := ref[r.Claim.Expr]
		if e != nil || r.Policy != p || r.Status != status || !ok || r.ExpectedVerdict != want.Verdict || r.ExpectedWitness != want.Witness {
			return n, fmt.Errorf("operator frame not bound to trusted reference")
		}
		d := frame[len(frame)-32:]
		if prev != nil && bytes.Compare(prev, d) >= 0 {
			return n, fmt.Errorf("operator stream duplicate or unsorted")
		}
		prev = d
		if visit != nil {
			if e := visit(r, d); e != nil {
				return n, e
			}
		}
	}
	return n, nil
}

func runOperator(args []string, mode string) error {
	if len(args) != 6 {
		return fmt.Errorf("usage: --operator-admit POLICY POLICY_SHA256 SOURCE_MANIFEST EXPECTED.tsv CANDIDATES.tsv NEW_DIR (or --operator-check with POSITIVE NEGATIVE in the last two slots)")
	}
	anchor, ok := trainingDigest(args[1])
	if !ok {
		return fmt.Errorf("invalid trusted anchor")
	}
	raw, e := trainingRead(args[0])
	if e != nil {
		return e
	}
	source, e := trainingRead(args[2])
	if e != nil {
		return e
	}
	expected, e := trainingRead(args[3])
	if e != nil {
		return e
	}
	p, e := parseTrainingPolicy(raw, anchor, sha256.Sum256(source), sha256.Sum256(expected))
	if e != nil {
		return e
	}
	ref, e := parseOperatorReference(expected)
	if e != nil {
		return e
	}
	if mode == "--operator-check" {
		for i, status := range []byte{trainingEqual, trainingMismatch} {
			data, e := trainingRead(args[4+i])
			if e != nil {
				return e
			}
			n, e := walkOperatorStream(data, p, ref, status, nil)
			if e != nil {
				return e
			}
			fmt.Printf("STREAM_%d_VERIFIED\t%d\n", i+1, n)
		}
		return nil
	}
	if mode != "--operator-admit" {
		return fmt.Errorf("invalid operator mode")
	}
	candidate, e := trainingRead(args[4])
	if e != nil {
		return e
	}
	good, neg, report, e := admitOperator(candidate, p, ref)
	if e != nil {
		return e
	}
	g, n := trainingStream(good), trainingStream(neg)
	var q, m bytes.Buffer
	if _, e = walkOperatorStream(g, p, ref, trainingEqual, func(r operatorRecord, d []byte) error {
		_, err := fmt.Fprintf(&q, "%s\t%s\t%s\t%x\n", r.Claim.Expr, r.Claim.Verdict, r.Claim.Witness, d)
		return err
	}); e != nil {
		return e
	}
	if _, e = walkOperatorStream(n, p, ref, trainingMismatch, func(r operatorRecord, d []byte) error {
		_, err := fmt.Fprintf(&m, "%s\t%s\t%s\t%s\t%s\t%x\n", r.Claim.Expr, r.Claim.Verdict, r.Claim.Witness, r.ExpectedVerdict, r.ExpectedWitness, d)
		return err
	}); e != nil {
		return e
	}
	if e = os.Mkdir(args[5], 0700); e != nil {
		return e
	}
	complete := false
	defer func() {
		if !complete {
			_ = os.RemoveAll(args[5])
		}
	}()
	ledger := fmt.Sprintf("POSITIVE\t%d\nCOUNTEREXAMPLES\t%d\nDUPLICATE\t%d\nMALFORMED\t%d\nUNAUTHORIZED\t%d\nUNQUALIFIED\t%d\nPOSITIVE_SHA256\t%x\nCOUNTEREXAMPLES_SHA256\t%x\nQUALIFIED_SHA256\t%x\nMISMATCHES_SHA256\t%x\n", report.Positive, report.Negative, report.Duplicate, report.Malformed, report.Unauthorized, report.Unqualified, sha256.Sum256(g), sha256.Sum256(n), sha256.Sum256(q.Bytes()), sha256.Sum256(m.Bytes()))
	for _, v := range []struct {
		name string
		data []byte
	}{
		{"positive.bin", g}, {"counterexamples.bin", n}, {"qualified.tsv", q.Bytes()}, {"mismatches.tsv", m.Bytes()}, {"admission.tsv", []byte(ledger)},
	} {
		if e = os.WriteFile(filepath.Join(args[5], v.name), v.data, 0600); e != nil {
			return e
		}
	}
	complete = true
	fmt.Print(ledger)
	return nil
}
