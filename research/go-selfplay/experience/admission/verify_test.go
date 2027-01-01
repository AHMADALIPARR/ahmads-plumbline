// SPDX-License-Identifier: AGPL-3.0-only
package main

import (
	"os"
	"strings"
	"testing"
)

func TestMT(t *testing.T) {
	m := newMT(5489)
	for _, want := range []uint32{3499211612, 581869302, 3890346734, 3586334585, 545404204} {
		if got := m.next(); got != want {
			t.Fatalf("mt %d != %d", got, want)
		}
	}
}
func replay(t *testing.T, w int, aa []int) board {
	t.Helper()
	b := start(w)
	for _, a := range aa {
		q, _, ok := b.step(a)
		if !ok {
			t.Fatalf("unexpected reject %v at %d", aa, a)
		}
		b = q
	}
	return b
}
func TestHistory(t *testing.T) {
	a := replay(t, 2, []int{0, 1, 2, 4, 3, 1})
	b := replay(t, 2, []int{4, 1})
	if a.cells != b.cells || a.side != b.side || a.ko != b.ko || a.passes != b.passes {
		t.Fatal("history fixture differs")
	}
	if ints(a.mask()) != "0,0,1,1,1" || ints(b.mask()) != "1,0,1,1,1" {
		t.Fatalf("history masks %v %v", a.mask(), b.mask())
	}
}
func TestCap(t *testing.T) {
	a := replay(t, 2, []int{4})
	b := replay(t, 2, []int{4, 4})
	if a.passes == 2 || b.passes != 2 || b.score(1) != -1 || !eq(b.mask(), []int{0, 0, 0, 0, 0}) || sign(b.score(1))*1 != -1 || sign(b.score(1))*-1 != 1 {
		t.Fatal("cap/terminal fork")
	}
}
func TestCorpus(t *testing.T) {
	p := os.Getenv("AZ005_RAW")
	if p == "" {
		t.Fatal("AZ005_RAW required")
	}
	raw, e := boundedRead(p)
	if e != nil {
		t.Fatal(e)
	}
	s := strings.Repeat("a", 64)
	r := strings.Repeat("b", 64)
	v, e := read(raw, s, r, true)
	if e != nil || v.count != 337 || strings.Count(v.cand, "\n") != 335 || strings.Count(v.quarantine, "\n") != 3 {
		t.Fatalf("baseline %v", e)
	}
	base := strings.Split(string(raw), "\n")
	mut := func(line, col int, val string) []byte {
		a := append([]string(nil), base...)
		f := strings.Split(a[line], "\t")
		f[col] = val
		a[line] = strings.Join(f, "\t")
		return []byte(strings.Join(a, "\n"))
	}
	last := len(base) - 2
	cases := []struct {
		name string
		data []byte
	}{
		{"header", []byte(strings.Replace(string(raw), "game\twidth", "game\tx", 1))}, {"noncanonical", mut(1, 0, "01")}, {"width", mut(1, 1, "3")}, {"seed", mut(1, 5, "42")}, {"ply", mut(2, 6, "0")}, {"pre", mut(1, 7, "B...")}, {"side", mut(1, 8, "-1")}, {"pass", mut(1, 9, "1")}, {"ko", mut(1, 10, "0")}, {"mask", mut(1, 11, "0,1,1,1,1")}, {"policy_sum", mut(1, 12, "0,0,0,0,1")}, {"action", mut(1, 13, "0")}, {"capture", mut(1, 14, "1")}, {"post", mut(1, 15, "B...")}, {"status", mut(1, 16, "TRUNCATED")}, {"score", mut(1, 17, "0")}, {"value", mut(1, 18, "0")}, {"truncated_score", mut(last, 17, "0")}, {"truncated_value", mut(last, 18, "0")}, {"missing_row", []byte(strings.Join(append(append([]string(nil), base[:2]...), base[3:]...), "\n"))}, {"extra_row", []byte(strings.Join(append(append([]string(nil), base[:2]...), base[1:]...), "\n"))}, {"tail", append(append([]byte(nil), raw...), byte('x'))}}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if _, e := read(tc.data, s, r, false); e == nil {
				t.Fatal("semantic/form rejection failed")
			}
		})
	}
	// Change policy while preserving support, count and selected move; only the
	// pinned observation digest proves these were the source-recorded counts.
	coherent := mut(1, 12, "2,0,2,2,2")
	if _, e = read(coherent, s, r, false); e != nil {
		t.Fatalf("coherent control should pass semantic replay: %v", e)
	}
	if _, e = read(coherent, s, r, true); e == nil || !strings.Contains(e.Error(), "digest") {
		t.Fatal("coherent policy mutation not anchor-rejected")
	}
}
