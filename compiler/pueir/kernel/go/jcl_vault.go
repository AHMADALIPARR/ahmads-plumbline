// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Typed plan projection of Bio-Semantics templates/vault.jcl. No file I/O,
// authority registry, scheduler or general JCL interpreter is introduced.
package main

import (
	"crypto/sha256"
	"fmt"
)

const vaultDomain = "PLUMBLINE-JCL-VAULT-PLAN-1\x00"
const vaultTemplateSHA = "bde899bc2fa7c9430942d3b02d7cec4992c29560f47186eb9b73fd10311f49bc"

// VaultBinding is supplied by the existing source/manifest policy. Artifact IDs
// are not authority tokens. Destinations must be fresh at actual dispatch.
type VaultBinding struct {
	ReportSource, ReportDestination, ManifestSource, ManifestDestination uint32
	ReportDigest, ManifestDigest                                         [32]byte
}

func (b VaultBinding) validate() error {
	seen := map[uint32]bool{}
	for _, v := range []uint32{b.ReportSource, b.ReportDestination, b.ManifestSource, b.ManifestDestination} {
		if v == 0 || seen[v] {
			return fmt.Errorf("vault artifact IDs must be nonzero and distinct")
		}
		seen[v] = true
	}
	if b.ReportDigest == ([32]byte{}) || b.ManifestDigest == ([32]byte{}) {
		return fmt.Errorf("vault source digests required")
	}
	return nil
}

// ProjectVaultJobs maps COPYREP, its status, COND=(0,NE,COPYREP), COPYMAN
// and its status to existing control opcodes. The conditional operand tuple
// means [completed await instruction, expected return code, true target].
// False terminates the plan without submitting the manifest copy.
func ProjectVaultJobs(c *QuipperCircuit, manifestID, jobID uint32, b VaultBinding) (*JCLManifest, error) {
	if c == nil || ValidateCanonicalCircuit(c) != ErrNone || manifestID == 0 || jobID == 0 {
		return nil, fmt.Errorf("vault requires actual bound circuit and job IDs")
	}
	if e := b.validate(); e != nil {
		return nil, e
	}
	m := NewJCLManifest(manifestID, jobID, c.CircuitID)
	m.MaxRetries = 0 // no implicit retry or overwrite
	specs := []struct {
		op   uint16
		args []uint32
	}{{JCLOpcodeSubmit, []uint32{b.ReportSource, b.ReportDestination}}, {JCLOpcodeAwait, []uint32{1}}, {JCLOpcodeConditional, []uint32{2, 0, 4}}, {JCLOpcodeSubmit, []uint32{b.ManifestSource, b.ManifestDestination}}, {JCLOpcodeAwait, []uint32{4}}}
	for i, s := range specs {
		j := NewJCLInstruction(uint32(i+1), s.op)
		for _, a := range s.args {
			if e := j.AddArgument(a); e != nil {
				return nil, e
			}
		}
		if e := m.AddInstruction(*j); e != nil {
			return nil, e
		}
	}
	return m, nil
}
func ValidateVaultJobs(c *QuipperCircuit, m *JCLManifest, b VaultBinding) error {
	if ValidateCanonicalManifest(m) != ErrNone {
		return fmt.Errorf("vault manifest shape")
	}
	want, e := ProjectVaultJobs(c, m.ManifestID, m.JobID, b)
	if e != nil {
		return e
	}
	if m.CircuitID != want.CircuitID || m.InstructionCount != want.InstructionCount || len(m.Instructions) != len(want.Instructions) || m.MaxRetries != 0 || m.RetryPolicy != 0 {
		return fmt.Errorf("vault header mismatch")
	}
	for i, j := range m.Instructions {
		w := want.Instructions[i]
		if j.Validate() != nil || j.InstructionID != w.InstructionID || j.OpCode != w.OpCode || j.ControlFlags != 0 || j.ArgumentCount != w.ArgumentCount || len(j.Arguments) != len(w.Arguments) {
			return fmt.Errorf("vault step %d shape", i)
		}
		for k, a := range j.Arguments {
			if a != w.Arguments[k] {
				return fmt.Errorf("vault step %d operand", i)
			}
		}
	}
	return nil
}
func vaultDigest(frame []byte, b VaultBinding) [32]byte {
	h := sha256.New()
	h.Write([]byte(vaultDomain))
	h.Write([]byte(vaultTemplateSHA))
	h.Write(b.ReportDigest[:])
	h.Write(b.ManifestDigest[:])
	h.Write(frame)
	var d [32]byte
	copy(d[:], h.Sum(nil))
	return d
}

