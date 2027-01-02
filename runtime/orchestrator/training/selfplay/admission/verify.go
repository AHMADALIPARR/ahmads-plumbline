// SPDX-License-Identifier: AGPL-3.0-only
// Standalone serialized replay for the fixed AZ-005 board-game experiment.
package main

import (
	"bytes"
	"crypto/sha256"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"strconv"
	"strings"
)

const header = "game\twidth\tkomi2\tbudget\tlimit\tseed\tply\tpre\tside\tpasses\tko\tlegal\tvisits\taction\tcaptures\tpost\tstatus\tscore2\tz"
const pinned = "4ed6118dcf11eb39ef397ebf5e37527a7c5f74a68074a80907c8ccde8d463483"
const maxBytes = 1 << 20

type plan struct{ w, k, budget, limit, seed int }

func plans() []plan {
	var r []plan
	for _, w := range []int{2, 3} {
		for _, b := range []int{8, 32, 128} {
			for _, k := range []int{0, 1} {
				for _, s := range []int{7, 42, 97} {
					limit := 64
					if w == 3 {
						limit = 128
					}
					r = append(r, plan{w, k, b, limit, s})
				}
			}
		}
	}
	for _, w := range []int{2, 3} {
		r = append(r, plan{w, 1, 8, 1, 11})
	}
	return r
}
func num(s string, lo, hi int) (int, error) {
	n, e := strconv.Atoi(s)
	if e != nil || strconv.Itoa(n) != s || n < lo || n > hi {
		return 0, fmt.Errorf("noncanonical or out-of-range integer %q", s)
	}
	return n, nil
}
func list(s string, n, hi int) ([]int, error) {
	a := strings.Split(s, ",")
	if len(a) != n {
		return nil, fmt.Errorf("wrong vector length")
	}
	v := make([]int, n)
	for i, x := range a {
		z, e := num(x, 0, hi)
		if e != nil {
			return nil, e
		}
		v[i] = z
	}
	return v, nil
}
func ints(v []int) string {
	a := make([]string, len(v))
	for i, x := range v {
		a[i] = strconv.Itoa(x)
	}
	return strings.Join(a, ",")
}
func boardNums(b string) []int {
	v := make([]int, len(b))
	for i, c := range []byte(b) {
		if c == 'B' {
			v[i] = 1
		}
		if c == 'W' {
			v[i] = -1
		}
	}
	return v
}
func eq(a, b []int) bool { return ints(a) == ints(b) }
func sign(x int) int {
	if x < 0 {
		return -1
	}
	if x > 0 {
		return 1
	}
	return 0
}

type board struct {
	w, side, passes, ko int
	cells               string
	seen                map[string]bool
}

func start(w int) board {
	cells := strings.Repeat(".", w*w)
	return board{w, 1, 0, -1, cells, map[string]bool{cells: true}}
}
func (b board) neigh(p int) []int {
	r := []int{}
	if p >= b.w {
		r = append(r, p-b.w)
	}
	if p+b.w < len(b.cells) {
		r = append(r, p+b.w)
	}
	if p%b.w > 0 {
		r = append(r, p-1)
	}
	if p%b.w+1 < b.w {
		r = append(r, p+1)
	}
	return r
}

