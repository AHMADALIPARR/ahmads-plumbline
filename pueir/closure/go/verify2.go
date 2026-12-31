// PUEIR-003 Go cross-check for the DemonHole N=2 lowered frame.
// Usage: verify2 <bin> --gates <gates-file> --wires <wires-file>
// Reads the Haskell-encoded frame, parses it with the original
// Turing.go record types, and verifies:
//   - magic 0x5149505F, version 0x0001
//   - circuit header counts
//   - each gate via QuipperGate.UnmarshalBinary (original code)
//   - each wire via WireDeclaration.UnmarshalBinary (original code)
//   - gate/wire Validate() (original code)
//   - SHA-256 / CRC32 / FNV-1a trailer over the payload
// Gate and wire records are printed in the exact format the
// Haskell harness writes (GATE id type controls=[..] targets=[..]
// param=<decimal|none> inverse=<bool>; WIRE id type bitWidth),
// so the two files compare byte-for-byte.
// Turing.go here is the same header-fixed copy used in PUEIR-001:
// line 1 changed from bare "/" to "//", byte-identical below it.
package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/binary"
	"fmt"
	"hash/crc32"
	"hash/fnv"
	"os"
	"strings"
)

func failf(format string, args ...interface{}) {
	fmt.Printf("FAIL "+format+"\n", args...)
	os.Exit(1)
}

func main() {
	if len(os.Args) < 2 {
		failf("usage: verify2 <bin> [--gates <file> --wires <file>]")
	}
	data, err := os.ReadFile(os.Args[1])
	if err != nil {
		failf("read bin: %v", err)
	}
	var gatesFile, wiresFile string
	for i := 2; i+1 < len(os.Args); i += 2 {
		switch os.Args[i] {
		case "--gates":
			gatesFile = os.Args[i+1]
		case "--wires":
			wiresFile = os.Args[i+1]
		}
	}
	if len(data) < 44+6+24 {
		failf("frame too short: %d bytes", len(data))
	}
	payload := data[:len(data)-44]
	trailer := data[len(data)-44:]
	shaWant := trailer[:32]
	crcWant := binary.BigEndian.Uint32(trailer[32:36])
	fnvWant := binary.BigEndian.Uint64(trailer[36:44])

	sha := sha256.Sum256(payload)
	if !bytes.Equal(sha[:], shaWant) {
		failf("SHA-256 trailer mismatch")
	}
	if crc32.ChecksumIEEE(payload) != crcWant {
		failf("CRC32 trailer mismatch")
	}
	f := fnv.New64a()
	f.Write(payload)
	if f.Sum64() != fnvWant {
		failf("FNV-1a trailer mismatch")
	}

	r := bytes.NewReader(payload)
	var magic uint32
	if err := binary.Read(r, binary.BigEndian, &magic); err != nil {
		failf("read magic: %v", err)
	}
	if magic != MagicHeaderQuipper {
		failf("bad magic: %#x", magic)
	}
	var version uint16
	if err := binary.Read(r, binary.BigEndian, &version); err != nil {
		failf("read version: %v", err)
	}
	if version != VersionQuipper {
		failf("bad version: %d", version)
	}

	var circ QuipperCircuit
	if err := circ.UnmarshalBinary(readN(r, 24)); err != nil {
		failf("circuit header: %v", err)
	}
	fmt.Printf("circuit id=%d gates=%d wires=%d depth=%d qubits=%d classical=%d\n",
		circ.CircuitID, circ.GateCount, circ.WireCount, circ.Depth, circ.QubitCount, circ.ClassicalBitCount)

	var gateLines, wireLines []string
	for i := uint32(0); i < circ.GateCount; i++ {
		start := len(payload) - r.Len()
		var gid uint32
		var typ, cc, tc uint16
		peek := bytes.NewReader(payload[start:])
		binary.Read(peek, binary.BigEndian, &gid)
		binary.Read(peek, binary.BigEndian, &typ)
		binary.Read(peek, binary.BigEndian, &cc)
		peek.Seek(int64(4*cc), 1)
		binary.Read(peek, binary.BigEndian, &tc)
		recLen := 4 + 2 + 2 + int(4*cc) + 2 + int(4*tc) + 1 + 8
		rec := readN(r, recLen)
		var g QuipperGate
		if err := g.UnmarshalBinary(rec); err != nil {
			failf("gate %d unmarshal: %v", i, err)
		}
		if err := g.Validate(); err != nil {
			failf("gate %d validate: %v", i, err)
		}
		param := "none"
		if g.HasParameter {
			param = fmt.Sprintf("%v", g.Parameter)
		}
		gateLines = append(gateLines, fmt.Sprintf("GATE %d %d controls=[%s] targets=[%s] param=%s inverse=false",
			g.GateID, g.Type, joinU32(g.ControlQubits), joinU32(g.TargetQubits), param))
	}
	for i := uint32(0); i < circ.WireCount; i++ {
		rec := readN(r, 44)
		var w WireDeclaration
		if err := w.UnmarshalBinary(rec); err != nil {
			failf("wire %d unmarshal: %v", i, err)
		}
		if err := w.Validate(); err != nil {
			failf("wire %d validate: %v", i, err)
		}
		wireLines = append(wireLines, fmt.Sprintf("WIRE %d %d %d", w.WireID, w.Type, w.BitWidth))
	}
	if r.Len() != 0 {
		failf("trailing payload bytes: %d", r.Len())
	}
	if err := circ.Validate(); err != nil {
		failf("circuit validate: %v", err)
	}
	sha2, crc2, fnv2 := ComputeCircuitHash(&circ)
	fmt.Printf("circuit hash sha256=%x crc32=%d fnv64=%d\n", sha2, crc2, fnv2)
	if gatesFile != "" {
		if err := os.WriteFile(gatesFile, []byte(strings.Join(gateLines, "\n")+"\n"), 0644); err != nil {
			failf("write gates: %v", err)
		}
	}
	if wiresFile != "" {
		if err := os.WriteFile(wiresFile, []byte(strings.Join(wireLines, "\n")+"\n"), 0644); err != nil {
			failf("write wires: %v", err)
		}
	}
	fmt.Println("GO_VERIFY2_PASS")
}

func readN(r *bytes.Reader, n int) []byte {
	buf := make([]byte, n)
	if _, err := r.Read(buf); err != nil {
		failf("short read (%d bytes): %v", n, err)
	}
	return buf
}

func joinU32(xs []uint32) string {
	parts := make([]string, len(xs))
	for i, x := range xs {
		parts[i] = fmt.Sprintf("%d", x)
	}
	return strings.Join(parts, ",")
}
