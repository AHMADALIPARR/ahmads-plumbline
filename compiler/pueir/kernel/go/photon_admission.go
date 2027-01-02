// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
package main

import (
	"bufio"
	"bytes"
	"crypto/sha256"
	"encoding/base64"
	"encoding/binary"
	"fmt"
	"hash/crc32"
	"io"
	"math"
	"math/big"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
)

// PHN_ is a separate typed observation frame, not a circuit or a proof of physics.
// Reuse the PUEIR pinned training policy, bounds, digest and exact number parser.
const photonMagic uint32 = 0x50484e5f
const photonVersion uint16 = 1
const photonStatus = "DEVELOPMENT_KINEMATICS_ONLY"
const photonCertHash = "c21ff06ac880a17ce01fab9618c785cb26482aea745ca0ded7b1a1c9cb66ae93"
const photonPrereg = "e5e88ebb6fd84f022ccbbdc11d2a1a243b66226e5e2b66110465201c9e549c93"
const photonExpr = "(photon-observation (mass-squared (Times 2 pt1 pt2 (Plus (Cosh (Plus eta1 (Times -1 eta2))) (Times -1 (Cos (Plus phi1 (Times -1 phi2))))))) (pt-ratio (Divide pt2 pt1)))"
const photonMeasured byte = 1
const photonSimulated byte = 2

type photonSource struct {
	Raw    string
	F      []string
	Counts [7]uint64
	Kind   byte
}
type photonReference struct {
	Raw string
	F   []string
}
type photonContext struct {
	Policy     trainingPolicy
	Sources    map[string]photonSource
	Refs       map[string]photonReference
	Cert       map[uint64][][2]uint64
	Receipt    map[uint64][]string // full entry identity/stage only for the newly instrumented batch
	ReceiptURL string
	Expr       [32]byte
}
type photonFrame struct {
	Policy                                                        trainingPolicy
	Kind                                                          byte
	Source, Reference, Observation, Status, Expression, SimWeight string
}

