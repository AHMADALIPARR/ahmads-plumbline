/* Independent C99 numerical reference; no calls into Fortran. */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
int main(void) {
 for(unsigned seed=1;seed<=32;seed++){
  double a[1000],norm=0,mu=1;
  for(unsigned i=0;i<1000;i++){a[i]=((i+1)*seed%97+1)/97.0;norm+=a[i]*a[i];}
  norm=sqrt(norm);for(unsigned i=0;i<1000;i++)a[i]/=norm;
  uint32_t rng=seed;
  for(unsigned k=1;k<=16;k++){
   rng=1664525u*rng+1013904223u;double roll=rng/4294967296.0,pen=(seed+k)%5/4.0;
   mu*=1.618033988749895;norm=0;
   for(unsigned i=0;i<1000;i++){a[i]=fmax(a[i]*(1-pen)+fabs(sin(mu*(i+1))),0.01);norm+=a[i]*a[i];}
   norm=sqrt(norm);double cumulative=0;unsigned idx=1000;
   for(unsigned i=0;i<1000;i++)a[i]/=norm;
   for(unsigned i=0;i<1000;i++){cumulative+=a[i]*a[i];if(roll<cumulative){idx=i+1;break;}}
   printf("%u %u %u %.17e",seed,k,idx,mu);
   for(unsigned i=0;i<1000;i++)printf(" %.17e",a[i]);
   putchar('\n');
  }
 }
 return 0;
}
