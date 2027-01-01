// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
package main

import (
	"bytes"
	"crypto/sha256"
	"os"
	"path/filepath"
	"testing"
)

func BenchmarkT3OperatorAdmission(b *testing.B) {
	dir := os.Getenv("T3_BENCH_DIR")
	if dir == "" {
		b.Skip("set T3_BENCH_DIR to qualified operator shard")
	}
	read := func(name string) []byte {
		v, e := trainingRead(filepath.Join(dir, name))
		if e != nil {
			b.Fatal(e)
		}
		return v
	}
	raw := read("policy.tsv")
	source := read("source.sha256")
	expected := read("expected.tsv")
	candidate := read("candidate.tsv")
	anchor, ok := trainingDigest(os.Getenv("T3_BENCH_ANCHOR"))
	if !ok {
		b.Fatal("anchor required")
	}
	p, e := parseTrainingPolicy(raw, anchor, sha256.Sum256(source), sha256.Sum256(expected))
	if e != nil {
		b.Fatal(e)
	}
	ref, e := parseOperatorReference(expected)
	if e != nil {
		b.Fatal(e)
	}
	positive, negative := read("admitted/positive.bin"), read("admitted/counterexamples.bin")
	b.ReportAllocs()
	b.SetBytes(int64(len(candidate)))
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		g, n, r, e := admitOperator(candidate, p, ref)
		gb, nb := trainingStream(g), trainingStream(n)
		b.StopTimer()
		if e != nil || r.Positive != len(ref) || !bytes.Equal(gb, positive) || !bytes.Equal(nb, negative) {
			b.Fatal("operator admission output mismatch")
		}
		b.StartTimer()
	}
	b.StopTimer()
	b.ReportMetric(float64(len(ref)), "relations/op")
}
