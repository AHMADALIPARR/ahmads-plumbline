// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Bounded classical readout of PUEIR's exact Q(sqrt(2),i) amplitudes.
// Does not simulate gates, dispatch jobs, or grant execution authority.
package main

import (
	"fmt"
	"math/big"
	"math/rand"
	"sort"
)

type GateRouteMode uint8

const (
	GateRouteStrict GateRouteMode = iota
	GateRouteBalanceTies
)

// Re=A+B*sqrt(2), Im=C+D*sqrt(2), in Pueir.ExactAlgebra coefficient
// order. Eligibility is a prefiltered mathematical input, not an ATS lease.
type GateRouteAmplitude struct {
	Backend    string
	Eligible   bool
	A, B, C, D string
}

type GateRouteDecision struct {
	Backend       string
	Status        string
	Maxima        []string
	ScoreRational string
	ScoreRadical  string
	Authority     string
}

type routeSquared struct{ a, b *big.Rat }

func routeSquare(x *big.Rat) *big.Rat { return new(big.Rat).Mul(x, x) }

// |(a+b sqrt(2))+i(c+d sqrt(2))|² =
// (a²+2b²+c²+2d²) + (2ab+2cd)sqrt(2).
func routeNorm(v GateRouteAmplitude) (routeSquared, error) {
	components := []string{v.A, v.B, v.C, v.D}
	q := make([]*big.Rat, 4)
	for k, s := range components {
		z, ok := tensorNumber(s)
		if !ok {
			return routeSquared{}, fmt.Errorf("backend %s: invalid amplitude coefficient %d", v.Backend, k)
		}
		q[k] = z
	}
	a, b, c, d := q[0], q[1], q[2], q[3]
	two := big.NewRat(2, 1)
	constant := new(big.Rat).Add(routeSquare(a), routeSquare(c))
	constant.Add(constant, new(big.Rat).Mul(two, new(big.Rat).Add(routeSquare(b), routeSquare(d))))
	radical := new(big.Rat).Mul(two, new(big.Rat).Add(new(big.Rat).Mul(a, b), new(big.Rat).Mul(c, d)))
	return routeSquared{constant, radical}, nil
}

// Exact sign of a+b*sqrt(2), no floating point, approximate tolerance or
// arbitrary ordering of algebraic coefficient tuples.
func routeSign(a, b *big.Rat) int {
	sa, sb := a.Sign(), b.Sign()
	if sa == 0 {
		return sb
	}
	if sb == 0 || sa == sb {
		return sa
	}
	order := routeSquare(a).Cmp(new(big.Rat).Mul(big.NewRat(2, 1), routeSquare(b)))
	return sa * order
}
func routeCompare(x, y routeSquared) int {
	return routeSign(new(big.Rat).Sub(x.a, y.a), new(big.Rat).Sub(x.b, y.b))
}

// GateRouteReadout chooses the unique positive eligible maximum by default.
// On a tie, strict mode abstains. Explicit tie-balancing mode draws uniformly
// from only the equal maxima (conditional Born weights), using an explicit
// deterministic seed and sorted IDs. It does not sample unequal alternatives.
func GateRouteReadout(vector []GateRouteAmplitude, mode GateRouteMode, seed int64) (GateRouteDecision, error) {
	out := GateRouteDecision{Authority: "UNADMITTED"}
	if mode != GateRouteStrict && mode != GateRouteBalanceTies {
		return out, fmt.Errorf("unknown readout mode")
	}
	if len(vector) > tensorMaxElements {
		return out, fmt.Errorf("route vector exceeds bound")
	}
	seen := make(map[string]bool, len(vector))
	best := routeSquared{new(big.Rat), new(big.Rat)}
	eligible := 0
	for _, v := range vector {
		if !tensorIdentifier(v.Backend) || seen[v.Backend] {
			return out, fmt.Errorf("invalid or duplicate route identifier")
		}
		seen[v.Backend] = true
		score, err := routeNorm(v)
		if err != nil {
			return out, err
		}
		if !v.Eligible {
			continue
		}
		eligible++
		switch routeCompare(score, best) {
		case 1:
			best = score
			out.Maxima = []string{v.Backend}
		case 0:
			out.Maxima = append(out.Maxima, v.Backend)
		}
	}
	if eligible == 0 {
		out.Status = "ABSTAIN_NO_ELIGIBLE"
		return out, nil
	}
	if routeSign(best.a, best.b) == 0 {
		out.Maxima = nil
		out.Status = "ABSTAIN_ZERO"
		out.ScoreRational = "0"
		out.ScoreRadical = "0"
		return out, nil
	}
	sort.Strings(out.Maxima)
	out.ScoreRational = best.a.RatString()
	out.ScoreRadical = best.b.RatString()
	if len(out.Maxima) == 1 {
		out.Backend = out.Maxima[0]
		out.Status = "SELECT_UNIQUE"
		return out, nil
	}
	if mode == GateRouteStrict {
		out.Status = "ABSTAIN_TIE"
		return out, nil
	}
	// The sample is reproducible, not cryptographic randomness or authority.
	out.Backend = out.Maxima[rand.New(rand.NewSource(seed)).Intn(len(out.Maxima))]
	out.Status = "SELECT_TIE_SAMPLE"
	return out, nil
}

// GateRouteInterference combines bounded routing-path contributions by backend
// using exact component-wise addition. This is a classical linear score
// model, not a unitary circuit simulator. Conflicting eligibility is an error;
// hard filtering remains independent of phase cancellation.
func GateRouteInterference(paths []GateRouteAmplitude, mode GateRouteMode, seed int64) (GateRouteDecision, error) {
	if len(paths) > 1024 {
		return GateRouteDecision{Authority: "UNADMITTED"}, fmt.Errorf("routing path bound")
	}
	type acc struct {
		eligible bool
		q        [4]*big.Rat
	}
	sums := make(map[string]*acc)
	for _, p := range paths {
		if !tensorIdentifier(p.Backend) {
			return GateRouteDecision{Authority: "UNADMITTED"}, fmt.Errorf("invalid route identifier")
		}
		s, ok := sums[p.Backend]
		if !ok {
			if len(sums) >= tensorMaxElements {
				return GateRouteDecision{Authority: "UNADMITTED"}, fmt.Errorf("route vector exceeds bound")
			}
			s = &acc{eligible: p.Eligible, q: [4]*big.Rat{new(big.Rat), new(big.Rat), new(big.Rat), new(big.Rat)}}
			sums[p.Backend] = s
		} else if s.eligible != p.Eligible {
			return GateRouteDecision{Authority: "UNADMITTED"}, fmt.Errorf("conflicting eligibility")
		}
		for i, x := range []string{p.A, p.B, p.C, p.D} {
			v, valid := tensorNumber(x)
			if !valid {
				return GateRouteDecision{Authority: "UNADMITTED"}, fmt.Errorf("invalid path coefficient")
			}
			s.q[i].Add(s.q[i], v)
		}
	}
	vector := make([]GateRouteAmplitude, 0, len(sums))
	for key, s := range sums {
		vector = append(vector, GateRouteAmplitude{Backend: key, Eligible: s.eligible, A: s.q[0].RatString(), B: s.q[1].RatString(), C: s.q[2].RatString(), D: s.q[3].RatString()})
	}
	return GateRouteReadout(vector, mode, seed)
}
