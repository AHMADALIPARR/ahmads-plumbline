/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
/* Generated header is the locked original #72 native interpreter with only
 * its executable entry-point name changed, so select_t is reused verbatim. */
#include "LifeNative.h"
enum {MAX_PROGRAM=256};
static int member(int mask,int x){return !!(mask&(1<<(x+1)));}
static int app(int fn,int x){int p=x==-1?9:x==0?3:1;return fn/p%3-1;}
static int pre(int fn,int mask){
 int out=0;for(int x=-1;x<=1;x++)if(member(mask,app(fn,x)))out|=1<<(x+1);return out;
}
static int execute(const int *p,int n,const int *env){
 int st[MAX_PROGRAM],top=0;
 for(int i=0;i<n;i++){int k=p[i];CHECK(k>=0&&k<=6);
  if(k<=5){CHECK(top<MAX_PROGRAM);st[top++]=k<3?k-1:env[k-3];}
  else{CHECK(top>=3);int b=st[--top],a=st[--top],s=st[--top];st[top++]=select_t(s,a,b);}
 }
 CHECK(top==1);return st[0];
}
int main(int argc,char **argv){
 CHECK(argc==2);
 if(!strcmp(argv[1],"preimage")){
  for(int m=0;m<8;m++)for(int s=-1;s<=1;s++)for(int a=-1;a<=1;a++)for(int b=-1;b<=1;b++)
   printf("%d %d %d %d %d\n",m,s,a,b,member(m,select_t(s,a,b)));
 }else if(!strcmp(argv[1],"composition")){
  for(int f=0;f<27;f++)for(int g=0;g<27;g++)for(int m=0;m<8;m++){
   int direct=0,chain=pre(f,pre(g,m));
   for(int x=-1;x<=1;x++)if(member(m,app(g,app(f,x))))direct|=1<<(x+1);
   CHECK(direct==chain);printf("%d %d %d %d %d\n",f,g,m,direct,chain);
  }
 }else if(!strcmp(argv[1],"eval")){
  int id,rule,n,rc,last=0,p[MAX_PROGRAM];
  while((rc=scanf("%d %d %d",&id,&rule,&n))==3){
   CHECK(id==++last&&(rule==30||rule==90)&&n>0&&n<=MAX_PROGRAM);
   for(int i=0;i<n;i++)CHECK(scanf("%d",&p[i])==1);
   printf("%d %d ",id,rule);for(int k=0;k<8;k++)printf("%s%d",k?",":"",rule>>k&1?1:-1);
   putchar(' ');
   for(int k=0;k<8;k++){
    int env[3]={(k&4)?1:-1,(k&2)?1:-1,(k&1)?1:-1};
    printf("%s%d",k?",":"",execute(p,n,env));
   }
   putchar('\n');
  }
  CHECK(rc==EOF&&last>0);
 }else return 2;
 return 0;
}