func photonUint(s string) (uint64, bool) {
	x, e := strconv.ParseUint(s, 10, 64)
	return x, e == nil && strconv.FormatUint(x, 10) == s
}
func photonNumber(s string) (float64, bool) {
	r, ok := tensorNumber(s)
	if !ok {
		return 0, false
	}
	x, _ := r.Float64()
	return x, !math.IsInf(x, 0) && !math.IsNaN(x)
}
func photonHash(b []byte) string { return fmt.Sprintf("%x", sha256.Sum256(b)) }
func photonOK(v bool, msg string) error {
	if !v {
		return fmt.Errorf("%s", msg)
	}
	return nil
}
func photonKey(ds, run, lumi, event string) string {
	return strings.Join([]string{ds, run, lumi, event}, ":")
}
func photonType(s string) byte {
	if s == "CMS30554" {
		return photonMeasured
	}
	if s == "CMS34121" {
		return photonSimulated
	}
	return 0
}
func photonDOI(k byte) string {
	if k == photonMeasured {
		return "10.7483/OPENDATA.CMS.NNTS.OX28"
	}
	return "10.7483/OPENDATA.CMS.TXRO.K16E"
}
func photonNear(a, b float64) bool { return math.Abs(a-b) <= 1e-9*math.Max(1, math.Abs(b)) }
func photonCert(c photonContext, run, lumi uint64) bool {
	for _, r := range c.Cert[run] {
		if r[0] <= lumi && lumi <= r[1] {
			return true
		}
	}
	return false
}
func photonContextLoad(policy, anchor, sources, refs, cert, receipts string) (photonContext, error) {
	c := photonContext{Sources: map[string]photonSource{}, Refs: map[string]photonReference{}, Cert: map[uint64][][2]uint64{}, Receipt: map[uint64][]string{}}
	a, ok := trainingDigest(anchor)
	if !ok {
		return c, fmt.Errorf("bad anchor")
	}
	pr, e := trainingRead(policy)
	if e != nil {
		return c, e
	}
	sr, e := trainingRead(sources)
	if e != nil {
		return c, e
	}
	rr, e := trainingRead(refs)
	if e != nil {
		return c, e
	}
	c.Policy, e = parseTrainingPolicy(pr, a, sha256.Sum256(sr), sha256.Sum256(rr))
	if e != nil {
		return c, e
	}
	x, e := ParseSExpr(photonExpr)
	if e != nil {
		return c, e
	}
	c.Expr = sha256.Sum256([]byte(x.String()))
	cb, e := trainingRead(cert)
	if e != nil {
		return c, e
	}
	if photonHash(cb) != photonCertHash {
		return c, fmt.Errorf("certification digest")
	}
	e = trainingLines(cb, func(l string) error {
		f := strings.Split(l, "\t")
		if len(f) != 3 {
			return fmt.Errorf("cert schema")
		}
		r, o := photonUint(f[0])
		lo, p := photonUint(f[1])
		hi, q := photonUint(f[2])
		if !o || !p || !q || lo > hi {
			return fmt.Errorf("cert interval")
		}
		c.Cert[r] = append(c.Cert[r], [2]uint64{lo, hi})
		return nil
	})
	if e != nil {
		return c, e
	}
	e = trainingLines(sr, func(l string) error {
		f := strings.Split(l, "\t")
		if len(f) != 16 {
			return fmt.Errorf("source schema")
		}
		k := photonType(f[0])
		if k == 0 || f[1] != photonDOI(k) || !strings.HasPrefix(f[2], "https://opendata.cern.ch/eos/opendata/cms/") || strings.Contains(f[2], "61906161-574B-F749") || strings.Contains(f[2], "26D0475E-BAF1-4D4C") {
			return fmt.Errorf("source identity or reserved holdout")
		}
		if _, ok := c.Sources[f[2]]; ok {
			return fmt.Errorf("source duplicate")
		}
		if len(f[3]) != 16 || !strings.HasPrefix(f[3], "adler32:") {
			return fmt.Errorf("published checksum")
		}
		if _, e := strconv.ParseUint(f[3][8:], 16, 32); e != nil {
			return fmt.Errorf("published checksum")
		}
		size, ok := photonUint(f[4])
		if !ok || size == 0 {
			return fmt.Errorf("source size")
		}
		var cnt [7]uint64
		for i := range cnt {
			n, ok := photonUint(f[i+5])
			if !ok {
				return fmt.Errorf("source count")
			}
			cnt[i] = n
		}
		bound := cnt[0]
		if bound > 50000 {
			bound = 50000
		}
		if cnt[1] != bound || bound == 0 || cnt[1] < cnt[2] || cnt[2] < cnt[3] || cnt[3] < cnt[4] || cnt[4] < cnt[5] || cnt[6] > 128<<20 || cnt[6] > size || cnt[6] == 0 || (k == photonSimulated && cnt[1] != cnt[2]) {
			return fmt.Errorf("source accounting")
		}
		for _, v := range f[12:15] {
			if _, ok := trainingDigest(v); !ok {
				return fmt.Errorf("native source digest")
			}
		}
		if f[15] != "NA" {
			if _, ok := trainingDigest(f[15]); !ok || c.ReceiptURL != "" || k != photonMeasured {
				return fmt.Errorf("receipt manifest")
			}
			c.ReceiptURL = f[2]
		}
		c.Sources[f[2]] = photonSource{l, f, cnt, k}
		return nil
	})
	if e != nil {
		return c, e
	}
	entryKeys := map[string]bool{}
	e = trainingLines(rr, func(l string) error {
		f := strings.Split(l, "\t")
		if len(f) != 17 {
			return fmt.Errorf("reference schema")
		}
		s, ok := c.Sources[f[1]]
		if !ok || s.F[0] != f[0] {
			return fmt.Errorf("reference source")
		}
		for _, v := range f[2:6] {
			if _, ok := photonUint(v); !ok {
				return fmt.Errorf("reference identity")
			}
		}
		if _, ok := trainingDigest(f[6]); !ok {
			return fmt.Errorf("selected row digest")
		}
		for _, v := range f[7:] {
			if _, ok := photonNumber(v); !ok {
				return fmt.Errorf("native reference value")
			}
		}
		entryKey := f[1] + "\t" + f[2]
		if entryKeys[entryKey] {
			return fmt.Errorf("duplicate source entry")
		}
		entryKeys[entryKey] = true
		key := photonKey(f[0], f[3], f[4], f[5])
		if _, ok := c.Refs[key]; ok {
			return fmt.Errorf("reference duplicate")
		}
		c.Refs[key] = photonReference{l, f}
		return nil
	})
	if e != nil {
		return c, e
	}
	// Each selected reference belongs to exactly one of the manifest's selected counts.
	counts := map[string]uint64{}
	for _, r := range c.Refs {
		counts[r.F[1]]++
	}
	for u, s := range c.Sources {
		if counts[u] != s.Counts[5] {
			return c, fmt.Errorf("selected manifest count")
		}
	}
	rb, e := trainingRead(receipts)
	if e != nil {
		return c, e
	}
	if c.ReceiptURL == "" || photonHash(rb) != c.Sources[c.ReceiptURL].F[15] || bytes.ContainsRune(rb, '\r') || len(rb) == 0 || rb[len(rb)-1] != '\n' {
		return c, fmt.Errorf("receipt digest")
	}
	sc := bufio.NewScanner(bytes.NewReader(rb))
	if !sc.Scan() || sc.Text() != "entry\trun\tlumi\tevent\tcertified\ttrigger\tpassing_photons\tmass_GeV\tresult" {
		return c, fmt.Errorf("receipt header")
	}
	seen := map[string]bool{}
	var classes [5]uint64
	var i uint64
	for sc.Scan() {
		f := strings.Split(sc.Text(), "\t")
		if len(f) != 9 || i >= 50000 {
			return c, fmt.Errorf("receipt schema")
		}
		entry, ok := photonUint(f[0])
		run, p := photonUint(f[1])
		lumi, q := photonUint(f[2])
		_, z := photonUint(f[3])
		key := strings.Join(f[1:4], ":")
		if !ok || !p || !q || !z || entry != i || seen[key] {
			return c, fmt.Errorf("receipt identity")
		}
		seen[key] = true
		want := -1
		if !photonCert(c, run, lumi) {
			if f[4] != "0" || f[5] != "NA" || f[6] != "NA" || f[7] != "NA" {
				return c, fmt.Errorf("receipt lumi")
			}
			want = 0
		} else if f[4] != "1" {
			return c, fmt.Errorf("receipt certification")
		} else if f[5] == "0" {
			if f[6] != "NA" || f[7] != "NA" {
				return c, fmt.Errorf("receipt missingness")
			}
			want = 1
		} else if f[5] == "1" {
			n, ok := photonUint(f[6])
			if !ok {
				return c, fmt.Errorf("receipt pair")
			}
			if n < 2 {
				if f[7] != "NA" {
					return c, fmt.Errorf("receipt mass missingness")
				}
				want = 2
			} else if f[7] == "NA" {
				want = 3
			} else {
				m, ok := photonNumber(f[7])
				if !ok {
					return c, fmt.Errorf("receipt mass")
				}
				if m < 150 || m >= 500 {
					want = 3
				} else {
					want = 4
				}
			}
		}
		labels := [5]string{"LUMI_REJECT", "TRIGGER_REJECT", "PAIR_REJECT", "MASS_REJECT", "SELECTED"}
		if want < 0 || f[8] != labels[want] {
			return c, fmt.Errorf("receipt classification")
		}
		classes[want]++
		if want == 4 {
			c.Receipt[i] = f
		}
		i++
	}
	if sc.Err() != nil {
		return c, sc.Err()
	}
	s := c.Sources[c.ReceiptURL]
	v := s.Counts
	if i != v[1] || classes != [5]uint64{v[1] - v[2], v[2] - v[3], v[3] - v[4], v[4] - v[5], v[5]} {
		return c, fmt.Errorf("receipt conservation")
	}
	return c, nil
}
func photonValidate(c photonContext, line string) (photonFrame, string, error) {
	var f photonFrame
	v := strings.Split(line, "\t")
	if len(v) != 23 {
		return f, "", fmt.Errorf("schema")
	}
	k := photonType(v[0])
	s, ok := c.Sources[v[2]]
	if k == 0 || v[1] != "development" || !ok || s.Kind != k {
		return f, "", fmt.Errorf("unapproved source or kind")
	}
	entry, o := photonUint(v[3])
	run, p := photonUint(v[4])
	lumi, q := photonUint(v[5])
	_, z := photonUint(v[6])
	if !o || !p || !q || !z || entry >= s.Counts[1] {
		return f, "", fmt.Errorf("invalid event identity")
	}
	if k == photonMeasured && !photonCert(c, run, lumi) {
		return f, "", fmt.Errorf("uncertified collision")
	}
	var n [13]float64
	for i := range n {
		var ok bool
		n[i], ok = photonNumber(v[7+i])
		if !ok {
			return f, "", fmt.Errorf("missing or invalid measurement")
		}
	}
	pt1, eta1, phi1, err1, pt2, eta2, phi2, err2, cut1, cut2, weight, mass, ratio := n[0], n[1], n[2], n[3], n[4], n[5], n[6], n[7], n[8], n[9], n[10], n[11], n[12]
	goodEta := func(x float64) bool { x = math.Abs(x); return x < 2.5 && !(x > 1.4442 && x < 1.566) }
	if pt1 < pt2 || pt2 < 75 || !goodEta(eta1) || !goodEta(eta2) || math.Abs(phi1) > 3.142 || math.Abs(phi2) > 3.142 || err1 < 0 || err2 < 0 || cut1 < 2 || cut2 < 2 || math.Trunc(cut1) != cut1 || math.Trunc(cut2) != cut2 || mass < 150 || mass >= 500 || weight == 0 || (k == photonMeasured && weight != 1) {
		return f, "", fmt.Errorf("selection or weight contract")
	}
	if v[20] != "NA" && v[20] != "0" && v[20] != "1" {
		return f, "", fmt.Errorf("trigger85 optional value")
	}
	for _, t := range v[21:] {
		if t != "NA" {
			if q, ok := photonNumber(t); !ok || q < 0 {
				return f, "", fmt.Errorf("isolation optional value")
			}
		}
	}
	// Exact ratio bound for the original printed decimals, independent of libm.
	a, _ := tensorNumber(v[7])
	b, _ := tensorNumber(v[11])
	r, _ := tensorNumber(v[19])
	delta := new(big.Rat).Sub(new(big.Rat).Quo(b, a), r)
	if delta.Abs(delta).Cmp(big.NewRat(1, 1000000000)) > 0 {
		return f, "", fmt.Errorf("ratio mismatch")
	}
	e1, e2 := pt1*math.Cosh(eta1), pt2*math.Cosh(eta2)
	m := math.Sqrt(4 * pt1 * pt2 * (math.Pow(math.Sinh((eta1-eta2)/2), 2) + math.Pow(math.Sin((phi1-phi2)/2), 2)))
	cos := 1 - m*m/(2*e1*e2)
	er := math.Min(e1, e2) / math.Max(e1, e2)
	if !photonNear(m, mass) || !photonNear(pt2/pt1, ratio) {
		return f, "", fmt.Errorf("kinematic mismatch")
	}
	key := photonKey(v[0], v[4], v[5], v[6])
	ref, ok := c.Refs[key]
	if !ok || ref.F[1] != v[2] || ref.F[2] != v[3] || ref.F[6] != photonHash([]byte(line)) {
		return f, key, fmt.Errorf("raw observation reference mismatch")
	}
	for i, expected := range []float64{m, e1, e2, cos, er} {
		h, _ := photonNumber(ref.F[7+i])
		p, _ := photonNumber(ref.F[12+i])
		if !photonNear(h, expected) || !photonNear(p, expected) || !photonNear(h, p) {
			return f, key, fmt.Errorf("independent native kinematic mismatch")
		}
	}
	if v[2] == c.ReceiptURL {
		r, ok := c.Receipt[entry]
		if !ok || r[1] != v[4] || r[2] != v[5] || r[3] != v[6] || r[7] != v[18] {
			return f, key, fmt.Errorf("selected receipt mismatch")
		}
	}
	w := "NA"
	if k == photonSimulated {
		w = v[17]
	}
	return photonFrame{c.Policy, k, s.Raw, ref.Raw, line, photonStatus, fmt.Sprintf("%x", c.Expr), w}, key, nil
}

