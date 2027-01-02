/* Independent C99 oracle for BOB IDE's observed unsigned modular RNG
 * sequence and analytical single-qubit H/Z/H/X trajectories. */
#include <stdint.h>
#include <stdio.h>
#include <math.h>
static uint64_t mix(uint64_t x) {
 x+=UINT64_C(0x9e3779b97f4a7c15);
 x=(x^(x>>30))*UINT64_C(0xbf58476d1ce4e5b9);
 x=(x^(x>>27))*UINT64_C(0x94d049bb133111eb);
 return x^(x>>31);
}
static uint64_t rot(uint64_t x,unsigned k){return (x<<k)|(x>>(64-k));}
static uint64_t next(uint64_t s[4]){
 uint64_t r=rot(s[1]*5,7)*9,t=s[1]<<17;
 s[2]^=s[0];s[3]^=s[1];s[1]^=s[2];s[0]^=s[3];s[2]^=t;s[3]=rot(s[3],45);return r;
}
int main(void){
 for(unsigned seed=1;seed<=32;seed++){
  uint64_t s[4];s[0]=mix(seed);for(int i=1;i<4;i++)s[i]=mix(s[i-1]);
  for(int i=0;i<32;i++)printf("R %u %d %.17g\n",seed,i,(next(s)>>11)*(1.0/9007199254740992.0));
 }
 const double h=1.0/sqrt(2.0);
 for(int n=1;n<=4;n++)for(int q=0;q<n;q++)for(int step=0;step<4;step++)for(int k=0;k<(1<<n);k++){
  int mask=1<<q;double re=0;
  if(step==0||step==1){if(k==0)re=h;else if(k==mask)re=step==0?h:-h;}
  else if(step==2)re=k==mask?1:0;
  else re=k==0?1:0;
  printf("S %d %d %d %d %.17g 0\n",n,q,step,k,re);
 }
 return 0;
}
