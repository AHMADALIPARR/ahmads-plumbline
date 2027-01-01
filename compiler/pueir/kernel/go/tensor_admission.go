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
	"math/big"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
)

const (
	tensorMagic       uint32 = 0x544e535f // TNS_
	tensorVersion     uint16 = 1
	tensorMaxValue           = 8192
	tensorMaxFrame           = 32768
	tensorMaxElements        = 256
)

type tensorClaim struct {
	Domain, Shape, Type, Operator, Input, Output, Mode, Bound, Signature, Backend, Provenance string
}
type tensorRecord struct {
	Policy           trainingPolicy
	Claim, Reference tensorClaim
	Status           byte
}
type tensorSources map[string]map[string]bool

// Signature is the independently pinned versioned fixture/operator identity,
// not an extensional signature proving global equivalence of operators.
type tensorKey [8]string

func tensorIdentifier(s string) bool {
	if len(s) == 0 || len(s) > 128 {
		return false
	}
	for _, b := range []byte(s) {
		if !(b >= 'a' && b <= 'z' || b >= 'A' && b <= 'Z' || b >= '0' && b <= '9' || b == '-' || b == '_') {
			return false
		}
	}
	return true
}
func tensorDigits(s string) bool {
	if len(s) == 0 || (len(s) > 1 && s[0] == '0') {
		return false
	}
	for _, b := range []byte(s) {
		if b < '0' || b > '9' {
			return false
		}
	}
	return true
}
func tensorNumber(s string) (*big.Rat, bool) {
	if len(s) == 0 || len(s) > 80 {
		return nil, false
	}
	t := strings.TrimPrefix(s, "-")
	if strings.Count(t, "/") == 1 {
		p := strings.Split(t, "/")
		if !tensorDigits(p[0]) || !tensorDigits(p[1]) || p[1] == "0" {
			return nil, false
		}
	} else if strings.Count(t, ".") == 1 {
		p := strings.Split(t, ".")
		if !tensorDigits(p[0]) || len(p[1]) == 0 {
			return nil, false
		}
		for _, b := range []byte(p[1]) {
			if b < '0' || b > '9' {
				return nil, false
			}
		}
	} else if !tensorDigits(t) {
		return nil, false
	}
	q, ok := new(big.Rat).SetString(s)
	return q, ok
}
func tensorShape(s string) (int, bool) {
	if s == "scalar" {
		return 1, true
	}
	dims := strings.Split(s, ",")
	if len(dims) > 8 {
		return 0, false
	}
	size := 1
	for _, d := range dims {
		n, e := strconv.ParseUint(d, 10, 16)
		if e != nil || n == 0 || n > tensorMaxElements || strconv.FormatUint(n, 10) != d || size > tensorMaxElements/int(n) {
			return 0, false
		}
		size *= int(n)
	}
	return size, true
}
func tensorInput(s string) (string, bool) {
	if len(s) == 0 || len(s) > tensorMaxValue {
		return "", false
	}
	head := s[0]
	if (head >= 'A' && head <= 'Z') || (head >= 'a' && head <= 'z') || head == '_' {
		return s, tensorIdentifier(s)
	}
	var canonical []string
	for _, v := range strings.Split(s, ",") {
		parts := strings.Split(v, ":")
		if len(parts) > 2 {
			return "", false
		}
		for i, p := range parts {
			q, ok := tensorNumber(p)
			if !ok {
				return "", false
			}
			parts[i] = q.RatString()
			if len(parts[i]) > 80 {
				return "", false
			}
		}
		canonical = append(canonical, strings.Join(parts, ":"))
	}
	out := strings.Join(canonical, ",")
	return out, len(out) <= tensorMaxValue
}
func tensorValues(s, typ string, n int) ([]*big.Rat, bool) {
	if len(s) == 0 || len(s) > tensorMaxValue {
		return nil, false
	}
	items := strings.Split(s, ",")
	if len(items) != n {
		return nil, false
	}
	var out []*big.Rat
	for _, x := range items {
		ps := strings.Split(x, ":")
		if typ == "COMPLEX" && len(ps) != 2 || typ != "COMPLEX" && len(ps) != 1 {
			return nil, false
		}
		for _, p := range ps {
			q, ok := tensorNumber(p)
			if !ok {
				return nil, false
			}
			if typ == "BIT" && (p != "0" && p != "1") {
				return nil, false
			}
			if typ == "INT" && (!q.IsInt() || strings.ContainsAny(p, "./")) {
				return nil, false
			}
			out = append(out, q)
		}
	}
	return out, true
}
func (c tensorClaim) key() tensorKey {
	b, _ := tensorNumber(c.Bound)
	return tensorKey{c.Domain, c.Shape, c.Type, c.Operator, c.Input, c.Mode, b.RatString(), c.Signature}
}
func (c tensorClaim) fields() []string {
	return []string{c.Domain, c.Shape, c.Type, c.Operator, c.Input, c.Output, c.Mode, c.Bound, c.Signature, c.Backend, c.Provenance}
}
func (c tensorClaim) text() string { return strings.Join(c.fields(), "\t") }
func tensorParse(line string) (tensorClaim, bool) {
	f := strings.Split(line, "\t")
	if len(f) != 11 {
		return tensorClaim{}, false
	}
	c := tensorClaim{f[0], f[1], f[2], f[3], f[4], f[5], f[6], f[7], f[8], f[9], f[10]}
	n, ok := tensorShape(c.Shape)
	if !ok || (c.Domain != "DEX_APL" && c.Domain != "DEX_QASM" && c.Domain != "SYMBOLIC_TRANSFER") || !tensorIdentifier(c.Operator) || !tensorIdentifier(c.Signature) || !tensorIdentifier(c.Backend) {
		return c, false
	}
	if c.Input, ok = tensorInput(c.Input); !ok {
		return c, false
	}
	switch c.Type {
	case "BIT", "INT", "RATIONAL", "REAL", "COMPLEX":
	default:
		return c, false
	}
	values, ok := tensorValues(c.Output, c.Type, n)
	if !ok {
		return c, false
	}
	b, ok := tensorNumber(c.Bound)
	if !ok || b.Sign() < 0 {
		return c, false
	}
	if c.Mode == "EXACT" {
		if c.Bound != "0" {
			return c, false
		}
	} else if c.Mode == "APPROX" {
		if b.Sign() <= 0 || c.Type == "BIT" || c.Type == "INT" {
			return c, false
		}
	} else {
		return c, false
	}
	if c.Domain == "SYMBOLIC_TRANSFER" && (c.Mode != "EXACT" || (c.Type != "BIT" && c.Type != "INT" && c.Type != "RATIONAL")) {
		return c, false
	}
	var canonical []string
	for i := 0; i < len(values); i++ {
		v := values[i].RatString()
		if len(v) > 80 {
			return c, false
		}
		if c.Type == "COMPLEX" {
			i++
			w := values[i].RatString()
			if len(w) > 80 {
				return c, false
			}
			v += ":" + w
		}
		canonical = append(canonical, v)
	}
	c.Output = strings.Join(canonical, ",")
	c.Bound = b.RatString()
	if len(c.Output) > tensorMaxValue || len(c.Bound) > 80 {
		return c, false
	}
	_, ok = trainingDigest(c.Provenance)
	return c, ok
}
func tensorParseSources(raw []byte) (tensorSources, error) {
	out := tensorSources{}
	e := trainingLines(raw, func(line string) error {
		f := strings.Split(line, "\t")
		if len(f) != 2 || !tensorIdentifier(f[0]) {
			return fmt.Errorf("invalid tensor backend manifest")
		}
		if _, ok := trainingDigest(f[1]); !ok {
			return fmt.Errorf("invalid tensor source digest")
		}
		if out[f[0]] == nil {
			out[f[0]] = map[string]bool{}
		}
		if out[f[0]][f[1]] {
			return fmt.Errorf("duplicate tensor provenance")
		}
		out[f[0]][f[1]] = true
		return nil
	})
	return out, e
}
func tensorAuthorized(s tensorSources, c tensorClaim) bool { return s[c.Backend][c.Provenance] }
func tensorReference(raw []byte, s tensorSources) (map[tensorKey]tensorClaim, error) {
	out := map[tensorKey]tensorClaim{}
	e := trainingLines(raw, func(line string) error {
		c, ok := tensorParse(line)
		if !ok || !tensorAuthorized(s, c) {
			return fmt.Errorf("invalid tensor reference")
		}
		key := c.key()
		if _, exists := out[key]; exists {
			return fmt.Errorf("duplicate or conflicting tensor reference")
		}
		out[key] = c
		return nil
	})
	return out, e
}