// Uses the same CRC/SHA and length-prefixed stream pattern as tensor_admission.go.
// The selected raw decimal row is preserved byte for byte, not re-rounded.
func marshalPhoton(r photonFrame) ([]byte, error) {
	b := new(bytes.Buffer)
	put := func(v any) { _ = binary.Write(b, binary.BigEndian, v) }
	put(photonMagic)
	put(photonVersion)
	b.Write(r.Policy.Source[:])
	b.Write(r.Policy.Reference[:])
	b.Write(r.Policy.Anchor[:])
	put(r.Kind)
	for _, s := range []string{r.Source, r.Reference, r.Observation, r.Status, r.Expression, r.SimWeight, photonPrereg} {
		if len(s) > tensorMaxValue || strings.ContainsAny(s, "\r\n") {
			return nil, fmt.Errorf("frame field bound")
		}
		put(uint16(len(s)))
		b.WriteString(s)
	}
	crc := crc32.ChecksumIEEE(b.Bytes())
	h := sha256.Sum256(b.Bytes())
	put(crc)
	b.Write(h[:])
	if b.Len() > tensorMaxFrame {
		return nil, fmt.Errorf("frame bound")
	}
	return b.Bytes(), nil
}
func unmarshalPhoton(data []byte, c photonContext) (photonFrame, string, error) {
	var f photonFrame
	bad := fmt.Errorf("photon frame")
	if len(data) < v2ChecksumLen+103 || len(data) > tensorMaxFrame {
		return f, "", bad
	}
	body := data[:len(data)-v2ChecksumLen]
	h := sha256.Sum256(body)
	if !bytes.Equal(h[:], data[len(data)-32:]) || binary.BigEndian.Uint32(data[len(body):]) != crc32.ChecksumIEEE(body) {
		return f, "", bad
	}
	b := bytes.NewReader(body)
	get := func(v any) bool { return binary.Read(b, binary.BigEndian, v) == nil }
	raw := func(v []byte) bool { _, e := io.ReadFull(b, v); return e == nil }
	var magic uint32
	var ver uint16
	var p trainingPolicy
	var kind byte
	if !get(&magic) || magic != photonMagic || !get(&ver) || ver != photonVersion || !raw(p.Source[:]) || !raw(p.Reference[:]) || !raw(p.Anchor[:]) || p != c.Policy || !get(&kind) {
		return f, "", bad
	}
	fields := make([]string, 7)
	for i := range fields {
		var n uint16
		if !get(&n) || int(n) > tensorMaxValue || int(n) > b.Len() {
			return f, "", bad
		}
		v := make([]byte, n)
		if !raw(v) {
			return f, "", bad
		}
		fields[i] = string(v)
	}
	if b.Len() != 0 || fields[6] != photonPrereg {
		return f, "", bad
	}
	f, key, e := photonValidate(c, fields[2])
	if e != nil {
		return f, key, e
	}
	canon, e := marshalPhoton(f)
	if e != nil || !bytes.Equal(canon, data) || kind != f.Kind {
		return f, key, bad
	}
	return f, key, nil
}

