// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
package main

/*
#cgo LDFLAGS: ${SRCDIR}/libmutmal.a -lgfortran
#include <stdint.h>
void mutmal_gemv_c(void*, void*, void*, int32_t, int32_t, int32_t*);
void mutmal_gemm_c(void*, void*, void*, int32_t, int32_t, int32_t, int32_t*);
*/
import "C"
import (
	"fmt"
	"os"
	"sort"
	"time"
	"unsafe"
)

const maxN = 2048

func gemv(a, x []int8, y []int32, n int) bool {
	if n < 1 || n > maxN || len(a) != n*n || len(x) != n || len(y) != n {
		return false
	}
	var ok C.int32_t
	C.mutmal_gemv_c(unsafe.Pointer(&a[0]), unsafe.Pointer(&x[0]), unsafe.Pointer(&y[0]), C.int32_t(n), C.int32_t(n), &ok)
	return ok == 1
}
func gemm(a, b []int8, y []int32, n int) bool {
	if n < 1 || n > maxN || len(a) != n*n || len(b) != n*n || len(y) != n*n {
		return false
	}
	var ok C.int32_t
	C.mutmal_gemm_c(unsafe.Pointer(&a[0]), unsafe.Pointer(&b[0]), unsafe.Pointer(&y[0]), C.int32_t(n), C.int32_t(n), C.int32_t(n), &ok)
	return ok == 1
}
func must(ok bool) {
	if !ok {
		panic("qualification failed")
	}
}
func transpose(a []int8, n int) []int8 {
	b := make([]int8, len(a))
	for i := 0; i < n; i++ {
		for j := 0; j < n; j++ {
			b[j*n+i] = a[i*n+j]
		}
	}
	return b
}
func support(a []int8) []int8 {
	b := make([]int8, len(a))
	for i, v := range a {
		if v != 0 {
			b[i] = 1
		}
	}
	return b
}

type edge struct {
	dst, src int
	w        int32
}