// Difference is compared in exact rational arithmetic. Complex bounds are
// per-component absolute bounds, not norm or probability error bounds.
func tensorEqual(c, r tensorClaim) bool {
	n, _ := tensorShape(c.Shape)
	cv, _ := tensorValues(c.Output, c.Type, n)
	rv, _ := tensorValues(r.Output, r.Type, n)
	bound, _ := tensorNumber(r.Bound)
	for i := range cv {
		d := new(big.Rat).Sub(cv[i], rv[i])
		if d.Abs(d).Cmp(bound) > 0 {
			return false
		}
	}
	return true
}
func tensorValid(r tensorRecord) bool {
	c, cok := tensorParse(r.Claim.text())
	x, xok := tensorParse(r.Reference.text())
	return cok && xok && c == r.Claim && x == r.Reference && c.key() == x.key() && c.Backend != x.Backend &&
		((r.Status == trainingEqual && tensorEqual(c, x)) || (r.Status == trainingMismatch && !tensorEqual(c, x)))
}
func marshalTensor(r tensorRecord) ([]byte, error) {
	if !tensorValid(r) {
		return nil, fmt.Errorf("invalid tensor record")
	}
	b := new(bytes.Buffer)
	put := func(v any) { _ = binary.Write(b, binary.BigEndian, v) }
	field := func(s string) { put(uint16(len(s))); b.WriteString(s) }
	put(tensorMagic)
	put(tensorVersion)
	b.Write(r.Policy.Source[:])
	b.Write(r.Policy.Reference[:])
	b.Write(r.Policy.Anchor[:])
	field(trainingLicense)
	put(r.Status)
	for _, s := range r.Claim.fields() {
		field(s)
	}
	for _, s := range r.Reference.fields() {
		field(s)
	}
	crc := crc32.ChecksumIEEE(b.Bytes())
	digest := sha256.Sum256(b.Bytes())
	put(crc)
	b.Write(digest[:])
	if b.Len() > tensorMaxFrame {
		return nil, fmt.Errorf("tensor frame bound")
	}
	return b.Bytes(), nil
}
func unmarshalTensor(data []byte) (tensorRecord, error) {
	var r tensorRecord
	bad := fmt.Errorf("invalid tensor frame")
	if len(data) < v2ChecksumLen+6 || len(data) > tensorMaxFrame {
		return r, bad
	}
	body := data[:len(data)-v2ChecksumLen]
	digest := sha256.Sum256(body)
	if !bytes.Equal(digest[:], data[len(data)-32:]) || binary.BigEndian.Uint32(data[len(body):]) != crc32.ChecksumIEEE(body) {
		return r, bad
	}
	b := bytes.NewReader(body)
	get := func(v any) bool { return binary.Read(b, binary.BigEndian, v) == nil }
	raw := func(v []byte) bool { _, e := io.ReadFull(b, v); return e == nil }
	field := func() (string, bool) {
		var n uint16
		if !get(&n) || int(n) > tensorMaxValue || int(n) > b.Len() {
			return "", false
		}
		p := make([]byte, n)
		if !raw(p) {
			return "", false
		}
		return string(p), true
	}
	var magic uint32
	var version uint16
	if !get(&magic) || magic != tensorMagic || !get(&version) || version != tensorVersion || !raw(r.Policy.Source[:]) || !raw(r.Policy.Reference[:]) || !raw(r.Policy.Anchor[:]) {
		return r, bad
	}
	lic, ok := field()
	if !ok || lic != trainingLicense || !get(&r.Status) {
		return r, bad
	}
	claim := func() (tensorClaim, bool) {
		a := make([]string, 11)
		for i := range a {
			var ok bool
			a[i], ok = field()
			if !ok {
				return tensorClaim{}, false
			}
		}
		return tensorParse(strings.Join(a, "\t"))
	}
	if r.Claim, ok = claim(); !ok {
		return r, bad
	}
	if r.Reference, ok = claim(); !ok || b.Len() != 0 || !tensorValid(r) {
		return r, bad
	}
	canonical, e := marshalTensor(r)
	if e != nil || !bytes.Equal(canonical, data) {
		return r, bad
	}
	return r, nil
}
func admitTensor(raw []byte, p trainingPolicy, refs map[tensorKey]tensorClaim, s tensorSources) ([][]byte, [][]byte, trainingReport, error) {
	var good, neg [][]byte
	var report trainingReport
	seen := map[[32]byte]bool{}
	positiveByKey := map[tensorKey][]byte{}
	e := trainingLines(raw, func(line string) error {
		c, ok := tensorParse(line)
		if !ok {
			report.Malformed++
			return nil
		}
		if !tensorAuthorized(s, c) {
			report.Unauthorized++
			return nil
		}
		ref, ok := refs[c.key()]
		if !ok || ref.Backend == c.Backend {
			report.Unqualified++
			return nil
		}
		r := tensorRecord{p, c, ref, trainingEqual}
		if !tensorEqual(c, ref) {
			r.Status = trainingMismatch
		}
		frame, e := marshalTensor(r)
		if e != nil {
			return e
		}
		var digest [32]byte
		copy(digest[:], frame[len(frame)-32:])
		if seen[digest] {
			report.Duplicate++
			return nil
		}
		seen[digest] = true
		if r.Status == trainingEqual {
			key := c.key()
			if old, exists := positiveByKey[key]; exists {
				report.Duplicate++
				if bytes.Compare(frame[len(frame)-32:], old[len(old)-32:]) < 0 {
					positiveByKey[key] = frame
				}
				return nil
			}
			positiveByKey[key] = frame
			report.Positive++
		} else {
			neg = append(neg, frame)
			report.Negative++
		}
		return nil
	})
	// A fixture contributes at most one admitted positive record. Distinct in-bound
	// approximations are not additional knowledge. Raw candidate shards retain all observations.
	for _, frame := range positiveByKey {
		good = append(good, frame)
	}
	less := func(a, b []byte) bool { return bytes.Compare(a[len(a)-32:], b[len(b)-32:]) < 0 }
	sort.Slice(good, func(i, j int) bool { return less(good[i], good[j]) })
	sort.Slice(neg, func(i, j int) bool { return less(neg[i], neg[j]) })
	return good, neg, report, e
}
func walkTensor(data []byte, p trainingPolicy, refs map[tensorKey]tensorClaim, s tensorSources, status byte, visit func(tensorRecord, []byte) error) (int, error) {
	if len(data) > trainingMaxBytes {
		return 0, fmt.Errorf("tensor stream byte bound")
	}
	b := bytes.NewReader(data)
	var prev []byte
	positiveKeys := map[tensorKey]bool{}
	n := 0
	for b.Len() > 0 {
		n++
		var size uint32
		if n > trainingMaxRows || binary.Read(b, binary.BigEndian, &size) != nil || size < 32 || size > tensorMaxFrame || uint64(size) > uint64(b.Len()) {
			return n, fmt.Errorf("tensor stream frame length")
		}
		frame := make([]byte, size)
		if _, e := io.ReadFull(b, frame); e != nil {
			return n, e
		}
		r, e := unmarshalTensor(frame)
		if e != nil {
			return n, e
		}
		ref, ok := refs[r.Claim.key()]
		if !ok || r.Reference != ref || r.Policy != p || r.Status != status || !tensorAuthorized(s, r.Claim) {
			return n, fmt.Errorf("tensor record reference binding")
		}
		if status == trainingEqual {
			key := r.Claim.key()
			if positiveKeys[key] {
				return n, fmt.Errorf("duplicate positive tensor fixture")
			}
			positiveKeys[key] = true
		}
		d := frame[len(frame)-32:]
		if prev != nil && bytes.Compare(prev, d) >= 0 {
			return n, fmt.Errorf("tensor stream duplicate or unsorted")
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
func runTensor(args []string, mode string) error {
	if len(args) != 6 {
		return fmt.Errorf("usage: --tensor-admit POLICY ANCHOR SOURCES EXPECTED CANDIDATES NEW_DIR or --tensor-check POLICY ANCHOR SOURCES EXPECTED POSITIVE NEGATIVE")
	}
	anchor, ok := trainingDigest(args[1])
	if !ok {
		return fmt.Errorf("invalid trusted anchor")
	}
	policy, e := trainingRead(args[0])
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
	p, e := parseTrainingPolicy(policy, anchor, sha256.Sum256(source), sha256.Sum256(expected))
	if e != nil {
		return e
	}
	s, e := tensorParseSources(source)
	if e != nil {
		return e
	}
	refs, e := tensorReference(expected, s)
	if e != nil {
		return e
	}
	if mode == "--tensor-check" {
		for i, status := range []byte{trainingEqual, trainingMismatch} {
			data, e := trainingRead(args[4+i])
			if e != nil {
				return e
			}
			n, e := walkTensor(data, p, refs, s, status, nil)
			if e != nil {
				return e
			}
			fmt.Printf("STREAM_%d_VERIFIED\t%d\n", i+1, n)
		}
		return nil
	}
	if mode != "--tensor-admit" {
		return fmt.Errorf("invalid tensor mode")
	}
	data, e := trainingRead(args[4])
	if e != nil {
		return e
	}
	good, neg, report, e := admitTensor(data, p, refs, s)
	if e != nil {
		return e
	}
	g, n := trainingStream(good), trainingStream(neg)
	var q, m bytes.Buffer
	if _, e = walkTensor(g, p, refs, s, trainingEqual, func(r tensorRecord, d []byte) error { _, e := fmt.Fprintf(&q, "%s\t%x\n", r.Claim.text(), d); return e }); e != nil {
		return e
	}
	if _, e = walkTensor(n, p, refs, s, trainingMismatch, func(r tensorRecord, d []byte) error {
		_, e := fmt.Fprintf(&m, "%s\t%s\t%s\t%s\t%x\n", r.Claim.text(), r.Reference.Output, r.Reference.Backend, r.Reference.Provenance, d)
		return e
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
	}{{"positive.bin", g}, {"counterexamples.bin", n}, {"qualified.tsv", q.Bytes()}, {"mismatches.tsv", m.Bytes()}, {"admission.tsv", []byte(ledger)}} {
		if e = os.WriteFile(filepath.Join(args[5], v.name), v.data, 0600); e != nil {
			return e
		}
	}
	complete = true
	fmt.Print(ledger)
	return nil
}
