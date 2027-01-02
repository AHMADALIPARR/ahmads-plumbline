/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
/* Reuse the unchanged, private-static bounded nucleus in this translation unit. */
#define main original_nucleus_regression_main
#include "../dynamics/bifurcation/original/agent.c"
#undef main
#include <string.h>
enum {MAX_NODES=512,MAX_SIDE=24,MAX_CELLS=MAX_SIDE*MAX_SIDE};
typedef struct {char kind;int a,b,c;} Node;
static Node nodes[MAX_NODES];static int used,root;
static int valid(int a){return a>=-1&&a<=1;}
static int classical(int a){return a==-1||a==1;}
static int select_t(int s,int a,int b){
 CHECK(valid(s)&&valid(a)&&valid(b));
 return s==-1?a:s==1?b:a==b?a:0;
}
static int intern(char k,int a,int b,int c){
 for(int i=0;i<used;i++)if(nodes[i].kind==k&&nodes[i].a==a&&nodes[i].b==b&&nodes[i].c==c)return i;
 CHECK(used<MAX_NODES);nodes[used]=(Node){k,a,b,c};return used++;
}
static int literal(int q){CHECK(valid(q));return intern('C',q,0,0);}
static int variable(int i){CHECK(i>=0&&i<9);return intern('V',i,0,0);}
static int tnode(int s,int a,int b){
 if(a==b)return a;
 if(nodes[s].kind=='C'){
  if(nodes[s].a==-1)return a;
  if(nodes[s].a==1)return b;
  if(nodes[a].kind=='C'&&nodes[b].kind=='C')return literal(select_t(0,nodes[a].a,nodes[b].a));
 }
 return intern('T',s,a,b);
}
static void build(void){
 int neg=literal(-1),pos=literal(1),p[4]={pos,neg,neg,neg};
 for(int i=1;i<=8;i++){
  int next[4],s=variable(i);
  for(int k=0;k<=3;k++)next[k]=tnode(s,p[k],k?p[k-1]:neg);
  memcpy(p,next,sizeof p);
 }
 root=tnode(variable(0),p[3],tnode(p[2],p[3],pos));
}
static int eval(const int in[9]){
 int val[MAX_NODES];for(int i=0;i<9;i++)CHECK(valid(in[i]));
 for(int i=0;i<used;i++){Node n=nodes[i];val[i]=n.kind=='C'?n.a:n.kind=='V'?in[n.a]:select_t(val[n.a],val[n.b],val[n.c]);}
 return val[root];
}
static void render(int i){
 Node n=nodes[i];if(n.kind=='C')printf("%d",n.a);
 else if(n.kind=='V')printf("v%d",n.a);
 else {printf("(T ");render(n.a);putchar(' ');render(n.b);putchar(' ');render(n.c);putchar(')');}
}
static int life(const int in[9],int *raw,int *bias,unsigned *mask,int *gram){
 int count=0;for(int i=0;i<9;i++){if(!classical(in[i]))return 0;if(i&&in[i]==1)count++;}
 int z=2*count-6+(in[0]+1)/2;*raw=2-z*z;CHECK(*raw!=0);
 *bias=*raw>0?1:-1;*mask=minima(8,*bias);int encoded;
 CHECK(step(in[0]+1,*mask,&encoded)==1&&classical(encoded-1));
 *gram=eval(in);CHECK(encoded-1==*gram);return 1;
}
static void local(int key,const int in[9]){
 int raw,bias,gram,n=0;unsigned mask;CHECK(life(in,&raw,&bias,&mask,&gram));
 for(int i=1;i<9;i++)n+=(in[i]==1);
 printf("%d %d %d %d %d %u %d\n",key,in[0],n,raw,bias,mask,gram);
}
static int at(const int *grid,int n,int mode,int r,int c){
 if(mode){r=(r+n)%n;c=(c+n)%n;}
 if(r<0||r>=n||c<0||c>=n)return -1;
 return grid[r*n+c];
}
static void traj(void){
 int id,prev=0,n,mode,steps,rc,a[MAX_CELLS],b[MAX_CELLS];char buf[MAX_CELLS+1];
 while((rc=scanf("%d %d %d %d %576s",&id,&mode,&n,&steps,buf))==5){
  CHECK(id==++prev&&(mode==0||mode==1)&&n>=3&&n<=MAX_SIDE&&steps>=0&&steps<=64&&strlen(buf)==(size_t)(n*n));
  for(int i=0;i<n*n;i++){CHECK(buf[i]=='-'||buf[i]=='+');a[i]=buf[i]=='+'?1:-1;}
  for(int gen=0;gen<=steps;gen++){
   printf("%d %d %d %d ",id,mode,n,gen);for(int i=0;i<n*n;i++)putchar(a[i]==1?'+':'-');putchar('\n');
   if(gen==steps)break;
   for(int r=0;r<n;r++)for(int c=0;c<n;c++){
    int in[9],k=1,raw,bias,gram;unsigned mask;in[0]=a[r*n+c];
    for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++)if(y||x)in[k++]=at(a,n,mode,r+y,c+x);
    CHECK(life(in,&raw,&bias,&mask,&gram));b[r*n+c]=gram;
   }
   memcpy(a,b,(size_t)(n*n)*sizeof *a);
  }
 }
 CHECK(rc==EOF&&prev>0);
}
int main(int argc,char **argv){
 CHECK(argc==2);build();
 if(!strcmp(argv[1],"grammar")){render(root);putchar('\n');}
 else if(!strcmp(argv[1],"truth"))for(int s=-1;s<=1;s++)for(int a=-1;a<=1;a++)for(int b=-1;b<=1;b++)printf("%d %d %d %d\n",s,a,b,select_t(s,a,b));
 else if(!strcmp(argv[1],"local"))for(int key=0;key<512;key++){int in[9];for(int i=0;i<9;i++)in[i]=(key>>i&1)?1:-1;local(key,in);}
 else if(!strcmp(argv[1],"one")){int in[9],extra;for(int i=0;i<9;i++)CHECK(scanf("%d",&in[i])==1);CHECK(scanf("%d",&extra)==EOF);local(0,in);}
 else if(!strcmp(argv[1],"trajectory"))traj();
 else return 2;
 return 0;
}
