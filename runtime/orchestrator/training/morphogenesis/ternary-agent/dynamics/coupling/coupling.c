/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
enum {N=8, E=28, S=32};
typedef struct {int id,n,j,e,s,x[N],m[N],b[N],edge[E][2],order[S],draw[S];} Case;
#define REQUIRE(p) do {if(!(p)){fprintf(stderr,"invalid case or invariant at line %d\n",__LINE__);exit(1);}}while(0)
static void get(int *x){REQUIRE(scanf("%d",x)==1);}
static int energy(const Case *c,const int *x,int inv,int j){
 int out=0;for(int i=0;i<c->n;i++)out+=(16-2*c->m[i])*x[i]*x[i]-4*(inv?-c->b[i]:c->b[i])*x[i];
 for(int k=0;k<c->e;k++)out-=j*x[c->edge[k][0]]*x[c->edge[k][1]];
 return out;
}
static void vector(const int *x,int n){for(int i=0;i<n;i++)printf("%s%d",i?",":"",x[i]);}
static void replay(const Case *c,int lane,int inv){
 int x[N],old[N],j=lane==2?c->j:0;
 for(int i=0;i<c->n;i++)x[i]=inv?-c->x[i]:c->x[i];
 for(int t=0;t<c->s;t++){
  memcpy(old,x,(size_t)c->n*sizeof *x);
  int i=c->order[t],u=inv?5-c->draw[t]:c->draw[t],sum=0;
  for(int k=0;k<c->e;k++){int a=c->edge[k][0],b=c->edge[k][1];if(a==i)sum+=x[b];if(b==i)sum+=x[a];}
  int best=0,mask=0,nm=0,mins[3];
  for(int q=-1;q<=1;q++){
   int v=(16-2*c->m[i])*q*q-4*(inv?-c->b[i]:c->b[i])*q-j*q*sum;
   if(!nm||v<best){best=v;mask=nm=0;}
   if(v==best){mask|=1<<(q+1);mins[nm++]=q;}
  }
  REQUIRE(nm>=1&&nm<=3);
  int status=nm==1?1:lane==0?0:2;
  int before=energy(c,x,inv,j);if(status)x[i]=mins[u%nm];
  int after=energy(c,x,inv,j);REQUIRE(after<=before&&x[i]>=-1&&x[i]<=1);
  printf("%d %d %d %d %d %d %d %d %d %d %d %d ",c->id,lane,inv,t,i,u,mask,status,old[i],x[i],before,after);
  vector(old,c->n);putchar(' ');vector(x,c->n);putchar('\n');
 }
}
int main(void){
 Case c;int rc,id=0;
 while((rc=scanf("%d",&c.id))==1){
  REQUIRE(c.id==++id);get(&c.n);get(&c.j);get(&c.e);get(&c.s);
  REQUIRE(c.n>=2&&c.n<=N&&c.j>=-8&&c.j<=8&&c.e>=0&&c.e<=E&&c.s==4*c.n);
  for(int i=0;i<c.n;i++){get(&c.x[i]);REQUIRE(c.x[i]>=-1&&c.x[i]<=1);}
  for(int i=0;i<c.n;i++){get(&c.m[i]);REQUIRE(c.m[i]>=-16&&c.m[i]<=32);}
  for(int i=0;i<c.n;i++){get(&c.b[i]);REQUIRE(c.b[i]>=-16&&c.b[i]<=16);}
  for(int k=0;k<c.e;k++){int *ab=c.edge[k];get(ab);get(ab+1);REQUIRE(ab[0]>=0&&ab[0]<ab[1]&&ab[1]<c.n);
   for(int p=0;p<k;p++)REQUIRE(ab[0]!=c.edge[p][0]||ab[1]!=c.edge[p][1]);}
  for(int t=0;t<c.s;t++){get(&c.order[t]);REQUIRE(c.order[t]>=0&&c.order[t]<c.n);
   for(int p=t/c.n*c.n;p<t;p++)REQUIRE(c.order[t]!=c.order[p]);}
  for(int t=0;t<c.s;t++){get(&c.draw[t]);REQUIRE(c.draw[t]>=0&&c.draw[t]<6);}
  for(int lane=0;lane<3;lane++)for(int inv=0;inv<2;inv++)replay(&c,lane,inv);
 }
 REQUIRE(rc==EOF&&id>0);return 0;
}
