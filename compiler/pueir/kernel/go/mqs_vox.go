// SPDX-License-Identifier: MPL-2.0
// Derived from original voxel/emitter/qir_to_vox.py, pinned 1650b49.
// Visual coordinates are gate positions, not measured quantum states.
package main

import (
	"bytes"
	"encoding/binary"
	"fmt"
	"io"
	"os"
)

func mqsChunk(name string, content, children []byte) []byte {
	var b bytes.Buffer
	b.WriteString(name)
	binary.Write(&b, binary.LittleEndian, uint32(len(content)))
	binary.Write(&b, binary.LittleEndian, uint32(len(children)))
	b.Write(content)
	b.Write(children)
	return b.Bytes()
}
func mqsU32s(xs ...uint32) []byte {
	var b bytes.Buffer
	for _, x := range xs {
		binary.Write(&b, binary.LittleEndian, x)
	}
	return b.Bytes()
}
func mqsVisualColor(name string, control bool) byte {
	switch name {
	case "CX", "CNOT", "CZ":
		if control {
			return 4
		}
		return 6
	case "H":
		return 3
	case "X", "Y", "Z":
		return 1
	default:
		return 4
	}
}
func mqsVox(c mqsQIR) ([]byte, error) {
	if c.Qubits == 0 || c.Qubits > 256 {
		return nil, fmt.Errorf("voxel width bound")
	}
	vox := []byte{}
	mx, my := uint32(1), uint32(1)
	time := uint32(0)
	add := func(q uint32, color byte) error {
		if time > 255 || q >= c.Qubits || q > 255 {
			return fmt.Errorf("voxel coordinate overflow")
		}
		vox = append(vox, byte(time), byte(q), 0, color)
		if time+1 > mx {
			mx = time + 1
		}
		if q+1 > my {
			my = q + 1
		}
		return nil
	}
	for _, op := range c.Ops {
		switch op.Type {
		case "barrier":
			continue
		case "gate":
			if len(op.Qubits) == 0 || op.Name == "" {
				return nil, fmt.Errorf("malformed gate voxel")
			}
			seen := map[uint32]bool{}
			for i, q := range op.Qubits {
				if seen[q] {
					return nil, fmt.Errorf("duplicate voxel")
				}
				seen[q] = true
				if e := add(q, mqsVisualColor(op.Name, len(op.Qubits) > 1 && i == 0)); e != nil {
					return nil, e
				}
			}
		case "measure", "reset":
			if op.Qubit == nil {
				return nil, fmt.Errorf("missing qubit")
			}
			color := byte(2)
			if op.Type == "measure" {
				color = 5
			}
			if e := add(*op.Qubit, color); e != nil {
				return nil, e
			}
		default:
			return nil, fmt.Errorf("unknown voxel operation")
		}
		time++
	}
	// Preserve the original emitter's historical RGBA byte ordering, rather
	// than claim a corrected external viewer palette. Never trust worm_sealed.
	palette := []byte{0, 0, 0, 0, 230, 57, 70, 255, 69, 123, 157, 255, 241, 250, 238, 255, 255, 183, 3, 255, 45, 198, 83, 255, 131, 56, 236, 255, 251, 86, 7, 255, 0, 180, 216, 255}
	for len(palette) < 1024 {
		palette = append(palette, 180, 180, 180, 255)
	}
	children := mqsChunk("SIZE", mqsU32s(mx, my, 1), nil)
	children = append(children, mqsChunk("XYZI", append(mqsU32s(uint32(len(vox)/4)), vox...), nil)...)
	children = append(children, mqsChunk("RGBA", palette, nil)...)
	return append(append([]byte("VOX "), mqsU32s(150)...), mqsChunk("MAIN", nil, children)...), nil
}
func runMQSVox(args []string) error {
	if len(args) != 1 {
		return fmt.Errorf("usage: --mqs-vox INPUT.sexp")
	}
	f, e := os.Open(args[0])
	if e != nil {
		return e
	}
	defer f.Close()
	b, e := io.ReadAll(io.LimitReader(f, mqsMaxInput+1))
	if e != nil {
		return e
	}
	res, e := mqsLower(string(b))
	if e != nil {
		return e
	}
	data, e := mqsVox(res.QIR)
	if e != nil {
		return e
	}
	_, e = os.Stdout.Write(data)
	return e
}
