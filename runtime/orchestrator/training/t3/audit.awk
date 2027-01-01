# Independent witness audit of every candidate law against direct-reference
# signatures. Finite local equality is lifted by locality, not seed matching.
BEGIN{FS=OFS="\t"}
function fail(s){print s > "/dev/stderr";bad=1;exit 1}
function index5(s,   i,n){if(length(s)!=5||s!~/^[01]+$/)return -1;n=0;for(i=1;i<=5;i++)n=2*n+substr(s,i,1);return n+1}
function validIdentity(s,   i,k){for(i=1;i<=32;i++){k=int((i-1)/4)%2;if(substr(s,i,1)!=k)return 0}return 1}
FILENAME==ARGV[1]{base[$1]=$2;next}
FILENAME==ARGV[2]{sig[$1,$2]=$3;next}
{
 if(NF!=3||$1 in seen)fail("duplicate or bad law row")
 seen[$1]=1;expr=$1;verdict=$2;w=$3;gsub(/[()]/,"",expr);n=split(expr,t," ");op=t[1];count[op]++
 if(op=="identity"){a=t[3];x=base[a];y=I}
 else if(op=="constant"){x=base[t[3]];value=substr(x,1,1);truth=1;for(i=2;i<=32;i++)if(substr(x,i,1)!=value){truth=0;break}
  if(truth){if(verdict!="TRUE"||w!="-")fail("constant truth")}
  else {split(w,ws,":");u=index5(ws[1]);v=index5(ws[2]);if(verdict!="FALSE"||u<1||v<1||substr(x,u,1)==substr(x,v,1))fail("constant witness")}
  total++;next
 }
 else if(op=="idempotent"){a=t[3];x=sig[a,a];y=base[a]}
 else if(op=="involution"){a=t[3];x=sig[a,a];y=I}
 else if(op=="commutes"){a=t[3];b=t[5];if(a>=b)fail("commute orientation");x=sig[a,b];y=sig[b,a]}
 else if(op=="left-absorption"){a=t[3];b=t[5];x=sig[a,b];y=base[a]}
 else if(op=="right-absorption"){a=t[3];b=t[5];x=sig[a,b];y=base[b]}
 else if(op=="equivalent"){a=t[4];b=t[6];c=t[9];d=t[11];x=sig[a,b];y=sig[c,d]}
 else if(op=="two-sided-inverse"){a=t[3];b=t[5];x=sig[a,b];y=I;x2=sig[b,a];truth=(("b" x)==("b" y)&&("b" x2)==("b" y))
  if(truth){if(verdict!="TRUE"||w!="-")fail("inverse truth")}
  else {i=index5(w);if(verdict!="FALSE"||i<1||(substr(x,i,1)==substr(y,i,1)&&substr(x2,i,1)==substr(y,i,1)))fail("inverse witness")}
  total++;next
 } else fail("unknown relation")
 if(length(x)!=32||length(y)!=32)fail("missing signature")
 if(("b" x)==("b" y)){if(verdict!="TRUE"||w!="-")fail("equality claim")}
 else{i=index5(w);if(verdict!="FALSE"||i<1||substr(x,i,1)==substr(y,i,1))fail("counterexample claim")}
 total++
}
BEGIN{I="";for(i=0;i<32;i++)I=I (int(i/4)%2)}
END{if(bad)exit 1;
 if(count["identity"]!=256||count["constant"]!=256||count["idempotent"]!=256||count["involution"]!=256||count["commutes"]!=32640||count["left-absorption"]!=65536||count["right-absorption"]!=65536||count["equivalent"]!=65536||count["two-sided-inverse"]!=32896||total!=263168)fail("incomplete law corpus")
 printf "INDEPENDENT_RELATION_WITNESS_PARITY\t%d/%d\n",total,total
}
