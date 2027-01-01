// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
package main

import (
	"bytes"
	"crypto/sha256"
	"os"
	"path/filepath"
	"testing"
)

// The actual blind-training shard is supplied by the qualified caller.
// This deliberately uses the existing admission and frame codec.
func t1BenchShard(b *testing.B) (trainingPolicy, map[trainingKey]string, []byte, []byte) {
	b.Helper()
	dir := os.Getenv("T1_BENCH_DIR")
	if dir == "" {
		b.Skip("set T1_BENCH_DIR to a qualified T1 shard")
	}
	read := func(name string) []byte {
		d, e := trainingRead(filepath.Join(dir, name))
		if e != nil {
			b.Fatal(e)
		}
		return d
	}
	policy := read("policy.tsv")
	anchor, ok := trainingDigest(os.Getenv("T1_BENCH_POLICY_SHA256"))
	if !ok {
		b.Fatal("trusted policy anchor required")
	}
	source, ref := read("sources.sha256"), read("train-reference.tsv")
	p, e := parseTrainingPolicy(policy, anchor, sha256.Sum256(source), sha256.Sum256(ref))
	if e != nil {
		b.Fatal(e)
	}
	r, e := parseTrainingReference(ref)
	if e != nil {
		b.Fatal(e)
	}
	return p, r, read("candidate.tsv"), read("clean/positive.bin")
}

func BenchmarkT1Admission(b *testing.B) {
	p, ref, candidate, expected := t1BenchShard(b)
	b.ReportAllocs()
	b.SetBytes(int64(len(candidate)))
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		pos, neg, report, e := admitTraining(candidate, p, ref)
		stream := trainingStream(pos)
		b.StopTimer()
		if e != nil || len(neg) != 0 || report.Positive != 768 || !bytes.Equal(stream, expected) {
			b.Fatal("admission output mismatch")
		}
		b.StartTimer()
	}
	b.StopTimer()
	b.ReportMetric(768, "records/op")
}

func BenchmarkT1Serialization(b *testing.B) {
	p, ref, _, expected := t1BenchShard(b)
	var records []trainingRecord
	_, e := walkTrainingStream(expected, p, ref, trainingEqual, func(r trainingRecord, _ []byte) error { records = append(records, r); return nil })
	if e != nil || len(records) != 768 {
		b.Fatal("qualified record decode failed")
	}
	b.ReportAllocs()
	b.SetBytes(int64(len(expected)))
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		frames := make([][]byte, 0, len(records))
		for _, r := range records {
			f, e := marshalTraining(r)
			if e != nil {
				b.Fatal(e)
			}
			frames = append(frames, f)
		}
		stream := trainingStream(frames)
		b.StopTimer()
		if !bytes.Equal(stream, expected) {
			b.Fatal("serialization output mismatch")
		}
		b.StartTimer()
	}
	b.StopTimer()
	b.ReportMetric(768, "records/op")
}
