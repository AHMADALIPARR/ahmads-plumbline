/* SPDX-License-Identifier: MPL-2.0
 * Independent scalar parity oracle for abstract binary strings. */
#include <stdio.h>
#include <stdint.h>
#include <inttypes.h>
int main(void){
  uint64_t row=0,n=0,ones=0; int c;
  while((c=getchar())!=EOF){
    if(c=='\n'){if(printf("%"PRIu64"\t%"PRIu64"\t%"PRIu64"\t%"PRIu64"\t1\n",row++,ones%2,n+1,n+1)<0)return 1;n=ones=0;}
    else if(c=='0'||c=='1'){if(n==UINT64_MAX-1)return 1;++n;if(c=='1')++ones;}
    else return 2;
  }
  if(ferror(stdin)||n!=0||fflush(stdout)!=0)return 1;
  return 0;
}
