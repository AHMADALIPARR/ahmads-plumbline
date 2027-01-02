// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
package main

import (
	"bytes"
	"strings"
	"testing"
)

// Synthetic unit control only: this fixture is never admitted to a CERN corpus.
func TestPhotonOptionalMissingIsNotZero(t *testing.T) {
	u := "https://opendata.cern.ch/eos/opendata/cms/synthetic-fixture.root"
	s := photonSource{F: []string{"CMS30554", photonDOI(photonMeasured), u, "adler32:00000001", "1", "1", "1", "1", "1", "1", "1", "1", strings.Repeat("0", 64), strings.Repeat("0", 64), strings.Repeat("0", 64), "NA"}, Kind: photonMeasured}
	s.Counts = [7]uint64{1, 1, 1, 1, 1, 1, 1}
	s.Raw = strings.Join(s.F, "\t")
	c := photonContext{Sources: map[string]photonSource{u: s}, Refs: map[string]photonReference{}, Cert: map[uint64][][2]uint64{1: {{1, 1}}}}
	v := []string{"CMS30554", "development", u, "0", "1", "1", "1", "100", "0", "0", "1", "100", "0", "3.141592653589", "1", "3", "3", "1", "200", "1", "NA", "NA", "NA"}
	build := func(v []string) (photonFrame, []byte) {
		l := strings.Join(v, "\t")
		k := photonKey(v[0], v[4], v[5], v[6])
		r := []string{v[0], v[2], v[3], v[4], v[5], v[6], photonHash([]byte(l)), "200", "100", "100", "-1", "1", "200", "100", "100", "-1", "1"}
		c.Refs[k] = photonReference{strings.Join(r, "\t"), r}
		f, _, e := photonValidate(c, l)
		if e != nil {
			t.Fatal(e)
		}
		b, e := marshalPhoton(f)
		if e != nil {
			t.Fatal(e)
		}
		if _, _, e = unmarshalPhoton(b, c); e != nil {
			t.Fatal(e)
		}
		return f, b
	}
	f, b := build(v)
	if f.SimWeight != "NA" {
		t.Fatal("measured event has simulation weight")
	}
	var typed, raw bytes.Buffer
	photonTyped(&typed, &raw, f, b)
	a := strings.Split(strings.TrimSpace(typed.String()), "\t")
	if a[29] != "NA" || a[30] != "NA" || a[31] != "NA" {
		t.Fatal("missing optional value changed")
	}
	v[20], v[21], v[22] = "0", "0", "0"
	f2, b2 := build(v)
	if bytes.Equal(b, b2) || f.Observation == f2.Observation {
		t.Fatal("missing and zero collapsed")
	}
	typed.Reset()
	raw.Reset()
	photonTyped(&typed, &raw, f2, b2)
	a = strings.Split(strings.TrimSpace(typed.String()), "\t")
	if a[29] != "0" || a[30] != "0" || a[31] != "0" {
		t.Fatal("explicit zero changed")
	}
	b2[len(b2)-1] ^= 1
	if _, _, e := unmarshalPhoton(b2, c); e == nil {
		t.Fatal("bad checksum accepted")
	}
}
