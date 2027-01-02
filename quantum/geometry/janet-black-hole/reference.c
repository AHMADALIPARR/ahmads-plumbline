/* Independent C99 numerical identities, G=c=hbar=k_B=1. */
#include <stdio.h>
#include <math.h>
int main(void){
 const double pi=acos(-1.0),s=sin(1.0);
 for(int m=1;m<=16;m++)for(int k=1;k<=16;k++){
  double M=m/4.0,r=2*M+k/4.0,r2=r*r,f=(r-2*M)/r,det=-r2*r2*s*s;
  printf("0 %d %d %.17g %.17g %.17g %.17g %.17g %.17g %.17g %.17g %.17g %.17g %.17g\n",
   m,k,-f,1/f,r2,r2*s*s,det,1/det,1/(4*M),16*pi*M*M,4*pi*M*M,1/(8*pi*M),0.01);
  double a=M*k/16.0,delta=sqrt((M-a)*(M+a)),rp=M+delta,rm=M-delta,
    area=8*pi*M*rp,kappa=delta/(2*M*rp);
  printf("1 %d %d %.17g %.17g %.17g %.17g %.17g %.17g %.17g\n",
    m,k,rp,rm,kappa,area,area/4,kappa/(2*pi),a/(2*M*rp));
 }
 return 0;
}
