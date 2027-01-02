// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Bounded mathematical objective-selection derivative of AutomatedOperator.
// No external actions, node operation, signatures, or World Tick authority.
package main

import (
	"crypto/sha256"
	"fmt"
	"math/big"
	"strconv"
	"strings"
)

const objectiveBudget uint32 = 200000
const objectiveRelax uint32 = 10000
const objectiveMaxCandidates = 32
const objectiveMaxHistory = 256

type objectiveCandidate struct {
	Key            trainingKey
	Cost, Priority uint32
}
type objectiveEvidence struct {
	Record trainingRecord
	Digest [32]byte
}
type objectiveObservation struct {
	Candidate objectiveCandidate
	Evidence  objectiveEvidence
}
type objectiveState struct {
	Budget  uint32
	History []objectiveObservation
	Pending *objectiveObservation
}

func newObjectiveState() *objectiveState { return &objectiveState{Budget: objectiveBudget} }
func objectiveIdentity(c objectiveCandidate) [3][32]byte {
	return [3][32]byte{sha256.Sum256([]byte(fmt.Sprintf("ECA-RING:%d:%s", c.Key.Rule, c.Key.Initial))), sha256.Sum256([]byte(fmt.Sprintf("ECA-RING:PERIODIC:WIDTH:%d", len(c.Key.Initial)))), sha256.Sum256([]byte("ECA-RING:EXACT-NEXT-STATE-V1"))}
}

// Historical eight-place hash-prefix match score, computed on real declared
// symbolic expressions, not generated fake hashes or proof hashes. This is
// a finite descriptor similarity heuristic, not semantic equivalence.
func objectiveSimilarity(a, b objectiveCandidate) int {
	x, y := objectiveIdentity(a), objectiveIdentity(b)
	n := 0
	for i := 0; i < 3; i++ {
		for j := 0; j < 8; j++ {
			if x[i][j] == y[i][j] {
				n++
			}
		}
	}
	return n
}
func (s *objectiveState) novelty(c objectiveCandidate) *big.Rat {
	m := 0
	for _, h := range s.History {
		if k := objectiveSimilarity(c, h.Candidate); k > m {
			m = k
		}
	}
	return big.NewRat(int64(24-m), 24)
}
func (s *objectiveState) score(c objectiveCandidate) *big.Rat {
	novel := s.novelty(c)
	cost := big.NewRat(int64(c.Cost), int64(objectiveBudget))
	tight := new(big.Rat).Sub(big.NewRat(1, 1), cost)
	r := new(big.Rat).Mul(big.NewRat(2, 5), novel)
	r.Add(r, new(big.Rat).Mul(big.NewRat(1, 5), tight))
	r.Add(r, new(big.Rat).Mul(big.NewRat(1, 5), cost))
	r.Add(r, big.NewRat(1, 5))
	return r
}
func validObjectiveCandidate(c objectiveCandidate) bool {
	return c.Cost <= objectiveBudget && c.Priority <= 99 && len(c.Key.Initial) >= 3 && len(c.Key.Initial) <= 64 && trainingBits(c.Key.Initial)
}
func (s *objectiveState) selectCandidate(cs []objectiveCandidate, qualified map[trainingKey]objectiveEvidence) (*objectiveObservation, *big.Rat, int, error) {
	if s.Pending != nil {
		return nil, nil, 0, fmt.Errorf("objective pending")
	}
	if s.Budget > objectiveBudget || len(s.History) >= objectiveMaxHistory || len(cs) > objectiveMaxCandidates {
		return nil, nil, 0, fmt.Errorf("objective resource bound")
	}
	seen := map[trainingKey]bool{}
	for _, c := range cs {
		if !validObjectiveCandidate(c) || seen[c.Key] {
			return nil, nil, 0, fmt.Errorf("invalid or duplicate objective")
		}
		seen[c.Key] = true
	}
	used := map[trainingKey]bool{}
	for _, h := range s.History {
		used[h.Candidate.Key] = true
	}
	var best *objectiveObservation
	var score *big.Rat
	eligible := 0
	for _, c := range cs {
		e, ok := qualified[c.Key]
		if !ok || e.Record.Key != c.Key || !trainingValid(e.Record) || e.Record.Status != trainingEqual || e.Record.Origin != trainingNativeOrigin || e.Digest == ([32]byte{}) || used[c.Key] || c.Cost > s.Budget {
			continue
		}
		eligible++
		v := s.score(c)
		if best == nil || v.Cmp(score) >= 0 { // original ordered last-max tie convention
			best = &objectiveObservation{c, e}
			score = v
		}
	}
	if best == nil {
		if objectiveBudget-s.Budget < objectiveRelax {
			s.Budget = objectiveBudget
		} else {
			s.Budget += objectiveRelax
		}
		return nil, nil, eligible, nil
	}
	s.Budget -= best.Candidate.Cost
	s.Pending = best
	copyObs := *best
	return &copyObs, score, eligible, nil
}

// A completed local observation must match the verified record identity. A
// mismatch does not clear a pending request or insert anything into history.
func (s *objectiveState) complete(key trainingKey, digest [32]byte) error {
	if s.Pending == nil || s.Pending.Candidate.Key != key || s.Pending.Evidence.Digest != digest || len(s.History) >= objectiveMaxHistory {
		return fmt.Errorf("objective result does not match pending qualified evidence")
	}
	s.History = append(s.History, *s.Pending)
	s.Pending = nil
	return nil
}

// The plan is bounded and independently pinned by the caller and source
// manifest. It contains only mathematical ECA fixture candidates.
func parseObjectivePlan(raw []byte) ([][]objectiveCandidate, error) {
	var out [][]objectiveCandidate
	e := trainingLines(raw, func(line string) error {
		f := strings.Split(line, "\t")
		if len(f) != 5 {
			return fmt.Errorf("objective plan fields")
		}
		ep, e := strconv.ParseUint(f[0], 10, 16)
		if e != nil || strconv.FormatUint(ep, 10) != f[0] || ep >= objectiveMaxHistory {
			return fmt.Errorf("objective epoch")
		}
		r, ok := trainingRule(f[1])
		cost, e := strconv.ParseUint(f[3], 10, 32)
		if e != nil || strconv.FormatUint(cost, 10) != f[3] {
			return fmt.Errorf("objective cost")
		}
		pr, e := strconv.ParseUint(f[4], 10, 32)
		if e != nil || strconv.FormatUint(pr, 10) != f[4] {
			return fmt.Errorf("objective priority")
		}
		c := objectiveCandidate{trainingKey{r, f[2]}, uint32(cost), uint32(pr)}
		if !ok || !validObjectiveCandidate(c) {
			return fmt.Errorf("invalid objective")
		}
		if int(ep) == len(out) {
			out = append(out, []objectiveCandidate{})
		}
		if len(out) == 0 || int(ep) != len(out)-1 || len(out[ep]) >= objectiveMaxCandidates {
			return fmt.Errorf("objective epoch ordering or candidate bound")
		}
		for _, v := range out[ep] {
			if v.Key == c.Key {
				return fmt.Errorf("duplicate candidate")
			}
		}
		out[ep] = append(out[ep], c)
		return nil
	})
	return out, e
}
