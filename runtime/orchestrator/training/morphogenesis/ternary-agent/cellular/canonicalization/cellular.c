/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#include "LifeNative.h"
/* The original grammar's intern, tnode, eval and render are reused. */
static int digit(int n,int base,int i){while(i--)n/=base;return n%base;}
static int compile(const int *v,int n,int i){
 if(n==1)return literal(2*v[0]-1);
 CHECK(n>1&&n%2==0&&i<9);
 int a=compile(v,n/2,i+1),b=compile(v+n/2,n/2,i+1);
 return tnode(variable(i),a,b);
}
static void rails(int *in,int n,int k){for(int i=0;i<9;i++)in[i]=i<n?2*digit(k,2,n-1-i)-1:0;}
static int run(int r,int n,int k){int in[9];rails(in,n,k);root=r;return eval(in);}
static int law(int mode,int r,int a,int b,int c){
 if(mode==0)return digit(r,3,a+b+c);
 if(mode==1)return (a+c)%3;
 if(mode==2)return (a+b+c)%3;
 if(mode==3)return (2*a+b+c)%3;
 static const int custom[]={0,1,2,1,0,2,1};
 CHECK(mode==4);return custom[a+b+c];
}
static void table(int mode,int r,int *roots){
 int v[64],h[64],l[64];used=0;
 for(int k=0;k<64;k++){
  int a=k/16,b=k/4%4,c=k%4,x=0;
  v[k]=(a<3&&b<3&&c<3);
  if(v[k])x=law(mode,r,a,b,c);
  CHECK(x>=0&&x<3);h[k]=x/2;l[k]=x%2;
 }
 roots[0]=compile(v,64,0);roots[1]=compile(h,64,0);roots[2]=compile(l,64,0);
}
static int decode(const int *roots,int k){
 CHECK(k>=0&&k<64);
 int v=run(roots[0],6,k);CHECK(classical(v));if(v==-1)return -1;
 int h=run(roots[1],6,k),l=run(roots[2],6,k);
 CHECK(classical(h)&&classical(l));int x=h+1+(l+1)/2;CHECK(x>=0&&x<3);return x;
}
int main(int argc,char **argv){
 CHECK(argc==2);
 if(!strcmp(argv[1],"programs")||!strcmp(argv[1],"outputs")){
  int dump=!strcmp(argv[1],"programs");
  for(int r=0;r<256;r++){
   used=0;int v[8];for(int i=0;i<8;i++)v[i]=digit(r,2,i);
   int e=compile(v,8,0);printf("B\t%d\t",r);
   if(dump)render(e);else for(int k=0;k<8;k++)printf("%d",(run(e,3,k)+1)/2);
   putchar('\n');
  }
  for(int r=0;r<2187;r++){
   int roots[3];table(0,r,roots);printf("T\t%d\t",r);
   if(dump){for(int j=0;j<3;j++){if(j)putchar('\t');render(roots[j]);}}
   else for(int k=0;k<64;k++){int x=decode(roots,k);if(x<0)putchar('x');else printf("%d",x);}
   putchar('\n');
  }
 }else if(!strcmp(argv[1],"paired")){
  for(int f=0;f<4;f++){
   int roots[3];table(f+1,0,roots);
   for(int p=0;p<27;p++)for(int c=0;c<27;c++){
    int ps[3],cs[3],n[3],back[3];
    for(int i=0;i<3;i++){ps[i]=digit(p,3,2-i);cs[i]=digit(c,3,2-i);}
    for(int i=0;i<3;i++){
     int k=16*cs[(i+2)%3]+4*cs[i]+cs[(i+1)%3],v=decode(roots,k);
     CHECK(v>=0);n[i]=(v-ps[i]+3)%3;back[i]=(v-n[i]+3)%3;CHECK(back[i]==ps[i]);
    }
    printf("%d\t%d\t%d\t%d%d%d\t%d%d%d\n",f,p,c,n[0],n[1],n[2],back[0],back[1],back[2]);
   }
  }
 }else return 2;
 return 0;
}