func photonTyped(b, raw *bytes.Buffer, f photonFrame, frame []byte) {
	v := strings.Split(f.Observation, "\t")
	s := strings.Split(f.Source, "\t")
	kind := "MEASURED_COLLISION"
	if f.Kind == photonSimulated {
		kind = "PROMPT_SIMULATION"
	}
	receipt := "HISTORICAL_AGGREGATE_ONLY"
	if s[15] != "NA" {
		receipt = "COMPLETE_ENTRY_RECEIPTS"
	}
	cert := "CERTIFIED_RUN_LUMI"
	if f.Kind == photonSimulated {
		cert = "NOT_APPLICABLE_SIMULATION"
	}
	fields := []string{kind, s[1], v[2], "PARTIAL_RANGE_VERIFIED", "NA", s[3], s[4], s[12], s[15], receipt, v[3], v[4], v[5], v[6], cert, "TRIGGER60_PASS_BY_NATIVE_SELECTION", "SELECTED", v[7], v[8], v[9], v[10], v[11], v[12], v[13], v[14], v[15], v[16], v[18], v[19], v[20], v[21], v[22], f.SimWeight, "NA", "CALIBRATION_UNQUALIFIED", f.Expression, f.Status, fmt.Sprintf("%x", frame[len(frame)-32:])}
	b.WriteString(strings.Join(fields, "\t") + "\n")
	raw.WriteString(f.Observation + "\n")
}
func photonExport(b *bytes.Buffer, f photonFrame, frame []byte) {
	fmt.Fprintf(b, "%d\t%s\t%s\t%s\t%s\t%s\t%s\n", f.Kind, f.Status, f.Expression, f.SimWeight, photonHash([]byte(f.Source)), photonHash([]byte(f.Observation)), fmt.Sprintf("%x", frame[len(frame)-32:]))
}
func runPhoton(args []string, mode string) error {
	if len(args) != 8 {
		return fmt.Errorf("usage: --photon-admit|--photon-check POLICY ANCHOR SOURCES REFERENCE CERT RECEIPTS INPUT NEW_OUTDIR")
	}
	c, e := photonContextLoad(args[0], args[1], args[2], args[3], args[4], args[5])
	if e != nil {
		return e
	}
	data, e := trainingRead(args[6])
	if e != nil {
		return e
	}
	var binaryOut, qualified, quarantine, typed, rawRows bytes.Buffer
	typed.WriteString("record_type\tdataset_doi\tsource_uri\tsource_status\twhole_source_sha256\tpublished_adler32\tsource_size_bytes\tselected_tsv_sha256\treceipt_sha256\treceipt_scope\tentry\trun\tlumi\tevent\tcertification\ttrigger_status\tselection_status\tpt1_GeV\teta1\tphi1_rad\tenergyErr1_GeV\tpt2_GeV\teta2\tphi2_rad\tenergyErr2_GeV\tcut1\tcut2\tmass_GeV\tpt_ratio\ttrigger85\tiso1\tiso2\tsimulation_weight\ttruth_match\tcalibration_status\texpression_sha256\tqualification\trecord_sha256\n")
	seen := map[string]bool{}
	counts := [3]int{}
	rejected := 0
	frames := map[string][]byte{}
	sourceRows := map[string][]string{}
	if mode == "--photon-admit" {
		e = trainingLines(data, func(l string) error {
			f, key, err := photonValidate(c, l)
			if err == nil && seen[key] {
				err = fmt.Errorf("duplicate observation")
			}
			if err != nil {
				rejected++
				fmt.Fprintf(&quarantine, "%s\t%s\t%s\n", err.Error(), photonHash([]byte(l)), base64.StdEncoding.EncodeToString([]byte(l)))
				return nil
			}
			seen[key] = true
			sourceRows[strings.Split(f.Observation, "\t")[2]] = append(sourceRows[strings.Split(f.Observation, "\t")[2]], f.Observation)
			frame, err := marshalPhoton(f)
			if err != nil {
				return err
			}
			frames[key] = frame
			counts[f.Kind]++
			return nil
		})
		if e != nil {
			return e
		}
		keys := make([]string, 0, len(frames))
		for k := range frames {
			keys = append(keys, k)
		}
		sort.Strings(keys)
		for _, k := range keys {
			frame := frames[k]
			f, _, err := unmarshalPhoton(frame, c)
			if err != nil {
				return err
			}
			_ = binary.Write(&binaryOut, binary.BigEndian, uint32(len(frame)))
			binaryOut.Write(frame)
			photonExport(&qualified, f, frame)
			photonTyped(&typed, &rawRows, f, frame)
		}
	} else {
		b := bytes.NewReader(data)
		prev := ""
		for b.Len() > 0 {
			var n uint32
			if binary.Read(b, binary.BigEndian, &n) != nil || n > tensorMaxFrame || n < 32 || uint64(n) > uint64(b.Len()) || len(seen) >= trainingMaxRows {
				return fmt.Errorf("invalid stream frame length")
			}
			frame := make([]byte, n)
			if _, e := io.ReadFull(b, frame); e != nil {
				return e
			}
			f, k, e := unmarshalPhoton(frame, c)
			if e != nil || seen[k] || k <= prev {
				return fmt.Errorf("invalid/duplicate/unordered photon stream %v", e)
			}
			seen[k] = true
			sourceRows[strings.Split(f.Observation, "\t")[2]] = append(sourceRows[strings.Split(f.Observation, "\t")[2]], f.Observation)
			prev = k
			counts[f.Kind]++
			_ = binary.Write(&binaryOut, binary.BigEndian, n)
			binaryOut.Write(frame)
			photonExport(&qualified, f, frame)
			photonTyped(&typed, &rawRows, f, frame)
		}
	}

	// Rebuild the original ordered selected TSV by file, including its header.
	// The manifest binds the archived file byte identity, not only individual rows.
	for u, s := range c.Sources {
		rows := sourceRows[u]
		sort.Slice(rows, func(i, j int) bool {
			a, _ := photonUint(strings.Split(rows[i], "\t")[3])
			b, _ := photonUint(strings.Split(rows[j], "\t")[3])
			return a < b
		})
		h := sha256.New()
		fmt.Fprintln(h, "dataset\tsplit\tfile\tentry\trun\tlumi\tevent\tpt1_GeV\teta1\tphi1_rad\tenergyErr1_GeV\tpt2_GeV\teta2\tphi2_rad\tenergyErr2_GeV\tcut1\tcut2\tgenWeight\troot_mass_GeV\troot_pt_ratio\ttrigger85\tiso1\tiso2")
		for _, l := range rows {
			fmt.Fprintln(h, l)
		}
		if fmt.Sprintf("%x", h.Sum(nil)) != s.F[12] {
			return fmt.Errorf("selected source byte digest mismatch")
		}
	}
	// No silent partial admission: all pinned positives must be represented.
	if len(seen) != len(c.Refs) {
		return fmt.Errorf("missing pinned positive observations: %d/%d", len(seen), len(c.Refs))
	}
	if e = os.Mkdir(args[7], 0700); e != nil {
		return e
	}
	for name, b := range map[string][]byte{"observations.bin": binaryOut.Bytes(), "qualified.tsv": qualified.Bytes(), "quarantine.tsv": quarantine.Bytes(), "typed-records.tsv": typed.Bytes(), "observations.tsv": rawRows.Bytes()} {
		if e = os.WriteFile(filepath.Join(args[7], name), b, 0600); e != nil {
			return e
		}
	}
	var scanned [3]uint64
	for _, s := range c.Sources {
		scanned[s.Kind] += s.Counts[1]
	}
	fmt.Printf("MEASURED\t%d\nSIMULATED\t%d\nREJECTED\t%d\nMEASURED_SCANNED_ACCOUNTED\t%d\nSIMULATED_SCANNED_ACCOUNTED\t%d\nFULL_RECEIPT_FILE\t50000\nHISTORICAL_REJECTED_IDENTITIES\tUNAVAILABLE\nQUALIFICATION\t%s\nWORLD_TICK_COMMITMENTS\t0\n", counts[1], counts[2], rejected, scanned[1], scanned[2], photonStatus)
	return nil
}
