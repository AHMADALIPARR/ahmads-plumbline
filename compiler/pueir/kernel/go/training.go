// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
package main

import (
	"bufio"
	"bytes"
	"crypto/sha256"
	"encoding/binary"
	"encoding/hex"
	"fmt"
	"hash/crc32"
	"io"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
)

const (
	trainingMagic           uint32 = 0x54524e5f // TRN_, distinct from QIP_
	trainingVersion         uint16 = 1
	trainingMaxCells               = 8192
	trainingMaxRows                = 16384
	trainingMaxBytes               = 64 << 20
	trainingLicense                = "OPAQUE_INTERNAL_RESEARCH"
	trainingDomain                 = "ECA_RING"
	trainingNativeOrigin    byte   = 1
	trainingSyntheticOrigin byte   = 2
	trainingNativeToken            = "NATIVE_CANDIDATE"
	trainingSyntheticToken         = "SYNTHETIC_CONTROL"
	trainingEqual           byte   = 1
	trainingMismatch        byte   = 2
)

type trainingKey struct {
	Rule    uint8
	Initial string
}
type trainingPolicy struct{ Source, Reference, Anchor [32]byte }
type trainingRecord struct {
	Policy           trainingPolicy
	Key              trainingKey
	Result, Expected string
	Status, Origin   byte
}
type trainingReport struct{ Positive, Negative, Duplicate, Malformed, Unauthorized, Unqualified int }

func trainingDigest(s string) ([32]byte, bool) {
	var d [32]byte
	if len(s) != 64 || strings.ToLower(s) != s {
		return d, false
	}
	b, e := hex.DecodeString(s)
	if e != nil {
		return d, false
	}
	copy(d[:], b)
	return d, true
}
func trainingBits(s string) bool {
	if len(s) == 0 || len(s) > trainingMaxCells {
		return false
	}
	for i := range s {
		if s[i] != '0' && s[i] != '1' {
			return false
		}
	}
	return true
}
func trainingRule(s string) (uint8, bool) {
	n, e := strconv.ParseUint(s, 10, 8)
	return uint8(n), e == nil && strconv.FormatUint(n, 10) == s
}
func trainingRead(path string) ([]byte, error) {
	f, e := os.Open(path)
	if e != nil {
		return nil, e
	}
	defer f.Close()
	b, e := io.ReadAll(io.LimitReader(f, trainingMaxBytes+1))
	if e != nil {
		return nil, e
	}
	if len(b) > trainingMaxBytes {
		return nil, fmt.Errorf("training shard exceeds byte bound")
	}
	return b, nil
}
func trainingLines(data []byte, use func(string) error) error {
	if len(data) == 0 || data[len(data)-1] != '\n' {
		return fmt.Errorf("expected nonempty LF-terminated TSV")
	}
	sc := bufio.NewScanner(bytes.NewReader(data))
	sc.Buffer(make([]byte, 4096), 3*trainingMaxCells+512)
	n := 0
	for sc.Scan() {
		n++
		if n > trainingMaxRows {
			return fmt.Errorf("training shard exceeds row bound")
		}
		// ScanLines silently removes CR, so enforce canonical LF separately below.
		if e := use(sc.Text()); e != nil {
			return e
		}
	}
	if bytes.ContainsRune(data, '\r') {
		return fmt.Errorf("CR is not canonical TSV")
	}
	return sc.Err()
}

