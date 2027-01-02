// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
package main

import (
	"crypto/sha256"
	"testing"
)

func vaultFixture() VaultBinding {
	return VaultBinding{ReportSource: 101, ReportDestination: 102, ManifestSource: 201, ManifestDestination: 202, ReportDigest: sha256.Sum256([]byte("synthetic report")), ManifestDigest: sha256.Sum256([]byte("synthetic manifest"))}
}
func TestVaultPlan(t *testing.T) {
	c := gateJobFixture(t)
	b := vaultFixture()
	m, e := ProjectVaultJobs(c, 8, 9, b)
	if e != nil {
		t.Fatal(e)
	}
	ops := []uint16{JCLOpcodeSubmit, JCLOpcodeAwait, JCLOpcodeConditional, JCLOpcodeSubmit, JCLOpcodeAwait}
	for i, j := range m.Instructions {
		if j.OpCode != ops[i] || j.InstructionID != uint32(i+1) {
			t.Fatal("op order")
		}
	}
	f, d, e := EncodeVaultJobFrame(c, m, b)
	if e != nil {
		t.Fatal(e)
	}
	c2, m2, e := DecodeVaultJobFrame(f, b, d)
	if e != nil || c2.CircuitID != c.CircuitID || m2.InstructionCount != 5 {
		t.Fatal("round trip", e)
	}
	f2, d2, e := EncodeVaultJobFrame(c2, m2, b)
	if e != nil || string(f) != string(f2) || d != d2 {
		t.Fatal("canonical roundtrip")
	}
	if m2.MaxRetries != 0 {
		t.Fatal("retry")
	}
	if _, _, e = DecodeGateJobFrame(f, d); e == nil {
		t.Fatal("cross namespace")
	}
}
func TestVaultNegativeBindings(t *testing.T) {
	c := gateJobFixture(t)
	b := vaultFixture()
	m, _ := ProjectVaultJobs(c, 8, 9, b)
	f, d, _ := EncodeVaultJobFrame(c, m, b)
	for i, mut := range []func(*VaultBinding){func(x *VaultBinding) { x.ReportDestination = x.ReportSource }, func(x *VaultBinding) { x.ManifestDestination = 0 }, func(x *VaultBinding) { x.ReportDigest = [32]byte{} }, func(x *VaultBinding) { x.ManifestSource = x.ReportSource }} {
		x := b
		mut(&x)
		if _, e := ProjectVaultJobs(c, 8, 9, x); e == nil {
			t.Fatalf("binding %d", i)
		}
	}
	for i, mut := range []func(*JCLManifest){func(x *JCLManifest) { x.Instructions[2].Arguments[1] = 1 }, func(x *JCLManifest) { x.Instructions[2].Arguments[2] = 5 }, func(x *JCLManifest) { x.Instructions[2].OpCode = JCLOpcodeParallel }, func(x *JCLManifest) { x.Instructions[0].Arguments[1] = 101 }, func(x *JCLManifest) { x.MaxRetries = 1 }, func(x *JCLManifest) { x.InstructionCount = 4 }, func(x *JCLManifest) { x.Instructions[3].ControlFlags = 1 }} {
		x, _ := ProjectVaultJobs(c, 8, 9, b)
		mut(x)
		if _, _, e := EncodeVaultJobFrame(c, x, b); e == nil {
			t.Fatalf("plan %d", i)
		}
	}
	mismatch := b
	mismatch.ReportDigest = sha256.Sum256([]byte("different"))
	if _, _, e := DecodeVaultJobFrame(f, mismatch, d); e == nil {
		t.Fatal("digest change")
	}
	if _, _, e := DecodeVaultJobFrame(f, b, sha256.Sum256(f)); e == nil {
		t.Fatal("undomained")
	}
	f[len(f)-1] ^= 1
	if _, _, e := DecodeVaultJobFrame(f, b, d); e == nil {
		t.Fatal("tamper")
	}
}
func TestVaultContinuation(t *testing.T) {
	b := vaultFixture()
	none := VaultCopyResult{}
	running := VaultCopyResult{Status: VaultRunning}
	rGood := VaultCopyResult{Status: VaultSucceeded, NewDestination: true, Digest: b.ReportDigest}
	mGood := VaultCopyResult{Status: VaultSucceeded, NewDestination: true, Digest: b.ManifestDigest}
	wrong := rGood
	wrong.Digest = b.ManifestDigest
	overwrite := rGood
	overwrite.NewDestination = false
	rc := rGood
	rc.ExitCode = 4
	cases := []struct {
		r, m VaultCopyResult
		want VaultNext
	}{{none, none, VaultAwaitReport}, {running, none, VaultAwaitReport}, {VaultCopyResult{Status: VaultFailed, ExitCode: 8}, none, VaultSkipManifest}, {VaultCopyResult{Status: VaultTimeout}, none, VaultSkipManifest}, {VaultCopyResult{Status: VaultBlocked}, none, VaultSkipManifest}, {wrong, none, VaultSkipManifest}, {overwrite, none, VaultSkipManifest}, {rc, none, VaultSkipManifest}, {rGood, none, VaultSubmitManifest}, {rGood, running, VaultAwaitManifest}, {rGood, mGood, VaultLocalCopiesComplete}, {rGood, VaultCopyResult{Status: VaultFailed}, VaultManifestFailed}, {none, mGood, VaultReject}, {wrong, mGood, VaultReject}, {VaultCopyResult{Status: 99}, none, VaultReject}}
	for i, x := range cases {
		if got := NextVaultStep(b, x.r, x.m); got != x.want {
			t.Fatalf("case %d got %d want %d", i, got, x.want)
		}
	}
}
