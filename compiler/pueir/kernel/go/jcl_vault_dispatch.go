// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
package main

import (
	"context"
	"fmt"
)

// VaultOpcodeBackend is an explicitly authorized, single-attempt execution
// boundary. Submit must enforce artifact identity, source digest, fresh
// destination and applicable leases before doing I/O. Await must return an
// independently verified terminal receipt, not merely a scheduler exit code.
// The dispatcher does not issue authority or implement retries.
type VaultOpcodeBackend interface {
	Submit(ctx context.Context, jobID, instructionID, source, destination uint32, digest [32]byte) error
	Await(ctx context.Context, jobID, submitID uint32) (VaultCopyResult, error)
}

type VaultOpcodeExecution struct {
	Attempted []uint32
	Report, Manifest VaultCopyResult
	Next VaultNext
}

// DispatchVaultOpcodes executes the existing bounded five-instruction vault
// frame. The expected digest and binding must come from trusted policy, not
// from untrusted frame metadata. Gate jobs are never auto-dispatched here.
// Backend errors or nonterminal awaits stop execution. The returned trace is
// diagnostic only and must not be used as a restart or WORM receipt.
func DispatchVaultOpcodes(ctx context.Context, frame []byte, b VaultBinding, expected [32]byte, backend VaultOpcodeBackend) (VaultOpcodeExecution, error) {
	out := VaultOpcodeExecution{Next: VaultReject}
	if ctx == nil || backend == nil {
		return out, fmt.Errorf("vault context and backend required")
	}
	_, m, err := DecodeVaultJobFrame(frame, b, expected)
	if err != nil {
		return out, err
	}
	receipts := make(map[uint32]VaultCopyResult, 2)
	submitted := make(map[uint32]bool, 2)
	for _, inst := range m.Instructions {
		if err := ctx.Err(); err != nil {
			return out, err
		}
		out.Attempted = append(out.Attempted, inst.InstructionID)
		switch inst.OpCode {
		case JCLOpcodeSubmit:
			var digest [32]byte
			switch inst.InstructionID {
			case 1:
				digest = b.ReportDigest
			case 4:
				if NextVaultStep(b, out.Report, out.Manifest) != VaultSubmitManifest {
					return out, fmt.Errorf("manifest submission not permitted")
				}
				digest = b.ManifestDigest
			default:
				return out, fmt.Errorf("unexpected vault submit")
			}
			if submitted[inst.InstructionID] {
				return out, fmt.Errorf("duplicate submit")
			}
			submitted[inst.InstructionID] = true
			if err := backend.Submit(ctx, m.JobID, inst.InstructionID, inst.Arguments[0], inst.Arguments[1], digest); err != nil {
				return out, fmt.Errorf("vault submit %d: %w", inst.InstructionID, err)
			}
		case JCLOpcodeAwait:
			target := inst.Arguments[0]
			if !submitted[target] {
				return out, fmt.Errorf("await without submit")
			}
			r, err := backend.Await(ctx, m.JobID, target)
			if err != nil {
				return out, fmt.Errorf("vault await %d: %w", target, err)
			}
			if r.Status == VaultNotRun || r.Status == VaultRunning || r.Status > VaultBlocked {
				return out, fmt.Errorf("vault await %d lacks terminal receipt", target)
			}
			receipts[inst.InstructionID] = r
			switch target {
			case 1:
				out.Report = r
			case 4:
				out.Manifest = r
			default:
				return out, fmt.Errorf("unexpected vault await target")
			}
		case JCLOpcodeConditional:
			r, ok := receipts[inst.Arguments[0]]
			if !ok {
				return out, fmt.Errorf("conditional without completed await")
			}
			_, success := vaultStatus(r, b.ReportDigest)
			if !success || r.ExitCode != int(inst.Arguments[1]) {
				out.Next = VaultSkipManifest
				return out, nil
			}
			// DecodeVaultJobFrame has already checked the true target is
			// the next instruction (4), not an arbitrary branch.
			if inst.Arguments[2] != inst.InstructionID+1 {
				return out, fmt.Errorf("unexpected conditional target")
			}
		default:
			return out, fmt.Errorf("unsupported vault control opcode %d", inst.OpCode)
		}
	}
	out.Next = NextVaultStep(b, out.Report, out.Manifest)
	if out.Next != VaultLocalCopiesComplete && out.Next != VaultManifestFailed {
		return out, fmt.Errorf("incomplete vault dispatch")
	}
	return out, nil
}
