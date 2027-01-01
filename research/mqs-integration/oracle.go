// SPDX-License-Identifier: MPL-2.0
// Test-only polynomial oracle, independent of the Fortran regular representation.
package main

import (
	"bufio"
	"fmt"
	"os"
)

type z10 [4]int64
type mat [2][2]z10

func add(a, b z10) (c z10) {
	for i := range c {
		c[i] = a[i] + b[i]
	}
	return
}
func neg(a z10) (c z10) {
	for i := range c {
		c[i] = -a[i]
	}
	return
}
func mul(a, b z10) (c z10) {
	var p [7]int64
	for i, x := range a {
		for j, y := range b {
			p[i+j] += x * y
		}
	}
	for i := 6; i >= 4; i-- {
		v := p[i]
		p[i-4] -= v
		p[i-3] += v
		p[i-2] -= v
		p[i-1] += v
	}
	copy(c[:], p[:4])
	return
}
func mm(a, b mat) (c mat) {
	for i := 0; i < 2; i++ {
		for j := 0; j < 2; j++ {
			for k := 0; k < 2; k++ {
				c[i][j] = add(c[i][j], mul(a[i][k], b[k][j]))
			}
		}
	}
	return
}
func main() {
	one, z := z10{1, 0, 0, 0}, z10{0, 1, 0, 0}
	zero := z10{}
	var pow [10]z10
	pow[0] = one
	for i := 1; i < 10; i++ {
		pow[i] = mul(pow[i-1], z)
	}
	a := add(add(pow[1], pow[9]), neg(one))
	id := mat{{one, zero}, {zero, one}}
	f := mat{{a, a}, {one, neg(a)}}
	r := mat{{pow[4], zero}, {zero, pow[7]}}
	ri := mat{{pow[6], zero}, {zero, pow[3]}}
	g := [4]mat{r, mm(f, mm(r, f)), ri, mm(f, mm(ri, f))}
	out := bufio.NewWriter(os.Stdout)
	defer out.Flush()
	count, maxcoeff := 0, int64(0)
	for n, limit := 0, 1; n <= 6; n, limit = n+1, limit*4 {
		for code := 0; code < limit; code++ {
			m, t, ops := id, code, [6]int{}
			for i := n - 1; i >= 0; i-- {
				ops[i] = t % 4
				t /= 4
			}
			for i := 0; i < n; i++ {
				m = mm(g[ops[i]], m)
			}
			fmt.Fprint(out, n, " ", code)
			for _, row := range m {
				for _, p := range row {
					for _, v := range p {
						fmt.Fprint(out, " ", v)
						if v < 0 {
							v = -v
						}
						if v > maxcoeff {
							maxcoeff = v
						}
					}
				}
			}
			fmt.Fprintln(out)
			count++
		}
	}
	fmt.Fprintln(out, "PASS", count, maxcoeff)
}
