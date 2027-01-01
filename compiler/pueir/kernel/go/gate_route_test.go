// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
package main

import (
	"fmt"
	"reflect"
	"testing"
)

func routeAmp(id string, eligible bool, a, b, c, d string) GateRouteAmplitude {
	return GateRouteAmplitude{Backend: id, Eligible: eligible, A: a, B: b, C: c, D: d}
}
func realRoute(id string, eligible bool, a string) GateRouteAmplitude {
	return routeAmp(id, eligible, a, "0", "0", "0")
}
func TestGateRouteStrictExact(t *testing.T) {
	cases := []struct {
		name            string
		v               []GateRouteAmplitude
		status, backend string
	}{
		{"unique", []GateRouteAmplitude{realRoute("Dex", true, "1"), realRoute("Fortran", true, "2")}, "SELECT_UNIQUE", "Fortran"},
		{"hard-filter", []GateRouteAmplitude{realRoute("blocked", false, "999"), realRoute("Dex", true, "1")}, "SELECT_UNIQUE", "Dex"},
		{"sqrt2-order", []GateRouteAmplitude{routeAmp("a", true, "1", "1", "0", "0"), realRoute("b", true, "2")}, "SELECT_UNIQUE", "a"},
		{"near-cancellation", []GateRouteAmplitude{routeAmp("Pell", true, "-665857", "470832", "0", "0"), realRoute("rational", true, "1/1000000")}, "SELECT_UNIQUE", "rational"},
		{"exact-T-phase-tie", []GateRouteAmplitude{realRoute("Dex", true, "1"), routeAmp("Fortran", true, "0", "1/2", "0", "1/2")}, "ABSTAIN_TIE", ""},
		{"zero", []GateRouteAmplitude{realRoute("a", true, "0"), realRoute("b", true, "0")}, "ABSTAIN_ZERO", ""},
		{"none", []GateRouteAmplitude{realRoute("a", false, "10")}, "ABSTAIN_NO_ELIGIBLE", ""},
		{"empty", nil, "ABSTAIN_NO_ELIGIBLE", ""},
	}
	for _, c := range cases {
		t.Run(c.name, func(t *testing.T) {
			d, e := GateRouteReadout(c.v, GateRouteStrict, 7)
			if e != nil || d.Status != c.status || d.Backend != c.backend || d.Authority != "UNADMITTED" {
				t.Fatalf("%+v %v", d, e)
			}
		})
	}
}
func TestGateRouteOppositePaths(t *testing.T) {
	p := []GateRouteAmplitude{routeAmp("Dex", true, "1", "1/3", "1/7", "-1/2"), routeAmp("Dex", true, "-1", "-1/3", "-1/7", "1/2"), realRoute("Fortran", true, "1/9"), realRoute("Blocked", false, "1000")}
	d, e := GateRouteInterference(p, GateRouteStrict, 2)
	if e != nil || d.Backend != "Fortran" || d.ScoreRational != "1/81" || d.ScoreRadical != "0" {
		t.Fatalf("%+v %v", d, e)
	}
	zero, e := GateRouteInterference(p[:2], GateRouteBalanceTies, 2)
	if e != nil || zero.Status != "ABSTAIN_ZERO" {
		t.Fatalf("%+v %v", zero, e)
	}
	// Exact global phase i rotates the real/imaginary coordinates.
	v := []GateRouteAmplitude{routeAmp("a", true, "1", "1/3", "1/7", "-1/2"), routeAmp("b", true, "1", "0", "0", "0")}
	before, e := GateRouteReadout(v, GateRouteStrict, 0)
	if e != nil {
		t.Fatal(e)
	}
	rotated := []GateRouteAmplitude{routeAmp("a", true, "-1/7", "1/2", "1", "1/3"), routeAmp("b", true, "0", "0", "1", "0")}
	after, e := GateRouteReadout(rotated, GateRouteStrict, 0)
	if e != nil || !reflect.DeepEqual(before, after) {
		t.Fatalf("global phase changed readout: %+v %+v %v", before, after, e)
	}
}
func TestGateRouteTieSample(t *testing.T) {
	v := []GateRouteAmplitude{realRoute("Dex", true, "1"), routeAmp("Fortran", true, "0", "1/2", "0", "1/2"), realRoute("Slow", true, "1/2"), realRoute("Blocked", false, "100")}
	reverse := []GateRouteAmplitude{v[3], v[2], v[1], v[0]}
	counts := map[string]int{}
	for seed := int64(0); seed < 4096; seed++ {
		d, e := GateRouteReadout(v, GateRouteBalanceTies, seed)
		again, e2 := GateRouteReadout(reverse, GateRouteBalanceTies, seed)
		if e != nil || e2 != nil || d.Status != "SELECT_TIE_SAMPLE" || d.Authority != "UNADMITTED" || !reflect.DeepEqual(d, again) {
			t.Fatalf("seed %d: %+v %+v %v %v", seed, d, again, e, e2)
		}
		if d.Backend != "Dex" && d.Backend != "Fortran" {
			t.Fatal("sample outside maximal set", d)
		}
		counts[d.Backend]++
	}
	if counts["Dex"] == 0 || counts["Fortran"] == 0 {
		t.Fatal("no load balancing")
	}
	t.Logf("TIE_SAMPLES\t4096\tDex\t%d\tFortran\t%d", counts["Dex"], counts["Fortran"])
	d, e := GateRouteReadout(v, GateRouteBalanceTies, 7)
	if e != nil {
		t.Fatal(e)
	}
	t.Logf("SAMPLE_SEED_7\t%s", d.Backend)
}
func TestGateRouteRejectMalformed(t *testing.T) {
	invalid := [][]GateRouteAmplitude{
		{realRoute("x", true, "NaN")}, {realRoute("x", true, "1/0")}, {realRoute("x", true, "0.0.1")},
		{realRoute("x", true, "1"), realRoute("x", false, "2")}, {realRoute("bad id", true, "1")},
		{realRoute("blocked", false, "1/0")},
	}
	for _, v := range invalid {
		if _, e := GateRouteReadout(v, GateRouteStrict, 0); e == nil {
			t.Fatalf("accepted %+v", v)
		}
	}
	if _, e := GateRouteReadout(nil, 99, 0); e == nil {
		t.Fatal("mode accepted")
	}
	if _, e := GateRouteReadout(make([]GateRouteAmplitude, tensorMaxElements+1), GateRouteStrict, 0); e == nil {
		t.Fatal("vector over bound")
	}
	if _, e := GateRouteInterference([]GateRouteAmplitude{realRoute("x", true, "1"), realRoute("x", false, "-1")}, GateRouteStrict, 0); e == nil {
		t.Fatal("conflicting eligibility accepted")
	}
	if _, e := GateRouteInterference(make([]GateRouteAmplitude, 1025), GateRouteStrict, 0); e == nil {
		t.Fatal("paths over bound")
	}
}
func routeBenchmark(b *testing.B, n int, mode GateRouteMode) {
	v := make([]GateRouteAmplitude, n)
	for k := range v {
		v[k] = routeAmp(fmt.Sprintf("Backend_%03d", k), true, fmt.Sprintf("%d/32", 1+k%4), "1/7", "1/13", "-2/19")
	}
	if mode == GateRouteStrict {
		v[n-1].A = "3"
	}
	b.ReportAllocs()
	b.ResetTimer()
	for k := 0; k < b.N; k++ {
		d, e := GateRouteReadout(v, mode, int64(k))
		if e != nil || d.Backend == "" {
			b.Fatal(d, e)
		}
	}
}
func BenchmarkGateRouteStrict8(b *testing.B)   { routeBenchmark(b, 8, GateRouteStrict) }
func BenchmarkGateRouteStrict32(b *testing.B)  { routeBenchmark(b, 32, GateRouteStrict) }
func BenchmarkGateRouteStrict128(b *testing.B) { routeBenchmark(b, 128, GateRouteStrict) }
func BenchmarkGateRouteTie8(b *testing.B)      { routeBenchmark(b, 8, GateRouteBalanceTies) }
func BenchmarkGateRouteInterference32(b *testing.B) {
	v := make([]GateRouteAmplitude, 0, 64)
	for k := 0; k < 32; k++ {
		id := fmt.Sprintf("Backend_%03d", k)
		v = append(v, routeAmp(id, true, "1", "1/3", "1/7", "-1/2"), routeAmp(id, true, "-1", "-1/3", "-1/7", "1/2"))
	}
	v = append(v, realRoute("winner", true, "1/9"))
	b.ReportAllocs()
	b.ResetTimer()
	for k := 0; k < b.N; k++ {
		d, e := GateRouteInterference(v, GateRouteStrict, 0)
		if e != nil || d.Backend != "winner" {
			b.Fatal(d, e)
		}
	}
}
