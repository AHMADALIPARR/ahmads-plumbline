// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
package main

import (
	"bufio"
	"fmt"
	"os"
	"strings"
	"testing"
)

// Optional qualification export consumes the same frozen fixture file as
// independent base-only Haskell PUEIR reference. Normal unit tests need no external files.
func TestGateRouteReferenceRecords(t *testing.T) {
	path := os.Getenv("GATE_ROUTE_FIXTURES")
	out := os.Getenv("GATE_ROUTE_OUTPUT")
	if path == "" || out == "" {
		t.Skip("external independent fixture lane not requested")
	}
	f, e := os.Open(path)
	if e != nil {
		t.Fatal(e)
	}
	defer f.Close()
	g, e := os.Create(out)
	if e != nil {
		t.Fatal(e)
	}
	defer g.Close()
	scan := bufio.NewScanner(f)
	var id, mode string
	var rows []GateRouteAmplitude
	cases := 0
	emit := func() {
		if id == "" {
			return
		}
		var d GateRouteDecision
		var e error
		if mode == "paths" {
			d, e = GateRouteInterference(rows, GateRouteStrict, 0)
		} else {
			d, e = GateRouteReadout(rows, GateRouteStrict, 0)
		}
		if e != nil {
			t.Fatal(id, e)
		}
		fmt.Fprintln(g, strings.Join([]string{id, d.Status, d.Backend, strings.Join(d.Maxima, ","), d.ScoreRational, d.ScoreRadical, d.Authority}, "\t"))
		cases++
	}
	for scan.Scan() {
		p := strings.Split(scan.Text(), "\t")
		if len(p) != 8 {
			t.Fatal("invalid fixture")
		}
		if p[0] != id {
			emit()
			id, mode = p[0], p[1]
			rows = nil
		}
		rows = append(rows, routeAmp(p[2], p[3] == "1", p[4], p[5], p[6], p[7]))
	}
	if e := scan.Err(); e != nil {
		t.Fatal(e)
	}
	emit()
	if cases != 521 {
		t.Fatal("case count", cases)
	}
}