// Policy is an operator-pinned datum, not a caller-provided verification flag.
// The separate trusted anchor must come from outside the candidate stream.
func parseTrainingPolicy(raw []byte, anchor, source, reference [32]byte) (trainingPolicy, error) {
	p := trainingPolicy{Source: source, Reference: reference, Anchor: anchor}
	expected := fmt.Sprintf("TRAINING_POLICY_V1\t%x\t%x\t%s\n", source, reference, trainingLicense)
	if sha256.Sum256(raw) != anchor || !bytes.Equal(raw, []byte(expected)) {
		return p, fmt.Errorf("policy, source manifest or reference digest mismatch")
	}
	return p, nil
}
func parseTrainingReference(raw []byte) (map[trainingKey]string, error) {
	out := map[trainingKey]string{}
	e := trainingLines(raw, func(line string) error {
		f := strings.Split(line, "\t")
		if len(f) != 3 {
			return fmt.Errorf("reference schema")
		}
		r, ok := trainingRule(f[0])
		if !ok || !trainingBits(f[1]) || !trainingBits(f[2]) || len(f[1]) != len(f[2]) {
			return fmt.Errorf("invalid reference")
		}
		key := trainingKey{r, f[1]}
		if v, exists := out[key]; exists && v != f[2] {
			return fmt.Errorf("reference conflict")
		}
		out[key] = f[2]
		return nil
	})
	return out, e
}
func trainingExpression(rule uint8) string {
	// The existing PUEIR S-expression printer supplies the canonical form.
	s, _ := ParseSExpr(fmt.Sprintf("(eca-step %d)", rule))
	return s.String()
}
func packTrainingBits(s string) []byte {
	b := make([]byte, (len(s)+7)/8)
	for i := range s {
		if s[i] == '1' {
			b[i/8] |= 1 << uint(7-i%8)
		}
	}
	return b
}
func unpackTrainingBits(b []byte, n int) string {
	s := make([]byte, n)
	for i := range s {
		s[i] = '0' + ((b[i/8] >> uint(7-i%8)) & 1)
	}
	return string(s)
}
func trainingProvenance(origin byte) string {
	if origin == trainingNativeOrigin {
		return "SBCL_CANDIDATE/HASKELL_CA_TRACE"
	}
	if origin == trainingSyntheticOrigin {
		return "SYNTHETIC_CONTROL/HASKELL_CA_TRACE"
	}
	return ""
}
func trainingValid(r trainingRecord) bool {
	if trainingProvenance(r.Origin) == "" {
		return false
	}
	if !trainingBits(r.Key.Initial) || !trainingBits(r.Result) || !trainingBits(r.Expected) || len(r.Key.Initial) != len(r.Result) || len(r.Result) != len(r.Expected) {
		return false
	}
	return (r.Status == trainingEqual && r.Origin == trainingNativeOrigin && r.Result == r.Expected) || (r.Status == trainingMismatch && r.Result != r.Expected)
}

// Same big-endian length/checksum convention as PUEIR V2; distinct record tag.
func marshalTraining(r trainingRecord) ([]byte, error) {
	if !trainingValid(r) {
		return nil, fmt.Errorf("invalid training record")
	}
	b := new(bytes.Buffer)
	put := func(v any) { _ = binary.Write(b, binary.BigEndian, v) }
	field := func(s string) { put(uint16(len(s))); b.WriteString(s) }
	put(trainingMagic)
	put(trainingVersion)
	b.Write(r.Policy.Source[:])
	field(trainingDomain)
	field(trainingExpression(r.Key.Rule))
	put(uint16(len(r.Key.Initial)))
	b.Write(packTrainingBits(r.Key.Initial))
	put(r.Key.Rule)
	b.Write(packTrainingBits(r.Result))
	b.Write(packTrainingBits(r.Expected))
	put(r.Status)
	put(r.Origin)
	field(trainingProvenance(r.Origin))
	b.Write(r.Policy.Reference[:])
	b.Write(r.Policy.Anchor[:])
	field(trainingLicense)
	crc := crc32.ChecksumIEEE(b.Bytes())
	sha := sha256.Sum256(b.Bytes())
	put(crc)
	b.Write(sha[:])
	return b.Bytes(), nil
}
func unmarshalTraining(data []byte) (trainingRecord, error) {
	var r trainingRecord
	bad := fmt.Errorf("invalid training frame")
	if len(data) < v2ChecksumLen+6 || len(data) > 3*(trainingMaxCells/8)+512 {
		return r, bad
	}
	body := data[:len(data)-v2ChecksumLen]
	sha := sha256.Sum256(body)
	if !bytes.Equal(sha[:], data[len(data)-32:]) || binary.BigEndian.Uint32(data[len(body):]) != crc32.ChecksumIEEE(body) {
		return r, bad
	}
	b := bytes.NewReader(body)
	read := func(v any) bool { return binary.Read(b, binary.BigEndian, v) == nil }
	raw := func(v []byte) bool { _, e := io.ReadFull(b, v); return e == nil }
	field := func(want string) bool {
		var n uint16
		if !read(&n) || int(n) != len(want) {
			return false
		}
		x := make([]byte, n)
		return raw(x) && string(x) == want
	}
	var magic uint32
	var version, n, exprLen uint16
	if !read(&magic) || !read(&version) || magic != trainingMagic || version != trainingVersion || !raw(r.Policy.Source[:]) || !field(trainingDomain) || !read(&exprLen) || exprLen > 32 {
		return r, bad
	}
	expr := make([]byte, exprLen)
	if !raw(expr) || !read(&n) || n == 0 || n > trainingMaxCells {
		return r, bad
	}
	state := func() (string, bool) {
		v := make([]byte, (int(n)+7)/8)
		if !raw(v) {
			return "", false
		}
		s := unpackTrainingBits(v, int(n))
		return s, bytes.Equal(v, packTrainingBits(s))
	}
	var ok bool
	if r.Key.Initial, ok = state(); !ok {
		return r, bad
	}
	if !read(&r.Key.Rule) || string(expr) != trainingExpression(r.Key.Rule) {
		return r, bad
	}
	if r.Result, ok = state(); !ok {
		return r, bad
	}
	if r.Expected, ok = state(); !ok {
		return r, bad
	}
	if !read(&r.Status) || !read(&r.Origin) || !field(trainingProvenance(r.Origin)) || !raw(r.Policy.Reference[:]) || !raw(r.Policy.Anchor[:]) || !field(trainingLicense) || b.Len() != 0 || !trainingValid(r) {
		return r, bad
	}
	return r, nil
}

