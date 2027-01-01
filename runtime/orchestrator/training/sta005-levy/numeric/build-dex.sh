#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
[ "$#" = 5 ] || exit 2
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
input=$1; n=$2; k=$3; t=$4; dest=$5
{
 cat "$here/kernels.dx"
 awk -v n="$n" -v k="$k" -f "$here/dex-input.awk" "$input"
 printf 'def baseline() -> (Fin %s)=>(Fin %s)=>Float64 = for i j. scalar(integers()[i,j])\n' "$n" "$k"
 printf 'def L() -> (Fin %s)=>(Fin %s)=>Float64 = filters(%s,%s)\n' "$n" "$k" "$n" "$k"
 printf 'def dy() -> (Fin %s)=>(Fin %s)=>Float64 = observation(baseline(), L())\n' "$n" "$k"
 for tag in brownian drift variance matched mismatch; do
  case $tag in
   brownian) expr='baseline()';;
   drift) expr='driftInput(baseline())';;
   variance) expr='varianceInput(baseline())';;
   matched) expr='innovation(dy(), L(), f_to_f64 0.03125)';;
   mismatch) expr='innovation(dy(), L(), f_to_f64 0.015625)';;
  esac
  printf 'def %s() -> (Fin %s)=>(Fin %s)=>Float64 = %s\n' "$tag" "$n" "$k" "$expr"
  printf 'def %sPaths() -> (Fin %s)=>(Fin 6)=>Float64 = pathRecords(%s(),L())\n' "$tag" "$n" "$tag"
  printf '%sPaths()\npreMatrix(%s())\nsummary(%sPaths(), f_to_f64 %s)\n' "$tag" "$tag" "$tag" "$t"
 done
 printf 'matched()\nmismatch()\ndy()\n'
} >"$dest"
