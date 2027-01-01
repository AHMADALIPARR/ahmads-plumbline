#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
# Usage: sh replay.sh /absolute/path/to/private/contraction.f90 [--check]
# Set MUTMAL_CPU=0 (or another allowed CPU) to pin the measured process.
# Set MUTMAL_CHECKED=1 for bounds/UBSan build. No upstream code is copied
# into this repository. All build products live in a disposable directory.
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
source=${1:?supply original private contraction.f90}
shift
test "$(git hash-object "$source")" = 87daa93eb369d69ee39b257a5944d9d60d56d557
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
{
    printf 'module mutmal_contraction\n  use iso_c_binding\n  implicit none\ncontains\n'
    for name in mutmal_dot mutmal_gemv mutmal_gemm mutmal_gemv_c mutmal_gemm_c; do
        sed -n -E "/^  (function|subroutine) $name\\(/,/^  end (function|subroutine) $name$/p" "$source"
    done
    printf 'end module mutmal_contraction\n'
} > "$tmp/extracted.f90"
printf '%s  %s\n' 747c657675b610b1135ef18e5ce4c6e79499069597cba56c31fc332d011fbdf9 "$tmp/extracted.f90" | sha256sum -c - >&2
cp "$here/main.go" "$tmp/main.go"
cd "$tmp"
export GOMAXPROCS=1 CGO_ENABLED=1
if [ "${MUTMAL_CHECKED:-0}" = 1 ]; then
    gfortran -O0 -g -std=f2018 -fcheck=all -fsanitize=undefined -c extracted.f90 -o mutmal.o
    export CGO_LDFLAGS=-lubsan UBSAN_OPTIONS=halt_on_error=1
else
    gfortran -O3 -std=f2018 -c extracted.f90 -o mutmal.o
fi
ar rcs libmutmal.a mutmal.o
go build -a -o graph main.go
if [ -n "${MUTMAL_CPU:-}" ]; then
    /usr/bin/time -v taskset -c "$MUTMAL_CPU" ./graph "$@"
else
    /usr/bin/time -v ./graph "$@"
fi