// Duplicate identity is complete canonical record bytes. Different observed
// results remain distinct negative evidence. Origin is a supplied class;
// equality/mismatch is determined independently, never supplied by a caller.
func admitTraining(raw []byte, p trainingPolicy, ref map[trainingKey]string) ([][]byte, [][]byte, trainingReport, error) {
	var good, negative [][]byte
	var report trainingReport
	seen := map[[32]byte]bool{}
	e := trainingLines(raw, func(line string) error {
		f := strings.Split(line, "\t")
		if len(f) != 6 {
			report.Malformed++
			return nil
		}
		d, ok := trainingDigest(f[0])
		if !ok {
			report.Malformed++
			return nil
		}
		if d != p.Source || f[1] != trainingLicense {
			report.Unauthorized++
			return nil
		}
		rule, ok := trainingRule(f[2])
		if !ok || !trainingBits(f[3]) || !trainingBits(f[4]) || len(f[3]) != len(f[4]) {
			report.Malformed++
			return nil
		}
		key := trainingKey{rule, f[3]}
		want, ok := ref[key]
		if !ok {
			report.Unqualified++
			return nil
		}
		origin := trainingNativeOrigin
		switch f[5] {
		case trainingNativeToken:
		case trainingSyntheticToken:
			origin = trainingSyntheticOrigin
		default:
			report.Malformed++
			return nil
		}
		if origin == trainingSyntheticOrigin && f[4] == want {
			report.Unqualified++
			return nil
		}
		r := trainingRecord{Policy: p, Key: key, Result: f[4], Expected: want, Status: trainingEqual, Origin: origin}
		if r.Result != r.Expected {
			r.Status = trainingMismatch
		}
		frame, err := marshalTraining(r)
		if err != nil {
			return err
		}
		var digest [32]byte
		copy(digest[:], frame[len(frame)-32:])
		if seen[digest] {
			report.Duplicate++
			return nil
		}
		seen[digest] = true
		if r.Status == trainingEqual {
			good = append(good, frame)
			report.Positive++
		} else {
			negative = append(negative, frame)
			report.Negative++
		}
		return nil
	})
	less := func(a, b []byte) bool { return bytes.Compare(a[len(a)-32:], b[len(b)-32:]) < 0 }
	sort.Slice(good, func(i, j int) bool { return less(good[i], good[j]) })
	sort.Slice(negative, func(i, j int) bool { return less(negative[i], negative[j]) })
	return good, negative, report, e
}
func trainingStream(frames [][]byte) []byte {
	b := new(bytes.Buffer)
	for _, f := range frames {
		_ = binary.Write(b, binary.BigEndian, uint32(len(f)))
		b.Write(f)
	}
	return b.Bytes()
}
func checkTrainingStream(data []byte, p trainingPolicy, ref map[trainingKey]string, status byte) (int, error) {
	return walkTrainingStream(data, p, ref, status, nil)
}

