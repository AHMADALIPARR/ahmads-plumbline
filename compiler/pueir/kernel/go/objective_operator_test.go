// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
package main

import (
	"crypto/sha256"
	"testing"
)

func objFixture(rule uint8, seed string, cost uint32) (objectiveCandidate, objectiveEvidence) {
	key := trainingKey{rule, seed}
	c := objectiveCandidate{key, cost, 0}
	r := trainingRecord{Key: key, Result: seed, Expected: seed, Status: trainingEqual, Origin: trainingNativeOrigin}
	return c, objectiveEvidence{r, sha256.Sum256([]byte(seed))}
}
func TestObjectiveControls(t *testing.T) {
	c, e := objFixture(90, "010101", 200000)
	d, f := objFixture(30, "001011", 200000)
	q := map[trainingKey]objectiveEvidence{c.Key: e, d.Key: f}
	s := newObjectiveState()
	o, v, n, err := s.selectCandidate([]objectiveCandidate{c, d}, q)
	if err != nil || o == nil || o.Candidate != d || v.RatString() != "4/5" || n != 2 || s.Budget != 0 {
		t.Fatal("last-max or budget", o, v, n, err)
	}
	if _, _, _, err = s.selectCandidate([]objectiveCandidate{c}, q); err == nil {
		t.Fatal("pending overwrite")
	}
	if s.complete(d.Key, [32]byte{}) == nil || s.Pending == nil || len(s.History) != 0 {
		t.Fatal("bad proof admitted")
	}
	if s.complete(c.Key, e.Digest) == nil {
		t.Fatal("wrong objective")
	}
	if s.complete(d.Key, f.Digest) != nil || len(s.History) != 1 {
		t.Fatal("complete")
	}
	if s.complete(d.Key, f.Digest) == nil {
		t.Fatal("replayed result")
	}
	o, _, n, err = s.selectCandidate([]objectiveCandidate{c, d}, q)
	if err != nil || o != nil || n != 0 || s.Budget != 10000 {
		t.Fatal("bounded refill")
	}
	s.Budget = 195000
	o, _, _, err = s.selectCandidate(nil, q)
	if err != nil || o != nil || s.Budget != objectiveBudget {
		t.Fatal("cap")
	}
	s.Budget = objectiveBudget + 1
	if _, _, _, err = s.selectCandidate(nil, q); err == nil {
		t.Fatal("invalid budget")
	}
	s = newObjectiveState()
	if _, _, _, err = s.selectCandidate([]objectiveCandidate{c, c}, q); err == nil {
		t.Fatal("duplicate")
	}
	if _, _, _, err = s.selectCandidate(make([]objectiveCandidate, 33), q); err == nil {
		t.Fatal("maximum candidates")
	}
	s.History = make([]objectiveObservation, 256)
	if _, _, _, err = s.selectCandidate([]objectiveCandidate{c}, q); err == nil {
		t.Fatal("history overflow")
	}
}
func TestObjectiveRejectUnqualified(t *testing.T) {
	c, e := objFixture(90, "010101", 1)
	d, f := objFixture(30, "001011", 1)
	f.Record.Status = trainingMismatch
	f.Record.Expected = "000000"
	s := newObjectiveState()
	o, _, n, err := s.selectCandidate([]objectiveCandidate{c, d}, map[trainingKey]objectiveEvidence{d.Key: f})
	if err != nil || o != nil || n != 0 {
		t.Fatal("unqualified admitted")
	}
	s = newObjectiveState()
	o, _, n, err = s.selectCandidate([]objectiveCandidate{c, d}, map[trainingKey]objectiveEvidence{c.Key: e, d.Key: f})
	if err != nil || o == nil || o.Candidate != c || n != 1 {
		t.Fatal("ranked invalid")
	}
	if s.complete(c.Key, e.Digest) != nil {
		t.Fatal("complete")
	}
	o, _, n, err = s.selectCandidate([]objectiveCandidate{c}, map[trainingKey]objectiveEvidence{c.Key: e})
	if err != nil || o != nil || n != 0 {
		t.Fatal("duplicate history")
	}
}
func TestObjectivePlanNegative(t *testing.T) {
	for _, s := range []string{"0\t90\t010\t200001\t0\n", "0\t90\t010\t0\t100\n", "1\t90\t010\t1\t0\n", "0\t90\t010\t1\t0\n0\t90\t010\t1\t0\n", "0\t90\t012\t1\t0\n", "0\t90\t010\t-1\t0\n"} {
		if _, e := parseObjectivePlan([]byte(s)); e == nil {
			t.Fatal("bad plan")
		}
	}
}
