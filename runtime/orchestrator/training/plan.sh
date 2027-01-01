#!/bin/sh
set -eu
awk 'BEGIN {
  for(r=0;r<256;r++) for(a=0;a<2;a++) for(b=0;b<2;b++) for(c=0;c<2;c++)
    printf "%d\t%d%d%d\t1\n", r,a,b,c;
  rules[1]=30;rules[2]=90;rules[3]=110;
  for(i=1;i<=3;i++) {
    printf "%d\t00010111\t1\n", rules[i];
    printf "%d\t00000000100000000\t16\n", rules[i];
    printf "%d\t01011000101101001\t16\n", rules[i];
  }
}'