func walkTrainingStream(data []byte, p trainingPolicy, ref map[trainingKey]string, status byte, visit func(trainingRecord, []byte) error) (int, error) {
	b := bytes.NewReader(data)
	var prev []byte
	n := 0
	for b.Len() > 0 {
		n++
		if n > trainingMaxRows {
			return n, fmt.Errorf("row bound")
		}
		var size uint32
		if binary.Read(b, binary.BigEndian, &size) != nil || size > 3*(trainingMaxCells/8)+512 || size < 32 || uint64(size) > uint64(b.Len()) {
			return n, fmt.Errorf("frame length")
		}
		frame := make([]byte, size)
		if _, e := io.ReadFull(b, frame); e != nil {
			return n, e
		}
		r, e := unmarshalTraining(frame)
		want, ok := ref[r.Key]
		if e != nil || r.Policy != p || r.Status != status || !ok || want != r.Expected {
			return n, fmt.Errorf("frame not bound to trusted reference")
		}
		d := frame[len(frame)-32:]
		if prev != nil && bytes.Compare(prev, d) >= 0 {
			return n, fmt.Errorf("duplicate or unsorted frame")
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

func runTraining(args []string, mode string) error {
	// policy anchor, source manifest, expected reference and output location
	// are selected by the trusted invoker. The candidate cannot set them.
	if len(args) != 6 {
		return fmt.Errorf("usage: --training-admit POLICY POLICY_SHA256 SOURCE_MANIFEST EXPECTED.tsv CANDIDATES.tsv NEW_DIR (or --training-check / --training-export / --training-export-negative with POSITIVE NEGATIVE in the last two slots)")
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
	ref, e := parseTrainingReference(expected)
	if e != nil {
		return e
	}
	if mode != "--training-admit" {
		var streams [2][]byte
		var counts [2]int
		for i, status := range []byte{trainingEqual, trainingMismatch} {
			data, e := trainingRead(args[4+i])
			if e != nil {
				return e
			}
			n, e := checkTrainingStream(data, p, ref, status)
			if e != nil {
				return e
			}
			streams[i] = data
			counts[i] = n
		}
		if mode == "--training-check" {
			for i, n := range counts {
				fmt.Printf("STREAM_%d_VERIFIED\t%d\n", i+1, n)
			}
			return nil
		}
		i := 0
		status := trainingEqual
		label := "REFERENCE_EQUAL"
		if mode == "--training-export-negative" {
			i = 1
			status = trainingMismatch
			label = "REFERENCE_MISMATCH"
		}
		_, e := walkTrainingStream(streams[i], p, ref, status, func(r trainingRecord, d []byte) error {
			_, err := fmt.Printf("%x\t%s\t%s\t%s\t%d\t%s\t%s\t%s\t%s:%x:%x\t%s\t%x\n", r.Policy.Source, trainingDomain, trainingExpression(r.Key.Rule), r.Key.Initial, r.Key.Rule, r.Result, r.Expected, label, trainingProvenance(r.Origin), r.Policy.Reference, r.Policy.Anchor, trainingLicense, d)
			return err
		})
		return e
	}
	candidate, e := trainingRead(args[4])
	if e != nil {
		return e
	}
	good, neg, report, e := admitTraining(candidate, p, ref)
	if e != nil {
		return e
	}
	g, n := trainingStream(good), trainingStream(neg)
	if len(g) > trainingMaxBytes || len(n) > trainingMaxBytes {
		return fmt.Errorf("output shard bound")
	}
	if _, e = checkTrainingStream(g, p, ref, trainingEqual); e != nil {
		return e
	}
	if _, e = checkTrainingStream(n, p, ref, trainingMismatch); e != nil {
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
	for _, v := range []struct {
		name string
		data []byte
	}{{"positive.bin", g}, {"counterexamples.bin", n}} {
		if e = os.WriteFile(filepath.Join(args[5], v.name), v.data, 0600); e != nil {
			return e
		}
	}
	ledger := fmt.Sprintf("POSITIVE\t%d\nCOUNTEREXAMPLES\t%d\nDUPLICATE\t%d\nMALFORMED\t%d\nUNAUTHORIZED\t%d\nUNQUALIFIED\t%d\nPOSITIVE_SHA256\t%x\nCOUNTEREXAMPLES_SHA256\t%x\n", report.Positive, report.Negative, report.Duplicate, report.Malformed, report.Unauthorized, report.Unqualified, sha256.Sum256(g), sha256.Sum256(n))
	if e = os.WriteFile(filepath.Join(args[5], "admission.tsv"), []byte(ledger), 0600); e != nil {
		return e
	}
	complete = true
	fmt.Print(ledger)
	return nil
}
