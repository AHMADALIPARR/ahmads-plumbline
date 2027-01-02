/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#include "CellularNative.h"
#include <stdint.h>
#include <stdlib.h>
#include <sys/resource.h>
#define CAP 64
typedef struct {int raw,y;} Obs;
typedef struct {char family,sig[19];int nr,nn,r[3];Node ns[MAX_NODES];} Program;
static Program cache[CAP];static int ncached;
static int masks[4][3];
static long long cost,budget,probes,comparisons,compiled,verified,lookups,fee;
static int pay(long long n){if(n<0||n>budget-cost)return 0;cost+=n;return 1;}
static int base(char f){return f=='T'?3:2;}
static int classes(char f){return f=='B'?8:f=='T'?7:18;}
static int rawcount(char f){return f=='B'?8:f=='T'?27:512;}
static int cls(char f,int x){
 if(f=='B')return x;
 if(f=='T')return x/9+x/3%3+x%3;
 int n=0;for(int i=1;i<=8;i++)n+=(x>>i)&1;return 9*(x&1)+n;
}
static int power(int b,int q){int v=1;while(q--)v*=b;return v;}
static void signature(char f,int rule,char *s){for(int i=0;i<classes(f);i++){s[i]=(char)('0'+rule%base(f));rule/=base(f);}s[classes(f)]=0;}
static int valid_sig(char f,const char *s){if((int)strlen(s)!=classes(f))return 0;for(int i=0;s[i];i++)if(s[i]<'0'||s[i]>='0'+base(f))return 0;return 1;}
static void load_masks(const char *path){
 FILE *f=fopen(path,"r");CHECK(f);int b,y,m,n=0;
 while(fscanf(f,"%d %d %d",&b,&y,&m)==3){CHECK((b==2||b==3)&&y>=0&&y<b&&m==(1<<y)&&!masks[b][y]);masks[b][y]=m;n++;}
 CHECK(n==5&&feof(f));fclose(f);
}
static int build_program(char f,const char *s,Program *p){
 int n=classes(f),v[32]={0};CHECK(valid_sig(f,s));p->family=f;strcpy(p->sig,s);p->nr=f=='T'?3:1;
 int rule=0,m=1;for(int i=0;i<n;i++){v[i]=s[i]-'0';rule+=v[i]*m;m*=base(f);}
 int visits=f=='T'?381:f=='B'?15:63;
 /* Budgeted logical work: recursive compiler visits; DAG construction and
    evaluation use existing fixed-size native arrays. */
 if(!pay(visits))return 0;
 compiled+=visits;used=0;
 if(f=='T')table(0,rule,p->r);else p->r[0]=compile(v,f=='B'?8:32,0);
 p->nn=used;memcpy(p->ns,nodes,(size_t)used*sizeof(Node));return 1;
}
static void write_program(FILE *out,const Program *p){
 fprintf(out,"%c %s %d %d",p->family,p->sig,p->nr,p->nn);
 for(int i=0;i<p->nr;i++)fprintf(out," %d",p->r[i]);
 for(int i=0;i<p->nn;i++){Node n=p->ns[i];fprintf(out," %c:%d:%d:%d",n.kind,n.a,n.b,n.c);}
 fputc('\n',out);
}
static void load_cache(const char *path){
 FILE *f=fopen(path,"r");CHECK(f);
 for(;;){
  Program p={0};int rc=fscanf(f," %c %18s %d %d",&p.family,p.sig,&p.nr,&p.nn);if(rc==EOF)break;
  CHECK(rc==4&&ncached<CAP&&(p.family=='B'||p.family=='T')&&valid_sig(p.family,p.sig));
  CHECK(p.nr==(p.family=='T'?3:1)&&p.nn>0&&p.nn<=MAX_NODES);
  for(int i=0;i<p.nr;i++)CHECK(fscanf(f,"%d",&p.r[i])==1&&p.r[i]>=0&&p.r[i]<p.nn);
  for(int i=0;i<p.nn;i++){Node *n=&p.ns[i];CHECK(fscanf(f," %c:%d:%d:%d",&n->kind,&n->a,&n->b,&n->c)==4);
   if(n->kind=='C')CHECK(classical(n->a)&&n->b==0&&n->c==0);
   else if(n->kind=='V')CHECK(n->a>=0&&n->a<(p.family=='T'?6:3)&&n->b==0&&n->c==0);
   else {CHECK(n->kind=='T'&&n->a>=0&&n->a<i&&n->b>=0&&n->b<i&&n->c>=0&&n->c<i);}
  }
  for(int k=0;k<ncached;k++)CHECK(cache[k].family!=p.family||strcmp(cache[k].sig,p.sig));
  cache[ncached++]=p;
 }
 fclose(f);CHECK(ncached==16);
}
static int execute(Program *p,char f,const char *s){
 /* independent finite forward verification including illegal T rails.
    Charge DAG node visits, including every evaluation of an output root. */
 int m=f=='T'?64:rawcount(f);
 long long need=(long long)m*(p->nn+1)*p->nr;
 if(!pay(need))return 0;
 used=p->nn;memcpy(nodes,p->ns,(size_t)used*sizeof(Node));verified+=need;
 for(int i=0;i<m;i++){
  if(f=='T'){
   int a=i/16,b=i/4%4,c=i%4;
   int expected=(a<3&&b<3&&c<3)?s[a+b+c]-'0':-1;
   CHECK(decode(p->r,i)==expected);
  }else{
   int k=f=='B'?i:cls(f,i);
   CHECK((run(p->r[0],f=='B'?3:5,k)+1)/2==s[cls(f,i)]-'0');
  }
 }
 return 1;
}
static const char *learn(char mode,char f,Obs *obs,int n,char *sig,long long *space,int *hit,int *nodesize,FILE *save){
 int nc=classes(f),rad=base(f);
 if(!pay(fee))return "UNKNOWN";
 if(!pay(n))return "UNKNOWN"; /* record observation scan */
 if(mode=='A'){
  int count=0;
  int lim=power(rad,nc);
  for(int q=0;q<lim;q++){
   if(!pay(1))return "UNKNOWN";probes++;
   int ok=1;
   for(int j=0;j<n;j++){if(!pay(1))return "UNKNOWN";comparisons++;if(digit(q,rad,cls(f,obs[j].raw))!=obs[j].y){ok=0;break;}}
   if(ok){count++;if(count==1)signature(f,q,sig);if(count>1){*space=2;return "UNDERDETERMINED";}}
  }
  *space=count;
  if(!count)return "CONTRADICTION";
 }else{
  int allowed[18];for(int i=0;i<nc;i++)allowed[i]=(1<<rad)-1;
  for(int j=0;j<n;j++){if(!pay(1))return "UNKNOWN";comparisons++;allowed[cls(f,obs[j].raw)] &= masks[rad][obs[j].y];}
  *space=1;
  for(int i=0;i<nc;i++){
   if(!pay(1))return "UNKNOWN";int count=0;for(int d=0;d<rad;d++)if(allowed[i]&(1<<d)){sig[i]=(char)('0'+d);count++;}
   *space*=count;
  }
  sig[nc]=0;
  if(!*space)return "CONTRADICTION";
  if(*space>1)return "UNDERDETERMINED";
 }
 Program p={0};int got=0;
 if(mode=='C'){
  for(int i=0;i<ncached;i++){
   if(!pay(nc+1))return "UNKNOWN";lookups+=nc+1;
   if(cache[i].family==f&&!strcmp(cache[i].sig,sig)){
    if(!pay(cache[i].nn+cache[i].nr))return "UNKNOWN";p=cache[i];got=1;*hit=1;break;
   }
  }
 }
 if(!got&&!build_program(f,sig,&p))return "UNKNOWN";
 if(!execute(&p,f,sig))return "UNKNOWN";
 *nodesize=p.nn;
 if(save)write_program(save,&p);
 return "IDENTIFIED";
}
int main(int argc,char **argv){
 CHECK(argc==5||argc==7);char mode=argv[1][0];CHECK(strchr("ABCP",mode)&&strlen(argv[1])==1);
 load_masks(argv[2]);FILE *in=fopen(argv[3],"r"),*out=fopen(argv[4],"w");CHECK(in&&out);
 FILE *save=NULL;
 if(mode=='C'){CHECK(argc==7);load_cache(argv[5]);fee=strtoll(argv[6],NULL,10);CHECK(fee>=0);}
 if(mode=='P'){CHECK(argc==7);save=fopen(argv[5],"w");CHECK(save);}
 char id[24],f;int n,rc;
 while((rc=fscanf(in,"%23s %c %lld %d",id,&f,&budget,&n))==4){
  CHECK((f=='B'||f=='T'||f=='L')&&n>=1&&n<=513&&budget>=1&&budget<=1000000);
  Obs obs[513];for(int i=0;i<n;i++){CHECK(fscanf(in,"%d:%d",&obs[i].raw,&obs[i].y)==2&&obs[i].raw>=0&&obs[i].raw<rawcount(f)&&obs[i].y>=0&&obs[i].y<base(f));}
  cost=probes=comparisons=compiled=verified=lookups=0;char sig[19]={0};int hit=0,sz=0;long long space=-1;
  const char *st=learn(mode,f,obs,n,sig,&space,&hit,&sz,save);CHECK(cost<=budget);
  fprintf(out,"%s\t%c\t%s\t%s\t%lld\t%lld\t%lld\t%lld\t%lld\t%lld\t%d\t%d\t%lld\n",id,f,st,!strcmp(st,"IDENTIFIED")?sig:"-",cost,probes,comparisons,compiled,verified,lookups,hit,sz,space);
 }
 CHECK(rc==EOF);fclose(in);fclose(out);if(save)fclose(save);struct rusage ru;CHECK(getrusage(RUSAGE_SELF,&ru)==0);fprintf(stderr,"learner_peak_rss_kib=%ld\n",ru.ru_maxrss);return 0;
}
