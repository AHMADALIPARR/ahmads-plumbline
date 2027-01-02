// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
package main

import (
	"crypto/sha256"
	"fmt"
	"os"
	"path/filepath"
	"strings"
)

func runObjectiveSelection(args []string) error {
	if len(args) != 9 {
		return fmt.Errorf("usage: --objective-select POLICY POLICY_SHA SOURCE_MANIFEST EXPECTED POSITIVE NEGATIVE PLAN PLAN_SHA NEW_OUT")
	}
	anchor, ok := trainingDigest(args[1])
	if !ok {
		return fmt.Errorf("objective policy anchor")
	}
	planPin, ok := trainingDigest(args[7])
	if !ok {
		return fmt.Errorf("objective plan anchor")
	}
	policy, e := trainingRead(args[0])
	if e != nil {
		return e
	}
	source, e := trainingRead(args[2])
	if e != nil {
		return e
	}
	refRaw, e := trainingRead(args[3])
	if e != nil {
		return e
	}
	p, e := parseTrainingPolicy(policy, anchor, sha256.Sum256(source), sha256.Sum256(refRaw))
	if e != nil {
		return e
	}
	refs, e := parseTrainingReference(refRaw)
	if e != nil {
		return e
	}
	plan, e := trainingRead(args[6])
	if e != nil {
		return e
	}
	if sha256.Sum256(plan) != planPin || !strings.Contains(string(source), fmt.Sprintf("%x  objective-plan.tsv\n", planPin)) {
		return fmt.Errorf("objective plan not in trusted manifest")
	}
	epochs, e := parseObjectivePlan(plan)
	if e != nil {
		return e
	}
	positive, e := trainingRead(args[4])
	if e != nil {
		return e
	}
	negative, e := trainingRead(args[5])
	if e != nil {
		return e
	}
	if _, e = checkTrainingStream(negative, p, refs, trainingMismatch); e != nil {
		return e
	}
	qualified := map[trainingKey]objectiveEvidence{}
	if _, e = walkTrainingStream(positive, p, refs, trainingEqual, func(r trainingRecord, d []byte) error {
		var digest [32]byte
		copy(digest[:], d)
		if _, exists := qualified[r.Key]; exists {
			return fmt.Errorf("duplicate verified objective")
		}
		qualified[r.Key] = objectiveEvidence{r, digest}
		return nil
	}); e != nil {
		return e
	}
	s := newObjectiveState()
	var ledger, selected strings.Builder
	for epoch, cs := range epochs {
		before := s.Budget
		o, score, n, e := s.selectCandidate(cs, qualified)
		if e != nil {
			return e
		}
		if o == nil {
			fmt.Fprintf(&ledger, "%d\tABSTAIN\t%d\t%d\t%d\t-\n", epoch, before, s.Budget, n)
			continue
		}
		c := o.Candidate
		fmt.Fprintf(&ledger, "%d\tSELECT\t%d\t%d\t%d\t%s\n", epoch, before, s.Budget, n, score.RatString())
		if e = s.complete(c.Key, o.Evidence.Digest); e != nil {
			return e
		}
		fmt.Fprintf(&selected, "%d\t%d\t%s\t%s\t%x\n", epoch, c.Key.Rule, c.Key.Initial, o.Evidence.Record.Result, o.Evidence.Digest)
	}
	if e = os.Mkdir(args[8], 0700); e != nil {
		return e
	}
	for name, data := range map[string]string{"ledger.tsv": ledger.String(), "selected.tsv": selected.String()} {
		if e = os.WriteFile(filepath.Join(args[8], name), []byte(data), 0600); e != nil {
			return e
		}
	}
	fmt.Printf("SELECTED_LOCAL_OBJECTIVES\t%d\nFINAL_BUDGET_UNITS\t%d\nWORLD_TICKS_COMMITTED\t0\n", len(s.History), s.Budget)
	return nil
}
