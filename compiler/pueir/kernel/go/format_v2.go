// Complete record serialization, versioned extension (PUEIR-002
// section 6). Go standard library only. The existing v1 format in
// Turing.go is PRESERVED as a documented historical format and is not
// changed: it serializes gate and wire records but omits circuit
// gate/wire lists and manifest instruction lists, and carries no
// magic, version or checksum. This file adds a v2 envelope in the
// isolated workspace only.
//
// V2 LAYOUT (all integers big-endian, matching v1 byte order):
//   magic            uint32  0x5149505F ("QIP_", MagicHeaderQuipper)
//   version          uint16  2
//   circuitId        uint32
//   gateCount        uint32
//   wireCount        uint32
//   depth            uint32
//   qubitCount       uint32
//   classicalBitCount uint32
//   gates            gateCount x [len uint32][gate record, v1 encoding]
//   wires            wireCount x [len uint32][wire record, 44 bytes]
//   manifestFlag     uint8   0 = absent, 1 = present
//   [if present]
//     manifestId     uint32
//     jobId          uint32
//     manifestCircuitId uint32
//     instructionCount uint32
//     priority       uint16
//     deadline       uint64
//     retryPolicy    uint16
//     maxRetries     uint16
//     timeoutMs      uint32
//     resourceRequest uint32
//     instructions   instructionCount x [len uint32][instruction, v1]
//   crc32            uint32  CRC32-IEEE over ALL preceding bytes
//   sha256           [32]byte SHA-256 over ALL preceding bytes
//     (the same range as the CRC32: magic through the end of the
//     manifest section. CRC32 is error detection only, not
//     authentication; SHA-256 without a trusted signature does not
//     establish authorship.)
//
// Decoding rejects: incorrect magic (ErrInvalidMagic), unsupported
// version (ErrUnsupportedVersion), truncated records, invalid
// lengths, trailing bytes, and checksum mismatches
// (ErrChecksumMismatch). A v1 record has no magic and is therefore
// rejected as ErrInvalidMagic by this decoder, by design.
package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/binary"
	"fmt"
	"hash/crc32"
)

const (
	// FormatV2Magic is the magic identifier (the declared constant,
	// now actually written and checked).
	FormatV2Magic uint32 = MagicHeaderQuipper
	// FormatV2Version is the only version this decoder accepts.
	FormatV2Version uint16 = 2
)

const v2ChecksumLen = 4 + 32 // CRC32 (4) + SHA-256 (32)

// gateEncodedLen returns the exact v1 byte length of a gate record.
func gateEncodedLen(g *QuipperGate) int {
	return 4 + 2 + 2 + 4*len(g.ControlQubits) + 2 + 4*len(g.TargetQubits) + 1 + 8
}

// instructionEncodedLen returns the exact v1 byte length of an
// instruction record.
func instructionEncodedLen(j *JCLInstruction) int {
	return 4 + 2 + 2 + 4*len(j.Arguments) + 4
}

