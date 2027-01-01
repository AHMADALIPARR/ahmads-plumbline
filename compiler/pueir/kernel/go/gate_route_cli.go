// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
package main

import (
	"bufio"
	"fmt"
	"os"
	"strconv"
	"strings"
)

// Explicit domain/operation, never automatic dispatch from raw JCL or gates.
func runGateRoute(args []string, paths bool) error {
	if len(args) != 3 {
		return fmt.Errorf("usage: --gate-route-readout|--gate-route-paths strict|ties SEED FILE")
	}
	var mode GateRouteMode
	switch args[0] {
	case "strict":
		mode = GateRouteStrict
	case "ties":
		mode = GateRouteBalanceTies
	default:
		return fmt.Errorf("unknown mode")
	}
	seed, err := strconv.ParseInt(args[1], 10, 64)
	if err != nil {
		return fmt.Errorf("invalid seed")
	}
	f, err := os.Open(args[2])
	if err != nil {
		return err
	}
	defer f.Close()
	scanner := bufio.NewScanner(f)
	scanner.Buffer(make([]byte, 4096), 4096)
	limit := tensorMaxElements
	if paths {
		limit = 1024
	}
	vector := make([]GateRouteAmplitude, 0)
	for scanner.Scan() {
		if len(vector) >= limit {
			return fmt.Errorf("route input exceeds row bound")
		}
		p := strings.Split(scanner.Text(), "\t")
		if len(p) != 6 || (p[1] != "0" && p[1] != "1") {
			return fmt.Errorf("invalid route row")
		}
		vector = append(vector, GateRouteAmplitude{Backend: p[0], Eligible: p[1] == "1", A: p[2], B: p[3], C: p[4], D: p[5]})
	}
	if err := scanner.Err(); err != nil {
		return err
	}
	var d GateRouteDecision
	if paths {
		d, err = GateRouteInterference(vector, mode, seed)
	} else {
		d, err = GateRouteReadout(vector, mode, seed)
	}
	if err != nil {
		return err
	}
	fmt.Printf("STATUS\t%s\nBACKEND\t%s\nMAXIMA\t%s\nSCORE_RATIONAL\t%s\nSCORE_RADICAL\t%s\nAUTHORITY\t%s\n", d.Status, d.Backend, strings.Join(d.Maxima, ","), d.ScoreRational, d.ScoreRadical, d.Authority)
	return nil
}
