// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
package main

import (
	"bufio"
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"io"
	"math"
	"math/big"
	"strconv"
	"strings"
)

// omegaTrace is the raw input followed by eight actual stage payloads.
// The Go verifier checks transition relations, not self-asserted PASS labels.
type omegaTrace [9]string

type omegaEvidence struct {
	Flags         [8]bool
	BDDTruthTable bool
	TraceSHA256   string
}

func decimalInteger(s string) (*big.Int, bool) {
	z, ok := new(big.Int).SetString(s, 10)
	return z, ok && z.String() == s
}

func readOmegaTrace(r io.Reader) (omegaTrace, error) {
	var trace omegaTrace
	scan := bufio.NewScanner(r)
	scan.Buffer(make([]byte, 4096), 4<<20)
	for i := range trace {
		if !scan.Scan() {
			return trace, fmt.Errorf("missing stage %d: %v", i, scan.Err())
		}
		p := strings.Split(scan.Text(), "\t")
		if len(p) != 2 || p[0] != strconv.Itoa(i) {
			return trace, fmt.Errorf("out-of-order stage %d", i)
		}
		b, err := hex.DecodeString(p[1])
		if err != nil || hex.EncodeToString(b) != p[1] {
			return trace, fmt.Errorf("bad hex stage %d", i)
		}
		for _, c := range b {
			if c < 32 || c > 126 {
				return trace, fmt.Errorf("non-ASCII payload stage %d", i)
			}
		}
		trace[i] = string(b)
	}
	if scan.Scan() || scan.Err() != nil {
		return trace, fmt.Errorf("extra trace data: %v", scan.Err())
	}
	return trace, nil
}

func omegaVector(s string, raw bool) ([]*big.Int, error) {
	p := strings.Split(s, ":")
	if len(p) != 3 || (raw && p[0] != "D" && p[0] != "F") || (!raw && p[0] != "F") {
		return nil, fmt.Errorf("bad vector tag")
	}
	n, err := strconv.Atoi(p[1])
	if err != nil || n < 0 || n > 16384 || strconv.Itoa(n) != p[1] {
		return nil, fmt.Errorf("bad vector count")
	}
	var items []string
	if p[2] != "" {
		items = strings.Split(p[2], ",")
	}
	if len(items) != n {
		return nil, fmt.Errorf("vector count mismatch")
	}
	mod, _ := new(big.Int).SetString("18446744069414584321", 10)
	result := make([]*big.Int, n)
	for i, item := range items {
		z, ok := decimalInteger(item)
		if !ok || (p[0] == "F" && z.Sign() < 0) || (!raw && z.Cmp(mod) >= 0) {
			return nil, fmt.Errorf("invalid coefficient %d", i)
		}
		result[i] = z.Mod(z, mod)
	}
	return result, nil
}

func omegaVectorText(tag string, coeff []*big.Int) string {
	s := make([]string, len(coeff))
	for i, x := range coeff {
		s[i] = x.String()
	}
	return fmt.Sprintf("%s:%d:%s", tag, len(coeff), strings.Join(s, ","))
}

// Evaluate P(phi) using Horner with phi^2=phi+1, independently
// of the Haskell Fibonacci-power expansion.
func omegaPhi(coeff []*big.Int) (*big.Int, *big.Int, uint64) {
	a, b := new(big.Int), new(big.Int)
	for i := len(coeff) - 1; i >= 0; i-- {
		a, b = new(big.Int).Add(a, b), new(big.Int).Add(a, coeff[i])
	}
	var packed uint64
	for i := len(coeff) - 1; i >= 1; i-- {
		packed = (packed*96 + coeff[i].Uint64()) & ((1 << 57) - 1)
	}
	cls := new(big.Int).Mod(coeff[0], big.NewInt(96)).Uint64()
	return a, b, (packed << 7) | cls
}

