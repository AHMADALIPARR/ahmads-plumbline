/* SPDX-License-Identifier: MIT */
#include <stdio.h>
#include <stdlib.h>
static int holds(int x,int rel) {
  switch(rel) {
    case 0:return x==0; case 1:return x!=0;
    case 2:return x<0; case 3:return x<=0;
    case 4:return x>0; case 5:return x>=0;
  }
  abort();
}
static int atom(int id,int x2) {
  return holds((id/18-1)*x2+2*((id/6)%3-1),id%6);
}
int main(void) {
  /* Coefficients -1..1 have roots only -1,0,1. Half-integer grid
     [-1.5,1.5] hits each possible cell, independent of root sorting. */
  for(int i=0;i<54;i++) for(int j=0;j<54;j++)
    for(int join=0;join<2;join++) for(int q=0;q<2;q++) {
      int yes=0;
      for(int x=-3;x<=3;x++) {
        int a=atom(i,x),b=atom(j,x);
        yes+=join?(a||b):(a&&b);
      }
      printf("%d\t%d\t%s\t%s\t%d\n",i,j,join?"or":"and",q?"forall":"exists",q?yes==7:yes>0);
    }
  return 0;
}