// Breadth-first array flood, not the C++ bitmask representation.
func (b board) group(c []byte, p int) ([]int, map[int]bool) {
	q := []int{p}
	seen := map[int]bool{p: true}
	libs := map[int]bool{}
	for i := 0; i < len(q); i++ {
		for _, j := range b.neigh(q[i]) {
			if c[j] == '.' {
				libs[j] = true
			}
			if c[j] == c[p] && !seen[j] {
				seen[j] = true
				q = append(q, j)
			}
		}
	}
	return q, libs
}
func (b board) step(a int) (board, int, bool) {
	n := len(b.cells)
	if b.passes == 2 || a < 0 || a > n {
		return b, 0, false
	}
	r := b
	r.side = -b.side
	r.ko = -1
	if a == n {
		r.passes++
		return r, 0, true
	}
	if b.cells[a] != '.' || a == b.ko {
		return b, 0, false
	}
	c := []byte(b.cells)
	own, opp := byte('B'), byte('W')
	if b.side < 0 {
		own, opp = opp, own
	}
	c[a] = own
	dead := []int{}
	visited := map[int]bool{}
	for i, x := range c {
		if x != opp || visited[i] {
			continue
		}
		g, l := b.group(c, i)
		for _, j := range g {
			visited[j] = true
		}
		if len(l) == 0 {
			dead = append(dead, g...)
		}
	}
	for _, i := range dead {
		c[i] = '.'
	}
	g, l := b.group(c, a)
	if len(l) == 0 || b.seen[string(c)] {
		return b, 0, false
	}
	if len(dead) == 1 && len(g) == 1 && len(l) == 1 {
		r.ko = dead[0]
	}
	r.cells = string(c)
	r.passes = 0
	r.seen = make(map[string]bool, len(b.seen)+1)
	for x := range b.seen {
		r.seen[x] = true
	}
	r.seen[r.cells] = true
	return r, len(dead), true
}
func (b board) mask() []int {
	v := make([]int, len(b.cells)+1)
	for i := range v {
		_, _, ok := b.step(i)
		if ok {
			v[i] = 1
		}
	}
	return v
}
func (b board) score(k int) int {
	v := 0
	c := []byte(b.cells)
	visited := map[int]bool{}
	for i, x := range c {
		switch x {
		case 'B':
			v++
		case 'W':
			v--
		case '.':
			if visited[i] {
				continue
			}
			g, _ := b.group(c, i)
			black, white := false, false
			for _, j := range g {
				visited[j] = true
				for _, p := range b.neigh(j) {
					black = black || c[p] == 'B'
					white = white || c[p] == 'W'
				}
			}
			if black && !white {
				v += len(g)
			}
			if white && !black {
				v -= len(g)
			}
		}
	}
	return 2*v - k
}

// Exact MT19937, independently implemented; unsigned 32-bit wrap is specified.
type mt struct {
	x [624]uint32
	i int
}

func newMT(seed int) *mt {
	m := &mt{i: 624}
	m.x[0] = uint32(seed)
	for i := 1; i < 624; i++ {
		v := m.x[i-1]
		m.x[i] = 1812433253*(v^(v>>30)) + uint32(i)
	}
	return m
}
func (m *mt) next() uint32 {
	if m.i == 624 {
		for i := 0; i < 624; i++ {
			v := m.x[i]&0x80000000 | m.x[(i+1)%624]&0x7fffffff
			z := m.x[(i+397)%624] ^ (v >> 1)
			if v&1 != 0 {
				z ^= 0x9908b0df
			}
			m.x[i] = z
		}
		m.i = 0
	}
	v := m.x[m.i]
	m.i++
	v ^= v >> 11
	v ^= (v << 7) & 0x9d2c5680
	v ^= (v << 15) & 0xefc60000
	v ^= v >> 18
	return v
}
func (m *mt) selectAction(visits []int, budget int) int {
	bound := (uint64(1) << 32) / uint64(budget) * uint64(budget)
	var x uint64
	for {
		x = uint64(m.next())
		if x < bound {
			break
		}
	}
	ticket := int(x % uint64(budget))
	for i, v := range visits {
		ticket -= v
		if ticket < 0 {
			return i
		}
	}
	return -1
}

type row struct {
	fields               []string
	pre, post            board
	action, cap          int
	mask, visits, prefix []int
}
type result struct {
	cand, ref, quarantine, summary string
	count, complete, truncated     int
}