// MarshalV2 encodes a complete circuit (with all gates and wires)
// and an optional manifest into the v2 envelope.
func MarshalV2(c *QuipperCircuit, m *JCLManifest) ([]byte, error) {
	if c == nil {
		return nil, fmt.Errorf("cannot marshal nil circuit")
	}
	if uint32(len(c.Gates)) != c.GateCount {
		return nil, fmt.Errorf("gate count mismatch: header %d, records %d", c.GateCount, len(c.Gates))
	}
	if uint32(len(c.Wires)) != c.WireCount {
		return nil, fmt.Errorf("wire count mismatch: header %d, records %d", c.WireCount, len(c.Wires))
	}
	if m != nil && uint32(len(m.Instructions)) != m.InstructionCount {
		return nil, fmt.Errorf("instruction count mismatch: header %d, records %d", m.InstructionCount, len(m.Instructions))
	}
	buf := new(bytes.Buffer)
	w := func(v interface{}) error { return binary.Write(buf, binary.BigEndian, v) }
	if err := w(FormatV2Magic); err != nil {
		return nil, err
	}
	if err := w(FormatV2Version); err != nil {
		return nil, err
	}
	for _, v := range []interface{}{c.CircuitID, c.GateCount, c.WireCount, c.Depth, c.QubitCount, c.ClassicalBitCount} {
		if err := w(v); err != nil {
			return nil, err
		}
	}
	for i := range c.Gates {
		b, err := c.Gates[i].MarshalBinary()
		if err != nil {
			return nil, err
		}
		if len(b) != gateEncodedLen(&c.Gates[i]) {
			return nil, fmt.Errorf("gate %d encoded length %d, want %d", i, len(b), gateEncodedLen(&c.Gates[i]))
		}
		if err := w(uint32(len(b))); err != nil {
			return nil, err
		}
		if _, err := buf.Write(b); err != nil {
			return nil, err
		}
	}
	for i := range c.Wires {
		b, err := c.Wires[i].MarshalBinary()
		if err != nil {
			return nil, err
		}
		if len(b) != 44 {
			return nil, fmt.Errorf("wire %d encoded length %d, want 44", i, len(b))
		}
		if err := w(uint32(len(b))); err != nil {
			return nil, err
		}
		if _, err := buf.Write(b); err != nil {
			return nil, err
		}
	}
	if m == nil {
		if err := w(uint8(0)); err != nil {
			return nil, err
		}
	} else {
		if err := w(uint8(1)); err != nil {
			return nil, err
		}
		for _, v := range []interface{}{m.ManifestID, m.JobID, m.CircuitID, m.InstructionCount, m.Priority, m.Deadline, m.RetryPolicy, m.MaxRetries, m.TimeoutMS, m.ResourceRequest} {
			if err := w(v); err != nil {
				return nil, err
			}
		}
		for i := range m.Instructions {
			b, err := m.Instructions[i].MarshalBinary()
			if err != nil {
				return nil, err
			}
			if len(b) != instructionEncodedLen(&m.Instructions[i]) {
				return nil, fmt.Errorf("instruction %d encoded length %d, want %d", i, len(b), instructionEncodedLen(&m.Instructions[i]))
			}
			if err := w(uint32(len(b))); err != nil {
				return nil, err
			}
			if _, err := buf.Write(b); err != nil {
				return nil, err
			}
		}
	}
	// Checksums cover all preceding bytes (magic through the end of
	// the manifest section), and nothing after them.
	payload := append([]byte(nil), buf.Bytes()...)
	crc := crc32.ChecksumIEEE(payload)
	sha := sha256.Sum256(payload)
	if err := w(crc); err != nil {
		return nil, err
	}
	if _, err := buf.Write(sha[:]); err != nil {
		return nil, err
	}
	return buf.Bytes(), nil
}

