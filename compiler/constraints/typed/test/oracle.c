#include <stdio.h>
static void row(int n,const char *op,unsigned k,unsigned v,int width) {
  printf("%d %s %u ",n,op,k);
  for(int i=width-1;i>=0;--i) putchar('0'+((v>>i)&1u));
  putchar('\n');
}
int main(void) {
  for(int n=1;n<=4;++n) {
    unsigned m=(1u<<n)-1u, both=(1u<<(2*n))-1u;
    for(unsigned k=0;k<=m;++k) row(n,"id",k,k,n);
    for(unsigned k=0;k<=m;++k) row(n,"not",k,k^m,n);
    for(int op=0;op<5;++op) for(unsigned k=0;k<=both;++k) {
      unsigned a=k>>n,b=k&m;
      switch(op) {
        case 0: row(n,"and",k,a&b,n);break;
        case 1: row(n,"or",k,a|b,n);break;
        case 2: row(n,"xor",k,a^b,n);break;
        case 3: row(n,"xnor",k,m^(a^b),n);break;
        case 4: row(n,"parallel",k,both^k,2*n);break;
      }
    }
  }
  return 0;
}