func omegaApproxMatches(s string, a, b *big.Int) bool {
	if !strings.HasPrefix(s, "approx=") {
		return false
	}
	v, err := strconv.ParseFloat(strings.TrimPrefix(s, "approx="), 64)
	af, _ := new(big.Rat).SetInt(a).Float64()
	bf, _ := new(big.Rat).SetInt(b).Float64()
	want := float64(af*((1+math.Sqrt(5))/2)) + bf
	// Display only. Exact rational equality is checked separately.
	// Permit a single adjacent representable float between runtimes.
	return err == nil && !math.IsNaN(v) && !math.IsInf(v, 0) &&
		(v == want || v == math.Nextafter(want, math.Inf(1)) || v == math.Nextafter(want, math.Inf(-1)))
}

func omegaMask(a, b *big.Int) string {
	const mask = 33554431
	primes := []string{}
	for k := 2; k < 100; k++ {
		prime := true
		for d := 2; d*d <= k; d++ {
			if k%d == 0 {
				prime = false
				break
			}
		}
		if prime {
			primes = append(primes, strconv.Itoa(k))
		}
	}
	x := new(big.Int).Xor(a, big.NewInt(mask))
	y := new(big.Int).Xor(b, big.NewInt(mask))
	return fmt.Sprintf("PM:%d:%s:%s/1:%s/1", mask, strings.Join(primes, ","), x, y)
}

// Exhaustively compute the free orbit partition on 48 x 256.
// The seed depends on the mask word only, not on the resonance.
func omegaBoundary(mask uint64) (string, int, int, error) {
	seed := int(mask % 12288)
	seen := [12288]bool{}
	anchor, orbit := -1, -1
	for a := 0; a < 6; a++ {
		for m := 0; m < 2048; m++ {
			idx := (a * 2048) ^ m
			if idx < 0 || idx >= len(seen) || seen[idx] {
				return "", 0, 0, fmt.Errorf("nonfree boundary orbit")
			}
			seen[idx] = true
			if idx == seed {
				anchor, orbit = a, m
			}
		}
	}
	for _, ok := range seen {
		if !ok {
			return "", 0, 0, fmt.Errorf("incomplete boundary orbit")
		}
	}
	return fmt.Sprintf("boundary:v1|seed=%d,%d|anchor=%d|orbit=%d|total=12288|orbits=[2048,2048,2048,2048,2048,2048]|free=true", seed/256, seed%256, anchor, orbit), anchor, orbit, nil
}

type omegaGate struct{ control, target int }

func omegaPirtm(anchor, orbit int) []omegaGate {
	gs := []omegaGate{{anchor, 11}, {(anchor + 1) % 6, 11}}
	for i := 0; i < 11; i++ {
		if orbit&(1<<i) != 0 {
			gs = append(gs, omegaGate{i, 11}, omegaGate{(i + 1) % 11, 11})
		}
	}
	return gs
}
func omegaPirtmText(gs []omegaGate) string {
	out := make([]string, len(gs))
	for i, g := range gs {
		out[i] = fmt.Sprintf("C%d,%d", g.control, g.target)
	}
	return strings.Join(out, ";")
}

func omegaBDD(gs []omegaGate, semantic bool) string {
	out := make([]string, len(gs))
	for i, g := range gs {
		if semantic {
			out[i] = fmt.Sprintf("Variable %d (Variable %d (Terminal False) (Terminal True)) (Variable %d (Terminal True) (Terminal False))", g.control, g.target, g.target)
		} else {
			out[i] = fmt.Sprintf("Variable %d (Terminal False) (Variable %d (Terminal False) (Terminal True))", g.control, g.target)
		}
	}
	return "[" + strings.Join(out, ",") + "]"
}

func omegaCircuit(gs []omegaGate) string {
	c := &QuipperCircuit{CircuitID: 1}
	maxWire := 0
	for i, g := range gs {
		c.Gates = append(c.Gates, QuipperGate{GateID: uint32(i + 1), Type: GateTypeCNOT, ControlCount: 1, TargetCount: 1, ControlQubits: []uint32{uint32(g.control + 1)}, TargetQubits: []uint32{uint32(g.target + 1)}})
		for _, w := range []int{g.control + 1, g.target + 1} {
			if w > maxWire {
				maxWire = w
			}
		}
	}
	for w := 1; w <= maxWire; w++ {
		c.Wires = append(c.Wires, WireDeclaration{WireID: uint32(w), Type: WireTypeQubit, BitWidth: 1})
	}
	return circuitToSExpr(c).String()
}