// UnmarshalV2 decodes a v2 envelope, verifying magic, version,
// lengths, structure and both checksums. It returns the circuit, the
// manifest (nil when absent), the TuringError code for the failure
// (ErrNone on success), and a Go error describing the failure.
func UnmarshalV2(data []byte) (*QuipperCircuit, *JCLManifest, TuringError, error) {
	fail := func(code TuringError, err error) (*QuipperCircuit, *JCLManifest, TuringError, error) {
		return nil, nil, code, err
	}
	if len(data) < 4+2+24+1+v2ChecksumLen {
		return fail(ErrInvalidMagic, fmt.Errorf("v2 record too short: %d bytes", len(data)))
	}
	payload := data[:len(data)-v2ChecksumLen]
	storedCRC := binary.BigEndian.Uint32(data[len(data)-v2ChecksumLen:])
	storedSHA := data[len(data)-32:]
	r := bytes.NewReader(payload)
	rd := func(v interface{}) error { return binary.Read(r, binary.BigEndian, v) }
	var magic uint32
	if err := rd(&magic); err != nil {
		return fail(ErrInvalidMagic, fmt.Errorf("read magic: %w", err))
	}
	if magic != FormatV2Magic {
		return fail(ErrInvalidMagic, fmt.Errorf("incorrect magic identifier: %08x", magic))
	}
	var version uint16
	if err := rd(&version); err != nil {
		return fail(ErrUnsupportedVersion, fmt.Errorf("read version: %w", err))
	}
	if version != FormatV2Version {
		return fail(ErrUnsupportedVersion, fmt.Errorf("unsupported version: %d", version))
	}
	c := &QuipperCircuit{}
	for _, v := range []interface{}{&c.CircuitID, &c.GateCount, &c.WireCount, &c.Depth, &c.QubitCount, &c.ClassicalBitCount} {
		if err := rd(v); err != nil {
			return fail(ErrInvalidMagic, fmt.Errorf("read circuit header: %w", err))
		}
	}
	// Gate records (each length-prefixed; the length must match the
	// record's own decoded shape exactly).
	if int64(c.GateCount)*19 > int64(r.Len()) {
		return fail(ErrGateCountMismatch, fmt.Errorf("gate count %d exceeds available bytes %d", c.GateCount, r.Len()))
	}
	for i := uint32(0); i < c.GateCount; i++ {
		var ln uint32
		if err := rd(&ln); err != nil {
			return fail(ErrGateCountMismatch, fmt.Errorf("read gate %d length: %w", i, err))
		}
		if ln < 19 || int64(ln) > int64(r.Len()) {
			return fail(ErrGateCountMismatch, fmt.Errorf("gate %d has invalid length %d", i, ln))
		}
		raw := make([]byte, ln)
		if _, err := r.Read(raw); err != nil {
			return fail(ErrGateCountMismatch, fmt.Errorf("read gate %d: %w", i, err))
		}
		var g QuipperGate
		if err := g.UnmarshalBinary(raw); err != nil {
			return fail(ErrInvalidGate, fmt.Errorf("decode gate %d: %w", i, err))
		}
		if gateEncodedLen(&g) != int(ln) {
			return fail(ErrGateCountMismatch, fmt.Errorf("gate %d length %d does not match its decoded shape %d", i, ln, gateEncodedLen(&g)))
		}
		c.Gates = append(c.Gates, g)
	}
	if int64(c.WireCount)*44 > int64(r.Len()) {
		return fail(ErrWireCountMismatch, fmt.Errorf("wire count %d exceeds available bytes %d", c.WireCount, r.Len()))
	}
	for i := uint32(0); i < c.WireCount; i++ {
		var ln uint32
		if err := rd(&ln); err != nil {
			return fail(ErrWireCountMismatch, fmt.Errorf("read wire %d length: %w", i, err))
		}
		if ln != 44 || int64(ln) > int64(r.Len()) {
			return fail(ErrWireCountMismatch, fmt.Errorf("wire %d has invalid length %d", i, ln))
		}
		raw := make([]byte, ln)
		if _, err := r.Read(raw); err != nil {
			return fail(ErrWireCountMismatch, fmt.Errorf("read wire %d: %w", i, err))
		}
		var w WireDeclaration
		if err := w.UnmarshalBinary(raw); err != nil {
			return fail(ErrInvalidGate, fmt.Errorf("decode wire %d: %w", i, err))
		}
		c.Wires = append(c.Wires, w)
	}
	var flag uint8
	if err := rd(&flag); err != nil {
		return fail(ErrInvalidMagic, fmt.Errorf("read manifest flag: %w", err))
	}
	var m *JCLManifest
	if flag == 1 {
		m = &JCLManifest{}
		for _, v := range []interface{}{&m.ManifestID, &m.JobID, &m.CircuitID, &m.InstructionCount, &m.Priority, &m.Deadline, &m.RetryPolicy, &m.MaxRetries, &m.TimeoutMS, &m.ResourceRequest} {
			if err := rd(v); err != nil {
				return fail(ErrInvalidMagic, fmt.Errorf("read manifest header: %w", err))
			}
		}
		if int64(m.InstructionCount)*12 > int64(r.Len()) {
			return fail(ErrGateCountMismatch, fmt.Errorf("instruction count %d exceeds available bytes %d", m.InstructionCount, r.Len()))
		}
		for i := uint32(0); i < m.InstructionCount; i++ {
			var ln uint32
			if err := rd(&ln); err != nil {
				return fail(ErrGateCountMismatch, fmt.Errorf("read instruction %d length: %w", i, err))
			}
			if ln < 12 || int64(ln) > int64(r.Len()) {
				return fail(ErrGateCountMismatch, fmt.Errorf("instruction %d has invalid length %d", i, ln))
			}
			raw := make([]byte, ln)
			if _, err := r.Read(raw); err != nil {
				return fail(ErrGateCountMismatch, fmt.Errorf("read instruction %d: %w", i, err))
			}
			var j JCLInstruction
			if err := j.UnmarshalBinary(raw); err != nil {
				return fail(ErrInvalidGate, fmt.Errorf("decode instruction %d: %w", i, err))
			}
			if instructionEncodedLen(&j) != int(ln) {
				return fail(ErrGateCountMismatch, fmt.Errorf("instruction %d length %d does not match its decoded shape %d", i, ln, instructionEncodedLen(&j)))
			}
			m.Instructions = append(m.Instructions, j)
		}
	} else if flag != 0 {
		return fail(ErrInvalidMagic, fmt.Errorf("invalid manifest flag: %d", flag))
	}
	if r.Len() != 0 {
		return fail(ErrInvalidMagic, fmt.Errorf("trailing bytes after manifest section: %d", r.Len()))
	}
	// Checksums over the payload (magic through manifest section).
	if crc32.ChecksumIEEE(payload) != storedCRC {
		return fail(ErrChecksumMismatch, fmt.Errorf("CRC32 mismatch"))
	}
	if sha256.Sum256(payload) != [32]byte(storedSHA) {
		return fail(ErrChecksumMismatch, fmt.Errorf("SHA-256 mismatch"))
	}
	return c, m, ErrNone, nil
}