func edges(a []int8, n int) []edge {
	var e []edge
	for k, w := range a {
		if w != 0 {
			e = append(e, edge{k / n, k % n, int32(w)})
		}
	}
	return e
}
func reference(e []edge, x []int8, y []int32) {
	clear(y)
	for _, v := range e {
		y[v.dst] += v.w * int32(x[v.src])
	}
}
func equal(a, b []int32) bool {
	if len(a) != len(b) {
		return false
	}
	for i := range a {
		if a[i] != b[i] {
			return false
		}
	}
	return true
}
func bits(y []int32, x []int8) {
	for i, v := range y {
		x[i] = 0
		if v > 0 {
			x[i] = 1
		}
	}
}
func checksum(y []int32) uint64 {
	var s uint64
	for i, v := range y {
		s += uint64(int64(i+1) * int64(v))
	}
	return s
}
func rng(s *uint64) uint64 { *s = *s*6364136223846793005 + 1442695040888963407; return *s >> 32 }
func fixture(n, density int) ([]int8, [][]int8) {
	s := uint64(7 + n + density)
	a := make([]int8, n*n)
	for i := range a {
		if int(rng(&s)%100) < density {
			a[i] = 1
			if rng(&s)%2 == 0 {
				a[i] = -1
			}
		}
	}
	x := make([][]int8, 8)
	for k := range x {
		x[k] = make([]int8, n)
		for j := range x[k] {
			x[k][j] = int8(rng(&s)%3) - 1
		}
	}
	return a, x
}
func checkDiamond() {
	a := []int8{0, 0, 0, 0, 1, 0, 0, 0, -1, 0, 0, 0, 0, 1, 1, 0}
	y := make([]int32, 4)
	must(gemv(a, []int8{1, 0, 0, 0}, y, 4))
	must(equal(y, []int32{0, 1, -1, 0}))
	must(gemv(a, []int8{0, 1, -1, 0}, y, 4))
	must(y[3] == 0)
	must(gemv(support(a), []int8{0, 1, 1, 0}, y, 4))
	must(y[3] == 2)
	must(gemv(transpose(support(a), 4), []int8{0, 0, 0, 1}, y, 4))
	must(equal(y, []int32{0, 1, 1, 0}))
	must(gemv(transpose(support(a), 4), []int8{0, 1, 1, 0}, y, 4))
	must(y[0] == 2)
	a[0] = 2
	must(!gemv(a, []int8{1, 0, 0, 0}, y, 4))
	must(!gemv(a[:3], []int8{1, 0, 0, 0}, y, 4))
	fmt.Println("controls\tPASS\tdiamond_cancel_support_reverse_invalid")
}
func checkGraph(a []int8, x [][]int8, n int) int {
	y, z := make([]int32, n), make([]int32, n)
	count := 0
	for _, m := range [][]int8{a, transpose(a, n)} {
		e := edges(m, n)
		u := support(m)
		ue := edges(u, n)
		for _, v := range x {
			must(gemv(m, v, y, n))
			reference(e, v, z)
			must(equal(y, z))
			count += n
			f, g := make([]int8, n), make([]int8, n)
			for i, k := range v {
				if k != 0 {
					f[i] = 1
					g[i] = 1
				}
			}
			for step := 0; step < 4; step++ {
				must(gemv(u, f, y, n))
				reference(ue, g, z)
				must(equal(y, z))
				bits(y, f)
				bits(z, g)
				count += n
			}
		}
	}
	return count
}
func checkComposition(n int) int {
	a, _ := fixture(n, 63)
	b := transpose(a, n)
	y, z := make([]int32, n*n), make([]int32, n*n)
	must(gemm(a, b, y, n))
	for _, e := range edges(a, n) {
		for j := 0; j < n; j++ {
			z[e.dst*n+j] += e.w * int32(b[e.src*n+j])
		}
	}
	must(equal(y, z))
	for i := range y {
		must(y[i]%3 == z[i]%3)
	}
	return len(y)
}
func median(a []int64) int64 {
	sort.Slice(a, func(i, j int) bool { return a[i] < a[j] })
	return a[len(a)/2]
}
func bench(label string, n, density, reps int, fn func(int) uint64, want uint64) {
	times := make([]int64, 5)
	var s uint64
	for k := range times {
		start := time.Now()
		s = 0
		for i := 0; i < reps; i++ {
			s += fn(i)
		}
		times[k] = time.Since(start).Nanoseconds()
		must(s == want)
		fmt.Printf("batch\t%s\t%d\t%d\t%d\t%d\t%d\t%d\n", label, n, density, k+1, reps, times[k], s)
	}
	fmt.Printf("median\t%s\t%d\t%d\t%d\t%d\t%d\t%d\n", label, n, density, 0, reps, median(times), s)
}
func runBench(n, density int) {
	a, x := fixture(n, density)
	reps := 8192 * 64 / n
	if n >= 1024 {
		reps = 128
	}
	y := make([]int32, n)
	for dir, m := range [][]int8{a, transpose(a, n)} {
		e := edges(m, n)
		tag := []string{"forward", "reverse"}[dir]
		var want uint64
		for i := 0; i < reps; i++ {
			reference(e, x[i%8], y)
			want += checksum(y)
		}
		bench("mutmal_"+tag, n, density, reps, func(i int) uint64 { must(gemv(m, x[i%8], y, n)); return checksum(y) }, want)
		bench("go_edges_"+tag, n, density, reps, func(i int) uint64 { reference(e, x[i%8], y); return checksum(y) }, want)
	}
}
func main() {
	checkDiamond()
	total := 0
	for _, n := range []int{64, 256, 1024} {
		for _, d := range []int{6, 67} {
			a, x := fixture(n, d)
			total += checkGraph(a, x, n)
		}
	}
	mm := 0
	for _, n := range []int{8, 32, 64} {
		mm += checkComposition(n)
	}
	fmt.Printf("parity\t%d\t%d\n", total, mm)
	if len(os.Args) > 1 && os.Args[1] == "--check" {
		return
	}
	fmt.Println("type\tbackend\tn\tdensity_pct\tbatch\treps\tns\tchecksum")
	for _, n := range []int{64, 256, 1024} {
		for _, d := range []int{6, 67} {
			runBench(n, d)
		}
	}
}
