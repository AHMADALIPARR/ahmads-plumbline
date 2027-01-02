// PUEIR-001 Go cross-check.
// Reads output/demonhole-n1.bin (the Haskell-encoded frame), parses
// it with the original Turing.go record types, and verifies:
//   - magic 0x5149505F, version 0x0001
//   - circuit header counts
//   - each gate via QuipperGate.UnmarshalBinary (original code)
//   - each wire via WireDeclaration.UnmarshalBinary (original code)
//   - gate/wire Validate() (original code)
//   - SHA-256 / CRC32 / FNV-1a trailer over the payload
//
// Turing.go here is a header-fixed copy of
// src/Quipper/Turing.go: line 1 changed from bare "/" to "//",
// byte-identical below line 1 (verified by diff in the build log).
// The original file does not compile (go build fails at 1:1).
package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/binary"
	"fmt"
	"hash/crc32"
	"hash/fnv"
	"os"
)

func failf(format string, args ...interface{}) {
	fmt.Printf("FAIL "+format+"\n", args...)
	os.Exit(1)
}

func main() {
	if len(os.Args) > 1 && os.Args[1] == "--objective-select" {
		if err := runObjectiveSelection(os.Args[2:]); err != nil {
			failf("%v", err)
		}
		return
	}
	if len(os.Args) > 1 && os.Args[1] == "--mqs-qir" {
		if err := runMQSQuipper(os.Args[2:]); err != nil {
			failf("%v", err)
		}
		return
	}
	if len(os.Args) > 1 && os.Args[1] == "--mqs-guppy" {
		if err := runMQSGuppy(os.Args[2:]); err != nil {
			failf("%v", err)
		}
		return
	}
	if len(os.Args) > 1 && os.Args[1] == "--mqs-vox" {
		if err := runMQSVox(os.Args[2:]); err != nil {
			failf("%v", err)
		}
		return
	}
	if len(os.Args) > 1 && (os.Args[1] == "--gate-route-readout" || os.Args[1] == "--gate-route-paths") {
		if err := runGateRoute(os.Args[2:], os.Args[1] == "--gate-route-paths"); err != nil {
			failf("%v", err)
		}
		return
	}
	if len(os.Args) > 1 && (os.Args[1] == "--photon-admit" || os.Args[1] == "--photon-check") {
		if err := runPhoton(os.Args[2:], os.Args[1]); err != nil {
			failf("%v", err)
		}
		return
	}
	if len(os.Args) > 1 && (os.Args[1] == "--tensor-admit" || os.Args[1] == "--tensor-check") {
		if err := runTensor(os.Args[2:], os.Args[1]); err != nil {
			failf("%v", err)
		}
		return
	}
	if len(os.Args) > 1 && (os.Args[1] == "--operator-admit" || os.Args[1] == "--operator-check") {
		if err := runOperator(os.Args[2:], os.Args[1]); err != nil {
			failf("%v", err)
		}
		return
	}
	if len(os.Args) > 1 && (os.Args[1] == "--training-admit" || os.Args[1] == "--training-check" || os.Args[1] == "--training-export" || os.Args[1] == "--training-export-negative") {
		if err := runTraining(os.Args[2:], os.Args[1]); err != nil {
			failf("%v", err)
		}
		return
	}
	if len(os.Args) == 3 && os.Args[1] == "--omega-trace" {
		f, err := os.Open(os.Args[2])
		if err != nil {
			failf("%v", err)
		}
		defer f.Close()
		if err := reportOmega(f); err != nil {
			failf("%v", err)
		}
		return
	}
	data, err := os.ReadFile("output/demonhole-n1.bin")
	if err != nil {
		failf("read bin: %v", err)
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
	if circ.CircuitID != 1 || circ.GateCount != 4 || circ.WireCount != 2 {
		failf("unexpected header counts")
	}

	// Gates: parse one record at a time, then run the original
	// UnmarshalBinary on the exact byte slice.
	for i := uint32(0); i < circ.GateCount; i++ {
		start := len(payload) - r.Len()
		// Peek the fixed prefix to learn the variable length.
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
		fmt.Printf("gate %d: id=%d type=%d controls=%v targets=%v hasParam=%v param=%v\n",
			i, g.GateID, g.Type, g.ControlQubits, g.TargetQubits, g.HasParameter, g.Parameter)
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
		fmt.Printf("wire %d: id=%d type=%d bitWidth=%d\n", i, w.WireID, w.Type, w.BitWidth)
	}
	if r.Len() != 0 {
		failf("trailing payload bytes: %d", r.Len())
	}
	if err := circ.Validate(); err != nil {
		failf("circuit validate: %v", err)
	}
	sha2, crc2, fnv2 := ComputeCircuitHash(&circ)
	fmt.Printf("circuit hash sha256=%x crc32=%d fnv64=%d\n", sha2, crc2, fnv2)
	fmt.Println("GO_VERIFY_PASS")
}

func readN(r *bytes.Reader, n int) []byte {
	buf := make([]byte, n)
	if _, err := r.Read(buf); err != nil {
		failf("short read (%d bytes): %v", n, err)
	}
	return buf
}