func verifyOmegaTrace(trace omegaTrace) (omegaEvidence, error) {
	var e omegaEvidence
	h := sha256.New()
	for _, p := range trace {
		fmt.Fprintf(h, "%d:%s", len(p), p)
	}
	e.TraceSHA256 = hex.EncodeToString(h.Sum(nil))
	fail := func(i int, reason string) (omegaEvidence, error) { return e, fmt.Errorf("S%d: %s", i, reason) }
	coeff, err := omegaVector(trace[0], true)
	if err != nil {
		return fail(1, err.Error())
	}
	if trace[1] != omegaVectorText("F", coeff) {
		return fail(1, "field canonicalization mismatch")
	}
	e.Flags[0] = true
	n := len(coeff)
	for n > 0 && coeff[n-1].Sign() == 0 {
		n--
	}
	coeff = coeff[:n]
	if trace[2] != omegaVectorText("P", coeff) {
		return fail(2, "polynomial normalization mismatch")
	}
	e.Flags[1] = true
	if n == 0 {
		return fail(3, "empty polynomial")
	}
	a, b, w := omegaPhi(coeff)
	p := strings.Split(trace[3], ":")
	if len(p) != 5 || p[0] != "R" || p[1] != strconv.FormatUint(w, 10) || p[2] != a.String()+"/1" || p[3] != b.String()+"/1" || !omegaApproxMatches(p[4], a, b) {
		return fail(3, "exact resonance or display mismatch")
	}
	e.Flags[2] = true
	if trace[4] != omegaMask(a, b) {
		return fail(4, "prime mask or reversible numerator mismatch")
	}
	e.Flags[3] = true
	boundary, anchor, orbit, err := omegaBoundary(33554431)
	if err != nil || trace[5] != boundary {
		return fail(5, "boundary certificate mismatch")
	}
	e.Flags[4] = true
	gates := omegaPirtm(anchor, orbit)
	if trace[6] != omegaPirtmText(gates) {
		return fail(6, "orbit-to-gate program mismatch")
	}
	e.Flags[5] = true
	semantic := trace[7] == omegaBDD(gates, true)
	if !semantic && trace[7] != omegaBDD(gates, false) {
		return fail(7, "BDD encoding mismatch")
	}
	// Structural conversion succeeds on the historical AND encoding,
	// but only the XOR shape preserves CNOT's Boolean target function.
	e.BDDTruthTable = semantic
	e.Flags[6] = true
	if trace[8] != omegaCircuit(gates) {
		return fail(8, "canonical circuit mismatch")
	}
	ast, err := ParseSExpr(trace[8])
	if err != nil {
		return fail(8, err.Error())
	}
	circuit, err := circuitFromSExpr(ast)
	if err != nil || ValidateCanonicalCircuit(circuit) != ErrNone {
		return fail(8, "invalid canonical circuit")
	}
	e.Flags[7] = true
	return e, nil
}

func reportOmega(r io.Reader) error {
	t, err := readOmegaTrace(r)
	if err != nil {
		return err
	}
	e, err := verifyOmegaTrace(t)
	for i, b := range e.Flags {
		fmt.Printf("S%d_TRANSITION_VERIFIED=%t\n", i+1, b)
	}
	fmt.Printf("BDD_TARGET_TRUTH_TABLE=%t\nTRACE_SHA256=%s\n", e.BDDTruthTable, e.TraceSHA256)
	// This is a replay of the derived orbit program. Neither stage
	// conformity nor a digest establishes original circuit equivalence.
	fmt.Println("INPUT_CIRCUIT_SEMANTIC_EQUIVALENCE=NOT_ESTABLISHED")
	return err
}
