// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
package main

import (
	"encoding/hex"
	"fmt"
	"math/big"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func archivedOmegaTrace(t *testing.T) omegaTrace {
	t.Helper()
	var trace omegaTrace
	files := []string{"input-raw", "s1-Field", "s2-Polynomial", "s3-Resonance", "s4-PrimeMask", "s5-Boundary", "s6-PIRTM", "s7-BDD", "s8-Quantum"}
	for i, f := range files {
		b, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "evidence", "compiler", "analysis", "payloads", f+".txt"))
		if err != nil {
			t.Fatal(err)
		}
		trace[i] = strings.TrimSuffix(string(b), "\n")
	}
	return trace
}

func encodeTestTrace(trace omegaTrace) string {
	var b strings.Builder
	for i, p := range trace {
		fmt.Fprintf(&b, "%d\t%s\n", i, hex.EncodeToString([]byte(p)))
	}
	return b.String()
}

func TestOmegaRecordedPayloads(t *testing.T) {
	trace := archivedOmegaTrace(t)
	decoded, err := readOmegaTrace(strings.NewReader(encodeTestTrace(trace)))
	if err != nil || decoded != trace {
		t.Fatalf("trace transport: %v", err)
	}
	e, err := verifyOmegaTrace(decoded)
	if err != nil {
		t.Fatal(err)
	}
	for i, b := range e.Flags {
		if !b {
			t.Fatalf("missing S%d evidence", i+1)
		}
	}
	if e.BDDTruthTable {
		t.Fatal("historical AND must not be credited as XOR")
	}
	if e.TraceSHA256 != "35df73ac770404f298ae40e3e776c63b7ae7c4f2ba912dc92c85d06229e388f8" {
		t.Fatalf("archive digest %s", e.TraceSHA256)
	}
}

func TestOmegaEveryStageRejectsTampering(t *testing.T) {
	original := archivedOmegaTrace(t)
	for i := 0; i < len(original); i++ {
		t.Run(fmt.Sprintf("stage_%d", i), func(t *testing.T) {
			corrupt := original
			corrupt[i] += "!"
			e, err := verifyOmegaTrace(corrupt)
			if err == nil {
				t.Fatal("tamper accepted")
			}
			failed := i - 1
			if failed < 0 {
				failed = 0
			}
			for j, ok := range e.Flags {
				if ok != (j < failed) {
					t.Fatalf("unexpected flag at %d: %t; err %v", j+1, ok, err)
				}
			}
		})
	}
	// Validly formatted but wrong exact values must fail as well.
	for _, mutation := range []struct {
		stage    int
		old, new string
	}{
		{1, "F:952:", "F:951:"},
		{3, "12201115129945927680", "12201115129945927681"},
		{4, "33554431", "33554430"},
		{5, "anchor=3", "anchor=2"},
		{6, "C3,11", "C2,11"},
		{7, "Variable 3", "Variable 2"},
		{8, "(controls 4)", "(controls 3)"},
	} {
		if !strings.Contains(original[mutation.stage], mutation.old) {
			t.Fatalf("test fixture drift S%d", mutation.stage)
		}
		corrupt := original
		corrupt[mutation.stage] = strings.Replace(corrupt[mutation.stage], mutation.old, mutation.new, 1)
		if _, err := verifyOmegaTrace(corrupt); err == nil {
			t.Fatalf("well-formed wrong S%d accepted", mutation.stage)
		}
	}
}

func TestOmegaTransportRejectsMalformed(t *testing.T) {
	good := encodeTestTrace(archivedOmegaTrace(t))
	for _, bad := range []string{good + "9\t00\n", strings.Replace(good, "0\t", "1\t", 1), strings.Replace(good, "0\t", "0\tX", 1), strings.SplitN(good, "\n", 2)[0], strings.Replace(good, "0\t", "0\t00", 1)} {
		if _, err := readOmegaTrace(strings.NewReader(bad)); err == nil {
			t.Fatal("invalid trace framing accepted")
		}
	}
}

// Independent small arithmetic fixtures: 2+3phi+4phi^2 = 7phi+6.
func TestOmegaExactArithmetic(t *testing.T) {
	a, b, w := omegaPhi([]*big.Int{big.NewInt(2), big.NewInt(3), big.NewInt(4)})
	if a.Int64() != 7 || b.Int64() != 6 || w != ((3+96*4)<<7)|2 {
		t.Fatalf("phi result %v %v %v", a, b, w)
	}
	v, err := omegaVector("D:3:-1,18446744069414584321,18446744069414584322", true)
	if err != nil || omegaVectorText("F", v) != "F:3:18446744069414584320,0,1" {
		t.Fatalf("signed field: %v %v", v, err)
	}
	for _, bad := range []string{"D:2:1", "D:1:+1", "D:1:01", "F:1:-1", "D:2:1,,2", "D:0:1"} {
		if _, err := omegaVector(bad, true); err == nil {
			t.Fatalf("malformed vector accepted: %s", bad)
		}
	}
}

func TestOmegaCorrectBDDAndCollision(t *testing.T) {
	trace := archivedOmegaTrace(t)
	_, anchor, orbit, err := omegaBoundary(33554431)
	if err != nil {
		t.Fatal(err)
	}
	gates := omegaPirtm(anchor, orbit)
	trace[7] = omegaBDD(gates, true)
	e, err := verifyOmegaTrace(trace)
	if err != nil || !e.BDDTruthTable {
		t.Fatalf("correct target BDD: %v", err)
	}
	// Distinct input records, same exact downstream output under
	// the fixed stage mask; no raw-to-circuit injectivity.
	for _, value := range []string{"1", "2"} {
		u := trace
		u[0] = "D:1:" + value
		u[1] = "F:1:" + value
		u[2] = "P:1:" + value
		u[3] = "R:" + value + ":0/1:" + value + "/1:approx=" + value + ".0"
		b, _ := decimalInteger(value)
		u[4] = omegaMask(big.NewInt(0), b)
		if u[8] != trace[8] {
			t.Fatal("unexpected collision fixture")
		}
		got, err := verifyOmegaTrace(u)
		if err != nil || !got.BDDTruthTable {
			t.Fatalf("collision witness %s: %v", value, err)
		}
	}
}