func digest(b []byte) string { return fmt.Sprintf("%x", sha256.Sum256(b)) }
func claim(shape int, input, output, signature, backend, source string) string {
	return fmt.Sprintf("SYMBOLIC_TRANSFER\t%d\tINT\tAZ005_BOARD_TRANSITION\t%s\t%s\tEXACT\t0\t%s\t%s\t%s\n", shape, input, output, signature, backend, source)
}
func read(raw []byte, csrc, rsrc string, anchor bool) (result, error) {
	var out result
	if len(raw) > maxBytes || !bytes.HasSuffix(raw, []byte("\n")) || bytes.ContainsAny(raw, "\r\x00") {
		return out, fmt.Errorf("invalid file framing")
	}
	lines := strings.Split(string(raw[:len(raw)-1]), "\n")
	if len(lines) != 338 || lines[0] != header {
		return out, fmt.Errorf("pinned row count or header")
	}
	idx := 1
	captures, passes, black, white, draws := 0, 0, 0, 0, 0
	var c, r, q strings.Builder
	q.WriteString(header + "\n")
	for gi, p := range plans() {
		id := gi + 1
		b := start(p.w)
		rng := newMT(p.seed)
		var rows []row
		var prefix []int
		status := ""
		for idx < len(lines) {
			f := strings.Split(lines[idx], "\t")
			if len(f) != 19 {
				return out, fmt.Errorf("row %d: field count", idx)
			}
			if f[0] != strconv.Itoa(id) {
				break
			}
			if len(rows) >= p.limit {
				return out, fmt.Errorf("game %d: exceeded cap", id)
			}
			expected := []int{id, p.w, p.k, p.budget, p.limit, p.seed, len(rows)}
			for j, n := range expected {
				if f[j] != strconv.Itoa(n) {
					return out, fmt.Errorf("game %d: plan/ply field %d", id, j)
				}
			}
			if f[7] != b.cells || f[8] != strconv.Itoa(b.side) || f[9] != strconv.Itoa(b.passes) || f[10] != strconv.Itoa(b.ko) {
				return out, fmt.Errorf("game %d: history/pre-state", id)
			}
			n := p.w * p.w
			mask, e := list(f[11], n+1, 1)
			if e != nil || !eq(mask, b.mask()) {
				return out, fmt.Errorf("game %d: legal mask", id)
			}
			visits, e := list(f[12], n+1, p.budget)
			if e != nil {
				return out, e
			}
			sum := 0
			for j, v := range visits {
				if v > 0 && mask[j] == 0 {
					return out, fmt.Errorf("game %d: illegal policy support", id)
				}
				sum += v
			}
			if sum != p.budget {
				return out, fmt.Errorf("game %d: policy sum", id)
			}
			a, e := num(f[13], 0, n)
			if e != nil || a != rng.selectAction(visits, p.budget) {
				return out, fmt.Errorf("game %d: seeded action", id)
			}
			next, cap, ok := b.step(a)
			if !ok || f[14] != strconv.Itoa(cap) || f[15] != next.cells {
				return out, fmt.Errorf("game %d: action/capture/post-state", id)
			}
			if status == "" {
				status = f[16]
			}
			if f[16] != status {
				return out, fmt.Errorf("game %d: inconsistent endpoint", id)
			}
			rows = append(rows, row{f, b, next, a, cap, mask, visits, append([]int(nil), prefix...)})
			prefix = append(prefix, a)
			b = next
			idx++
			captures += cap
			if a == n {
				passes++
			}
		}
		if len(rows) == 0 {
			return out, fmt.Errorf("game %d missing", id)
		}
		finished := b.passes == 2
		score := b.score(p.k)
		if finished {
			if status != "COMPLETE" {
				return out, fmt.Errorf("game %d: false truncation", id)
			}
			out.complete++
			switch sign(score) {
			case 1:
				black++
			case -1:
				white++
			default:
				draws++
			}
		} else {
			if status != "TRUNCATED" || len(rows) != p.limit {
				return out, fmt.Errorf("game %d: false completion or incomplete prefix", id)
			}
			out.truncated++
		}
		for ply, s := range rows {
			f := s.fields
			out.count++
			if !finished {
				if f[17] != "NA" || f[18] != "NA" {
					return out, fmt.Errorf("game %d: fabricated truncated value", id)
				}
				q.WriteString(strings.Join(f, "\t") + "\n")
				continue
			}
			z := s.pre.side * sign(score)
			if f[17] != strconv.Itoa(score) || f[18] != strconv.Itoa(z) {
				return out, fmt.Errorf("game %d: terminal score/perspective", id)
			}
			// Input carries the complete history and source-observed policy. Output is
			// deterministic board facts, derived independently from the parsed input.
			input := []int{id, p.w, p.k, p.budget, p.limit, p.seed, ply, s.action, len(s.prefix)}
			input = append(input, s.prefix...)
			input = append(input, s.visits...)
			pre := boardNums(f[7])
			post := boardNums(f[15])
			cv := make([]int, 0, 6)
			for _, j := range []int{8, 9, 10, 14, 17, 18} {
				v, _ := strconv.Atoi(f[j])
				cv = append(cv, v)
			}
			cv = append(cv, pre...)
			rawMask, _ := list(f[11], p.w*p.w+1, 1)
			cv = append(cv, rawMask...)
			cv = append(cv, post...)
			rv := []int{s.pre.side, s.pre.passes, s.pre.ko, s.cap, b.score(p.k), s.pre.side * sign(b.score(p.k))}
			rv = append(rv, boardNums(s.pre.cells)...)
			rv = append(rv, s.pre.mask()...)
			rv = append(rv, boardNums(s.post.cells)...)
			sig := fmt.Sprintf("AZ005_G%02d_P%03d", id, ply)
			c.WriteString(claim(len(cv), ints(input), ints(cv), sig, "AZ_CPP", csrc))
			r.WriteString(claim(len(rv), ints(input), ints(rv), sig, "AZ_GO", rsrc))
		}
	}
	if idx != len(lines) || out.count != 337 || out.complete != 36 || out.truncated != 2 {
		return out, fmt.Errorf("unexpected corpus coverage")
	}
	if anchor && digest(raw) != pinned {
		return out, fmt.Errorf("source digest mismatch")
	}
	out.cand = c.String()
	out.ref = r.String()
	out.quarantine = q.String()
	out.summary = fmt.Sprintf("serialized_rows\t%d\ncomplete_games\t%d\ntruncated_games\t%d\ncomplete_rows\t%d\nquarantined_rows\t%d\ncaptures\t%d\npasses\t%d\nblack_wins\t%d\nwhite_wins\t%d\ndraws\t%d\n", out.count, out.complete, out.truncated, strings.Count(out.cand, "\n"), strings.Count(out.quarantine, "\n")-1, captures, passes, black, white, draws)
	return out, nil
}
func main() {
	if len(os.Args) != 5 {
		fmt.Fprintln(os.Stderr, "usage: verify records.tsv new-output cpp-source-sha go-source-sha")
		os.Exit(2)
	}
	raw, e := boundedRead(os.Args[1])
	if e == nil {
		for _, s := range os.Args[3:] {
			if len(s) != 64 {
				e = fmt.Errorf("source digest length")
				break
			}
			for _, c := range s {
				if !strings.ContainsRune("0123456789abcdef", c) {
					e = fmt.Errorf("source digest hex")
					break
				}
			}
		}
	}
	if e == nil {
		var v result
		v, e = read(raw, os.Args[3], os.Args[4], true)
		if e == nil {
			e = os.Mkdir(os.Args[2], 0700)
			if e == nil {
				for name, data := range map[string]string{"candidates.tsv": v.cand, "reference.tsv": v.ref, "quarantine.tsv": v.quarantine, "summary.tsv": v.summary} {
					if e = os.WriteFile(filepath.Join(os.Args[2], name), []byte(data), 0600); e != nil {
						break
					}
				}
			}
		}
	}
	if e != nil {
		fmt.Fprintln(os.Stderr, e)
		os.Exit(1)
	}
}

func boundedRead(path string) ([]byte, error) {
	f, e := os.Open(path)
	if e != nil {
		return nil, e
	}
	defer f.Close()
	b, e := io.ReadAll(io.LimitReader(f, maxBytes+1))
	if e == nil && len(b) > maxBytes {
		e = fmt.Errorf("file exceeds bound")
	}
	return b, e
}
