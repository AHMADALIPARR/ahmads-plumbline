/* Computational prototype; no biological or authority claims. */
#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#define CHECK(x) do { if (!(x)) { fprintf(stderr,"check failed line %d\n",__LINE__); exit(1); } } while (0)
enum {Q=16};
static int trit(int x){return x>=0 && x<=2;}
static int add(int a,int b,int cin,int *d,int *c){
 if(!trit(a)||!trit(b)||cin < -1||cin>1)return 0;
 int t=a+b-2+cin; *c=t>1?1:t < -1?-1:0; *d=t-3*(*c)+1; return 1;
}
static int pack(const int a[5],int *v){int p=0,w=1;for(int i=0;i<5;i++){if(!trit(a[i]))return 0;p+=w*a[i];w*=3;}*v=p;return 1;}
static int unpack(int v,int a[5]){if(v<0||v>=243)return 0;for(int i=0;i<5;i++){a[i]=v%3;v/=3;}return 1;}
static int inv(int a,int *v){if(!trit(a))return 0;*v=2-a;return 1;}
/* m=Q*mu, b=Q*h. Returns bitmask of all minimizers; 0 for invalid. */
static unsigned minima(int m,int b){if(m < -Q||m>2*Q||b < -Q||b>Q)return 0;int best=0;unsigned mask=0;for(int x=-1;x<=1;x++){int e=(Q-2*m)*x*x-4*b*x;if(!mask||e<best){best=e;mask=0;}if(e==best)mask|=1u<<(x+1);}return mask;}
/* Only unique minimum proposes an update. Ties hold existing trit. */
static int step(int old,unsigned mask,int *next){if(!trit(old)||!mask||mask>7)return -1;*next=old;for(int i=0;i<3;i++)if(mask==(1u<<i)){*next=i;return 1;}return 0;}
int main(void){int d,c,v,a[5],n[5],next;
 for(int i=0;i<4;i++)for(int j=0;j<4;j++)for(int k=-2;k<=1;k++){int valid=add(i,j,k,&d,&c);CHECK(valid==(i<3&&j<3&&k>=-1));if(valid)CHECK(trit(d)&&c>=-1&&c<=1&&i+j-2+k==d-1+3*c);}
 for(int i=0;i<4;i++){int ok=inv(i,&v);CHECK(ok==(i<3));if(ok){CHECK(inv(v,&d)&&d==i);}}
 for(int p=0;p<256;p++){int ok=unpack(p,a);CHECK(ok==(p<243));if(ok){CHECK(pack(a,&v)&&v==p);}}
 for(int p=0;p<1024;p++){int valid=1;for(int i=0;i<5;i++){n[i]=(p>>(2*i))&3;valid=valid&&trit(n[i]);}CHECK(pack(n,&v)==valid);}
 for(int m=-Q;m<=2*Q;m++)for(int b=-Q;b<=Q;b++){unsigned z=minima(m,b),mirror=minima(m,-b);CHECK(z&&z<=7);CHECK(mirror==((z&1)<<2|(z&2)|(z&4)>>2));if(!b)CHECK(z==(2*m<Q?2u:2*m==Q?7u:5u));for(int old=0;old<3;old++){int status=step(old,z,&next);CHECK(trit(next));CHECK(status==0?next==old:(z==(1u<<next)));printf("%d %d %d %u %d %d\n",m,b,old,z,status,next);}}
 CHECK(!minima(-Q-1,0)&&!minima(2*Q+1,0)&&!minima(0,Q+1)&&!minima(0,-Q-1));CHECK(step(3,1,&next)==-1&&step(0,0,&next)==-1);
 return 0;}