// Only the existing complete v2 circuit/manifest serializer is used. This lane
// does not invent a dummy circuit for a classical-only job or change v2.
func EncodeVaultJobFrame(c *QuipperCircuit, m *JCLManifest, b VaultBinding) ([]byte, [32]byte, error) {
	if e := ValidateVaultJobs(c, m, b); e != nil {
		return nil, [32]byte{}, e
	}
	f, e := MarshalV2(c, m)
	if e != nil {
		return nil, [32]byte{}, e
	}
	return f, vaultDigest(f, b), nil
}
func DecodeVaultJobFrame(frame []byte, b VaultBinding, expected [32]byte) (*QuipperCircuit, *JCLManifest, error) {
	if vaultDigest(frame, b) != expected {
		return nil, nil, fmt.Errorf("vault domain/plan digest mismatch")
	}
	c, m, code, e := UnmarshalV2(frame)
	if e != nil || code != ErrNone {
		return nil, nil, fmt.Errorf("vault v2 decode: %v (%v)", e, code)
	}
	if e = ValidateVaultJobs(c, m, b); e != nil {
		return nil, nil, e
	}
	return c, m, nil
}

// Pure status classification for a caller-provided, independently verified
// copy receipt. No path access occurs here, no result is an ATS commitment.
type VaultCopyStatus uint8

const (
	VaultNotRun VaultCopyStatus = iota
	VaultRunning
	VaultSucceeded
	VaultFailed
	VaultTimeout
	VaultBlocked
)

type VaultCopyResult struct {
	Status         VaultCopyStatus
	ExitCode       int
	Digest         [32]byte
	NewDestination bool
}
type VaultNext uint8

const (
	VaultReject VaultNext = iota
	VaultAwaitReport
	VaultSkipManifest
	VaultSubmitManifest
	VaultAwaitManifest
	VaultLocalCopiesComplete
	VaultManifestFailed
)

func vaultStatus(r VaultCopyResult, want [32]byte) (done, ok bool) {
	switch r.Status {
	case VaultNotRun, VaultRunning:
		return false, false
	case VaultSucceeded:
		return true, r.ExitCode == 0 && r.NewDestination && r.Digest == want
	case VaultFailed, VaultTimeout, VaultBlocked:
		return true, false
	default:
		return true, false
	}
}

// NextVaultStep describes only the next bounded plan state. The dispatcher
// still must verify fresh destinations, actual receipts and required leases.
func NextVaultStep(b VaultBinding, report, manifest VaultCopyResult) VaultNext {
	if b.validate() != nil || report.Status > VaultBlocked || manifest.Status > VaultBlocked {
		return VaultReject
	}
	rd, rok := vaultStatus(report, b.ReportDigest)
	if !rd {
		if manifest.Status != VaultNotRun {
			return VaultReject
		}
		return VaultAwaitReport
	}
	if !rok {
		if manifest.Status != VaultNotRun {
			return VaultReject
		}
		return VaultSkipManifest
	}
	if manifest.Status == VaultNotRun {
		return VaultSubmitManifest
	}
	md, mok := vaultStatus(manifest, b.ManifestDigest)
	if !md {
		return VaultAwaitManifest
	}
	if !mok {
		return VaultManifestFailed
	}
	return VaultLocalCopiesComplete
}
